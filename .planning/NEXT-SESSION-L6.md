# NEXT SESSION — L6 Timeframe worker 泵与 `main` 启动接线（含计划 review 修正）

> 用途：owner 积分恢复后，开**新会话**直接用文末 §5 的 prompt（或一句话「读 `.planning/NEXT-SESSION-L6.md` 接着做」）继续。
> 写作时间：2027-01-02 15:50 后。本文是交接与下一批计划入口；执行时若实测与本文预估数字不符，**以实测为准并如实更正文档，禁 fake-green**。

---

## 1. 当前基线（已全部 push 到 `origin/some-list-to-dict`，分支 `some-list-to-dict`）

- 最近提交链：22-18 GREEN `19b2b5f` / Step E `948bdb3` → 22-19（已撤）`bf082e9` → 22-20 / R120.4 撤并 + R121 `2f5d0a7` → `.gitignore`（忽略编辑器目录 `.crush/`）单独提交 `d5e8677`。当前**工作区干净**，`.gitignore` 已提交，不再是「永不碰」项。
- 实测基线：`gleam test` = **`229 passed, no failures`**；`gleam build --warnings-as-errors` = **11** 条 WAE（IB 骨架 8 + `account_entry_applied` 3）；R107 `docs/SPLIT-TYPE-ALLOWED.txt` 非注释 **22**；G2 候选 **34**、`docs/DEAD-CODE-ALLOWED.txt` 非注释 **35**；`docs/DELETED-SYMBOLS.txt` 无残留（含 `ingest_sourcebar` 防复活）；provider 边界扫描 **31** 个源文件 0 违规；源文件数 **31**（`src/glibe/` 下 27 + 根 `src/glibe.gleam` + `src/view/` 下 3）。
- 当前代码落点（已核实源码）：
  - `src/glibe.gleam`：薄组合根。私有 `desk_loop(desk, updates)`（`process.receive_forever` 邮箱循环，尾递归在 `main` 进程内跑）+ `pub fn main()`（`main` 内 `let initial_desk = Desk(brokers: dict.new())`、`let updates = process.new_subject()`，调 `desk_loop`）。**尚未 `put_broker` 预注册 Broker、尚未 spawn worker、尚未 `plushie.start` 窗口**。
  - `src/glibe/desk.gleam`：`TimeframeSlotUpdate(broker_id:, symbol:, interval:, timeframe:)`（:84）、`MergeErrorBrokerMissing` / `MergeError`（:96）、`merge_timeframe(desk, update) -> Result(Desk, MergeError)`（:107）。纯 spine 写回：`get_broker` → `broker.instrument_at` → `instrument.put_timeframe` → `broker.put_instrument` → `put_broker`。
  - `src/glibe/timeframe.gleam`：
    - `sourcebar_gate(sourcebar) -> Result(SourceBar, SourceBarRejection)`（:282，**只收 `sourcebar` 1 个参数**；`closed == Some(False)` 拒收，其余走 `sourcebar.validate`）。
    - `sourcebar_ingested(timeframe, sourcebar, emit) -> Timeframe`（:391，**要求 `sourcebar` 已过门**；内管 `databar_processing(timeframe)` 单参数纯函数不动，settings 取自 `list.first(timeframe.sourcebar_list)` 的 `sourcebar.interval(qualified)`，见 :365 `config.settings_for(...)`）。
    - `working_databar_archived(timeframe, emit)`（:808）：`Some(working_databar)` 时先构造 `archived_timeframe`（`working_databar: None`、`archived_databar: Some(bar)`、`databar_dict` 插入该 idx），再调 `emit(archived_timeframe)` 一次并返回；`None` 分支原样返回绝不 emit。`bar_admitted` 拒收时把 `working_databar` 置 `None`，故拒收根不推进 `archived_databar`、不 emit。
    - 首根 `DataBar.idx` = **0**（`sourcebar_to_databar` 里 `None -> 0`，:331；有上一根则 `archived_databar.idx + 1`）。
  - `src/glibe/instrument.gleam`：`Instrument` 只有一个字段 `timeframes: Dict(Interval, Timeframe)`（无 accounts/其它字段）。`timeframe_at(instrument, interval)`（:94）缺失时返回全空字段的初始 `Timeframe`；`put_timeframe`（:125）。
  - `src/glibe/broker.gleam`：`instrument_at(broker, symbol)`（:83）缺失时返回 `Instrument(dict.new())`（**不丢任何字段**，因为 `Instrument` 只有 `timeframes`）；`put_instrument` 保留 `accounts`。所以 `merge_timeframe` 对「Broker 必须预注册（缺失返回 `MergeError`）、Instrument 槽位首根合并时自动就位」是自洽的，**不要**再发明 `MergeErrorInstrumentMissing`。
  - `src/view/chart_app.gleam`：`initial_model(interval)`（:115，空 chart `len = 0`）、`databar_pushed`（:142，守护 `data_bar.idx == bar_stream_chart.len(model.chart)`）、`chart_plushie_app(interval) -> app.App(Model, Event)`（:289）、`main` 内示例 `plushie.start(chart_plushie_app(IntervalOneMinute), plushie.default_start_opts())`（非阻塞返回 `Result(Instance, ...)`），随后 `plushie.wait(instance)` 才阻塞（:298-308）。
  - `databar_feed_event(data_bar: DataBar) -> Event` 已落地并经 22-16 变异与真双实例探针验证（内部私有 ETF `term_to_binary` + tag `"chart_feed"`）。

---

## 2. Review 结论：对原计划（22-18 SUMMARY / STATE / R120.1–R120.4 的后续设想）必须修正的 6 点

以下全部由 2027-01-02 实读源码与 `gleam_erlang` FFI 核实，证据附后；新会话直接按修正后的方案执行，**不要照搬旧 summary 里的粗糙设想**。

### 修正 1（最关键，不改必死锁）：worker 的 `inbox` Subject **必须在 worker 进程内部 `process.new_subject()`**，不能由 `main` 创建后传入
- **FFI 铁证**（`build/packages/gleam_erlang/src/gleam/erlang/process.gleam:158-160, 214-218`）：
  - `new_subject()` 返回 `Subject(owner: self(), tag: ...)`，`owner` 写死为**创建时的 `self()`**。
  - `process.send(subject, msg)` 编译为 `erlang:send(subject.owner_pid, {tag, msg})` —— **消息发往 `owner` 进程的邮箱**。
  - `process.receive_forever(from: subject)` 在**调用它的进程自己的邮箱**里按 `tag` 过滤消息。
- **推论**：如果 `main` 调 `inbox = process.new_subject()` 再把 `inbox` 传给 spawn 的 worker，那么上游 `process.send(inbox, bar)` 会把 bar 发进 **`main` 的邮箱**，而 worker 在 **worker 自己的邮箱**里等 —— worker 永久阻塞，且带该 tag 的消息堆积在 `main` 邮箱里。
- **正确做法（封装在 `spawn_worker` 里一次到位）**：
  1. 调用方（`main`）先 `let ready = process.new_subject()`（`owner` = `main`，类型 `Subject(Subject(SourceBar))`）。
  2. `process.spawn` 的闭包里：**第一行** `let inbox = process.new_subject()`（此时 `self()` 就是 worker 进程，`owner` = worker）；第二行 `process.send(ready, inbox)`；随后进入 `worker_loop(.., inbox, ..)`。
  3. 调用方用 `process.receive_forever(from: ready)` 同步拿到这个 `inbox` 句柄并返回。此后任何人 `process.send(inbox, bar)` 都精确投递到该 worker 的邮箱（不同 worker 的 `inbox` 即使 tag 不同，Pid 也不同，互不串扰）。
- `updates` Subject 反过来**必须由 `main` 创建**（`owner` = `main`），传给各 worker 调 `process.send(updates, ...)`，由 `main` 的 `desk_loop` 收取 —— 当前 `src/glibe.gleam` 的写法是对的，保留。

### 修正 2（R121 落地细化）：`process.spawn` 实为 `proc_lib:spawn_link`（与调用进程链接）
- **FFI 铁证**：`process.gleam:36` `@external(erlang, "proc_lib", "spawn_link") pub fn spawn(...)`；`process.spawn_unlinked`（:53）才是 `proc_lib:spawn`。
- **显式定案（AI 依 R114/R121 自裁，写代码时同步记入 RULINGS，不挂 owner 名）**：L6 worker 用 **`process.spawn`（link 到 `main`）** 作为第一刀默认 —— worker 正常路径**永不 panic**（无 `let assert`、无强解 Option、无 `let Error` 崩溃），万一意外异常退出，让 `main` 一起失败退出（fail-fast）好过 `main` 抱着陈旧根 `Desk` 静默运行。不得用「怕 spawn」当理由（R121），但要知道 link 的存在。
- **测试隔离纪律**：单测测常驻 `worker_loop` 时用 `process.spawn_unlinked` 起循环进程 + `process.new_subject()` 作测试接收 Subject，断言后无需强杀（空转阻塞在 `receive_forever` 对测试 VM 无影响），**禁止**在测试里让链接到测试进程的 worker 异常退出把测试进程带走。

### 修正 3：初始 `Timeframe` 由 `main` 启动接线用 `instrument.timeframe_at(..)` 造好传入 worker；worker 全程只持 `Timeframe`
- 旧 summary 提过「worker 内如需要可用 `instrument.timeframe_at`」——修正：**worker 不持 `Instrument` 也不持 `Broker`/`Desk`**（R120.1）。
- `main` 在启动接线时：从初始 `Broker` 取对应槽位（或直接用 `instrument.timeframe_at(instrument, interval)` 得到初始空 `Timeframe`）→ 作为 `initial_timeframe` 参数传给 `spawn_worker` → `worker_loop` 递归参数只带 `Timeframe`。
- 这样 `timeframe_at` 在 `src/` 的真实读者就是启动接线（`main` 或其调用的启动函数），可**自然退出 G2**，不需要在 worker 里硬塞调用。

### 修正 4：worker 单步必须做「槽位 interval 匹配 + gate + 归档真推进」三重判定，拒收/未归档不发根更新
- **为什么查 interval 匹配**：`databar_processing` 的指标参数取自 `sourcebar_list` 头部 bar 的 `sourcebar.interval(qualified)`（`timeframe.gleam:365`）。`Timeframe` 本身无 `interval` 字段，`TimeframeSlotUpdate.interval` 来自 worker 槽位 key。若上游误把别周期的 bar 发进本 worker 的 `inbox`，会产生「槽位 key 是 1m、内部 settings 按 3m 算」的静默污染。`sourcebar.interval(bar)` 函数已存在（`timeframe.gleam` 内已用），worker 侧先做 `sourcebar.interval(bar) == slot_interval` 判断，不等再走 gate（SourceBar 的 interval 构造子如 `SourceBarOneMinute` 本身带周期信息，`sourcebar.interval` 是公开 reader）。
- **纯单步 `worker_step` 语义（返回 `Option(Timeframe)`，`None` = 本根未归档、无需合并根 Desk）**：
  1. `sourcebar.interval(bar) != interval` → 返回 `None`（不 emit、不改 `tf`、不发 `TimeframeSlotUpdate`）。
  2. `sourcebar_gate(bar)` 返回 `Error(_)`（未完结或校验不过）→ 返回 `None`。
  3. `Ok(qualified)` → `let archived_timeframe = timeframe.sourcebar_ingested(timeframe, qualified, emit)`；比较 `archived_timeframe.archived_databar != timeframe.archived_databar`（Gleam `!=` 对 `Option(DataBar)` record 做结构相等比较）：真变了 → `Some(archived_timeframe)`；没变（例如 `bar_admitted` 拒收使 `working_databar` 清空未归档）→ 返回 `None`（注意 `emit` 在 `working_databar_archived` 的 `None` 分支本来就没调，不会漏发也不会多发）。
- `worker_loop` 收到 `process.receive_forever(from: inbox)` 的 bar：只在 `worker_step` 返回 `Some(new_timeframe)` 时构造 `TimeframeSlotUpdate(broker_id:.., symbol:.., interval:.., timeframe:new_timeframe)` 发 `process.send(updates, ..)` 并递归持 `new_timeframe`；`None` 时原样递归 `timeframe` 不打扰 `main`。
- **并发正确性前提（写进模块 `////` 注释）**：每个 `(broker_id, symbol, interval)` 槽位**只起一个 worker**、每个槽位按顺序消费 `SourceBar`；同一槽位的 `TimeframeSlotUpdate` 都来自**同一个 sender 进程**，BEAM 保证同 sender→同 receiver（`main`）消息顺序，因此 `main` 串行 `merge_timeframe` 合并该槽位时不会旧盖新。不同槽位并发写同一 `Desk` 时，由 `main` 邮箱逐条在最新 `desk` 上 spine 写回，互不覆盖（22-18 测试已钉）。

### 修正 5：`main` 里 `desk_loop` 永久阻塞 ⇒ 窗口必须**在进 `desk_loop` 之前** `plushie.start` 好，且 `main` 里**绝不调 `plushie.wait`**
- 原因：`desk_loop` 尾递归 `receive_forever` 永不返回；若先 `desk_loop` 就永远走不到后面的启动代码，若先 `plushie.wait` 就会卡在等关窗而不合并根 `Desk`。
- `main` 内严格顺序（接线伪代码，执行时按 formatter 排版）：
  1. 构造初始 `Broker`（`Broker` 出生在启动接线，不在 bar 消息路径，R120.2；执行前用一次 grep 核 `BrokerId` 构造子与 `BinanceBroker`/`IBBroker` 构造子字段）并用 `desk.put_broker(initial_desk, broker_id, initial_broker)` 放进初始 `Desk`。
  2. `let updates = process.new_subject()`（`main` 拥有）。
  3. 对目标槽位 `plushie.start(chart_app.chart_plushie_app(interval), plushie.default_start_opts())` 拿 `instance`（非阻塞）。失败处理：不 panic 路径——若窗口起不来可打印 stderr 并不起该槽位 worker（或按组合根 fail-fast 让整个 `main` 不起循环；第一刀选**起不来就不 spawn 该 worker 并打印原因**，不 crash 其它槽位）。
  4. 用 `databar_bridge`（见 §3）包 `fn(bar) { plushie.dispatch_event(instance, chart_app.databar_feed_event(bar)) }` 得到 `emit: fn(Timeframe) -> Nil`。通道在闭包里捕获，`emit` 运行在 worker 进程内调用 `plushie.dispatch_event`（22-16 已验证 `dispatch_event` 是向 Plushie Runtime 进程发消息的外部 API，模型层 `timeframe.gleam` 依然零 Plushie import，符合 R119 与 provider 边界）。
  5. 调启动接线函数起 worker（内部走 `timeframe_worker.spawn_worker`）拿到各槽位的真实 `inbox` 句柄清单（**严禁为消 G2 写假自调**，也不许给 `desk_loop` 加无用参数）。当前 `main` 尚未接 L1 WS/REST 上游泵，为干净消费返回的 `inboxes`（避免 unused variable warning 与 R48 禁用的 `_` 前缀名）：`main` 用 `io.println` 打印一行启动就绪摘要（含 `list.length(inboxes)` 个 worker 已就绪，`gleam/io` 零新依赖）后进入 `desk_loop`。后续 L1 泵接线时，上游泵直接持有这份 `inboxes` 调 `process.send` 喂 `SourceBar`。
  6. `main` 最后调 `desk_loop(initial_desk_with_broker, updates)`。
- **范围边界**：不在 `main` 调 `plushie.wait`（那属于独立跑单窗口 demo 的 `chart_app.main`）。「关窗后退出整个 app / 清理 worker」留后续切片，本批不引入 monitor/supervisor 框架（无依赖、纯 OTP 内建原则）。

### 修正 6：L5 实时流从空 chart 起步的条件与 `emit` 扇出方式
- 已核实：首根归档 `DataBar.idx = 0`、空 chart `len = 0`，`databar_pushed` 的 `idx == len` 对从第 0 根起顺序跟随的窗口**完全吻合**；拒收根不推进 `archived_databar` 所以发给 view 的 `idx` 连续。
- **本批明确限定**：每个挂载窗口的槽位从**第 0 根归档 bar 之前**就启动好 `Instance` 并空 chart 跟随；**不在本批做**历史预热快照 seed、中途开窗补灌、关窗重开补灌（否则 `idx > 0` 的 bar 会被 `databar_pushed` 静默丢弃）。把这条限制显式写进 `docs/DESIGN-2027-01-01-overall-architecture.md` 和 `22-21` 文档，不让它成为隐藏缺陷（补课铁律）。
- 同一槽位若要推多个窗口：在接线层把多个 `delivery` 合成一个闭包（依次 `plushie.dispatch_event`）即可，`emit: fn(Timeframe) -> Nil` 签名与 R119 归档内触发位置**一字不改**。

---

## 3. 下一批 22-21：L6 Timeframe worker 泵与 `main` 启动接线（执行计划）

### 3.1 模块与函数归属（先定死，防 F7/F8 自创形态与 R50/R33 越层）
1. **新建 `src/timeframe_worker.gleam`**（模块 `timeframe_worker`，位于 `src/` 根下，与 `glibe.gleam`、`view/` 平级；**不放 `src/glibe/`**，遵守 R33「纯领域层无 actor/循环」）：
   - `////` 写清职责与并发前提（每槽位一个 worker、`SourceBar` 顺序消费、`inbox` 在 worker 进程内创建的原因即修正 1 的 FFI 事实、`process.spawn` link 语义与 R121）。函数引用一律写 `name(..)`（R102.3）。不 import `glibe` 根模块；可 `import glibe/desk`、`import glibe/timeframe`、`import glibe/api/interval`、`import glibe/api/sourcebar`、`import glibe/id` 等（绝不 import Plushie —— `timeframe_worker` 只通过参数收 `emit` 回调，保持纯领域依赖方向）。
   - `pub fn databar_bridge(deliver: fn(DataBar) -> Nil) -> fn(Timeframe) -> Nil`：
     - 纯高阶函数，返回 `fn(timeframe: Timeframe) -> Nil`：内部 `case timeframe.archived_databar { Some(bar) -> deliver(bar) None -> Nil }`。
     - 为什么存在：`working_databar_archived` 保证只在 `archived_databar == Some(新bar)` 时调 `emit`，但 `databar_bridge` 再加一道 `Some` 解包让 `deliver` 直接拿到 `DataBar`（`deliver` 在生产闭包里接 `plushie.dispatch_event(instance, chart_app.databar_feed_event(bar))`），同时让测试用假 `deliver`（发测试 Subject 或收集）**纯内存测透桥接，不碰 Plushie**。
   - `pub fn worker_step(timeframe: Timeframe, bar: SourceBar, interval: Interval, emit: fn(Timeframe) -> Nil) -> Option(Timeframe)`：
     - 按修正 4 三步判定，返回 `Some(新 Timeframe)` 或 `None`。不拆同一 record 字段（参数分属 `Timeframe`、`SourceBar` 两个 type 加独立 key 与回调）。
     - **R107 预警**：`check-split-types.sh` 可能把 4 参函数列入候选（先例 `sourcebar_ingested` 3 参已登记在 `docs/SPLIT-TYPE-ALLOWED.txt`）。若脚本报候选，按真实原因把 `src/timeframe_worker.gleam:worker_step`（以及如被抓的 `worker_loop`/`spawn_worker`）**如实登记进 `SPLIT-TYPE-ALLOWED.txt` 并在 SUMMARY 说明**；禁止为过门禁搞位置 tuple、假 record 或数字游戏（R100/R103）。允许清单新增几行就同步改对应文档计数（若有）。
   - `pub fn worker_loop(timeframe: Timeframe, inbox: process.Subject(SourceBar), updates: process.Subject(TimeframeSlotUpdate), broker_id: BrokerId, symbol: Symbol, interval: Interval, emit: fn(Timeframe) -> Nil) -> Nil`：
     - `let bar = process.receive_forever(from: inbox)`；`case worker_step(timeframe, bar, interval, emit) { Some(next_timeframe) -> { process.send(updates, TimeframeSlotUpdate(broker_id:, symbol:, interval:, timeframe: next_timeframe)); worker_loop(next_timeframe, inbox, updates, broker_id, symbol, interval, emit) } None -> worker_loop(timeframe, inbox, updates, broker_id, symbol, interval, emit) }`。
     - 参数较多但全是独立 key/句柄/函数，不组位置 tuple（R103）；若 R107 脚本抓则按上述如实登记。
   - `pub fn spawn_worker(timeframe: Timeframe, updates: process.Subject(TimeframeSlotUpdate), broker_id: BrokerId, symbol: Symbol, interval: Interval, emit: fn(Timeframe) -> Nil) -> process.Subject(SourceBar)`：
     - 严格按修正 1 握手模式：调用进程 `let ready = process.new_subject()`（`Subject(process.Subject(SourceBar))`）→ `let _ = process.spawn(fn() { let inbox = process.new_subject(); process.send(ready, inbox); worker_loop(timeframe, inbox, updates, broker_id, symbol, interval, emit) })`（spawn 返回 `Pid` 的返回值处理实测不告警即可，若告警用 `io` 或显式 `let spawned_pid = ...` 消费，禁 `_` 参数名）→ `process.receive_forever(from: ready)` 返回 worker 内建的 `inbox`。

2. **`src/glibe.gleam`（`main` 组合根，薄入口）**：
   - 新增私有（或 `pub` 供启动契约测试直测、不跑 `desk_loop`）启动装配函数，如 `start_initial_desk(broker_id, symbol, intervals, updates, deliver_for)`：负责 `put_broker` 注册初始 `Broker`（`accounts: dict.new()`）、为每个目标 `interval` 用 `instrument.timeframe_at(instrument, interval)` 造初始 `Timeframe`、用 `databar_bridge` + 注入的 `deliver_for` 构造 `emit`、调 `timeframe_worker.spawn_worker(..)` 收集 `List(Subject(SourceBar))` 并返回更新后的根 `Desk` 与 `inboxes`（用一个小具名 record `StartupState` 或直接返回 `(Desk, List(Subject(SourceBar)))`？——**禁 tuple 返回，用 2 字段具名 record 或直接返回更新后的 `Desk` 并把 `inboxes` 在函数内消费/返回 record**；优先定义 2 字段 record `WorkerWiring(desk:, inboxes:)`，归属清晰又不过 R107）。
   - `pub fn main()`：`let updates = process.new_subject()` → 调启动接线拿到 `WorkerWiring(desk:, inboxes:)`（其中 `deliver_for` 闭包内做 `plushie.start` 成功后返回 `fn(bar) { plushie.dispatch_event(instance, chart_app.databar_feed_event(bar)) }`，`plushie.start` 失败则不起该 worker）→ `io.println` 一行就绪 worker 数 → `desk_loop(wiring.desk, updates)`。`main` 内**绝不调 `plushie.wait`**。
   - `BrokerId` / `Broker` 构造子的确切写法在执行时用一次 grep 从 `src/glibe/id.gleam`、`src/glibe/broker.gleam`、`test/` 现有 fixture（如 `fixture.gleam` 或 `desk_commit_test.gleam`）照搬，不自造（F7）。

### 3.2 GDLTDD 执行顺序（严格六门禁 + 四机制脚本 bash + 每步 commit/push）
1. **PLAN / 契约**：把 `.planning/NEXT-SESSION-L6.md` 的修正与 22-21 方案浓缩写入 `.planning/phases/22-top-down-rebuild/22-21-PLAN.md`，同步 RULINGS 增 **R122**（标明哪些为 owner 原话 R120.1/R121，哪些为 **AI 依 R114 自裁**：如 `spawn` link fail-fast 选择、`worker_step` 三重判定、`databar_bridge` 桥接、`spawn_worker` 进程内 `new_subject` 握手、窗口先于 `desk_loop` 启动且 `main` 不 `plushie.wait`、窗口从第 0 根空 chart 跟随的边界）。单独 `docs` commit + push。
2. **Step B 纯骨架**：写 `src/timeframe_worker.gleam` 全部 `////` / type / `///` / 类型签名 + `todo` 骨架；`src/glibe.gleam` 接好 import 与函数签名骨架（若改签名连带旧测试只许机械参数适配）。跑六门禁与四个 `bash scripts/check-*.sh`（`todo` 允许 WARN 但记录 WAE 数），提交 push。
   - 注意：Step B 若 `todo` 未填体，旧测试须仍全过（229 passed）；**Step B 不要删 `DEAD-CODE-ALLOWED.txt` 里的 3 个函数**（骨架里 `todo` 不算调用读者，等 GREEN 填体真调用后再删）。
3. **纯 `test/` RED**：新增 `test/timeframe_worker_test.gleam`（文件名**禁止含纯数字段**如 `_221_`，防 gleeunit 模块名解析 bug！）测试至少覆盖：
   - `worker_step` 未完结 `closed == Some(False)` 返回 `None`、不 emit、不改 `tf`；
   - `worker_step` 错周期 bar（`bar` 是 3m 但 `interval` 传 1m）返回 `None`；
   - `worker_step` 连续合格根返回 `Some` 且 `archived_databar` 依次 idx 0、1、`working_databar == None`，每次恰好 emit 一次且回调收到的是归档后新 record；
   - `databar_bridge` 对 `archived_databar = Some` 调一次 `deliver`、对 `None` 不调（纯假回调测试）；
   - `spawn_worker` + `worker_loop` **真进程集成测试**：在测试进程建 `updates = process.new_subject()` 和收集 `emit` 次数的 `emit_log = process.new_subject()`，调 `spawn_worker` 拿到返回的 `inbox` 后，**从测试进程** `process.send(inbox, bar)`（这一步直接钉死修正 1：若 `inbox` 在测试进程创建而非 worker 内创建，消息会发回测试进程邮箱而非 worker，测试收不到 `updates` 和 `emit_log` 而超时变红！），用 `process.receive(from: updates, within: 1000)` 断言收到 `TimeframeSlotUpdate` 且字段匹配；发未完结 bar 断言 `process.receive(from: emit_log, within: 100)` 超时收不到、再发下一根合格 bar 仍能在 1000ms 内收到正确合并结果（证明循环未死、拒收根被跳过）。
   - 若给 `glibe.gleam` 加了可测启动装配纯函数，补「初始 `Broker` 已注册、`merge_timeframe` 不再返回 `MergeErrorBrokerMissing`、多 interval 槽位互不覆盖」测试（测试里 `deliver_for` 用纯假回调，不 `plushie.start`）。
   - 真跑确认 RED（`gleam test` 有真实 failures 而非编译错误；记录 `X passed, Y failures`），纯 `test/` commit + push。
4. **纯 `src/` GREEN**：填体所有 `todo` 与启动接线；**只有确认 `src/` 真调用后才从 `docs/DEAD-CODE-ALLOWED.txt` 移除对应行**（`sourcebar_gate`、`sourcebar_ingested` 预计必移除；`timeframe_at` 仅当启动接线真调用它时才移除）。跑全部门禁，若 G2 报新候选（如启动 helper 未被 `src/` 调）**如实修调用或如实登记**，禁假自调。提交 push。
   - 预期GREEN数字（供核对，以实测为准）：测试从 229 增至 ~236+；WAE 回到基线 **11**（`todo` 警告清零，不得新增未用 import——改测试 import 清理单独先 commit）；G2 与 allowlist 计数同步（若移除 2 个则 G2 32 / allowlist 33；移除 3 个则 G2 31 / allowlist 32），同步 `docs/UNUSED-SYMBOLS.md` §1 表格行数与行号、`docs/DEBT-REGISTER.md` 索引与结清说明、`docs/DELETED-SYMBOLS.txt`（如需把已删的 AI 临时符号防复活才加，正常新符号不加）。
5. **变异验证（隔离临时 worktree 跑，主仓只留绿代码；恢复后必须隔秒 `touch` 并确认日志含 `Compiling glibe`）**：
   - M1：去掉 `worker_step` 的 interval 匹配判断 → 「错周期 bar」测试必须红。
   - M2：去掉 `sourcebar_gate` 判定直接喂 `sourcebar_ingested` → 「未完结 bar 拒收」测试必须红（注意 `sourcebar_ingested` 自身不 gate）。
   - M3：`spawn_worker` 改在调用进程里 `let inbox = process.new_subject()`（模拟修正 1 的错误写法）→ 真进程集成测试必须**超时失败红**（证明测试真咬得住 Subject owner 路由）。跑完 `git worktree remove --force` 清理临时 worktree，主仓复测确认 `229+/no failures`。
6. **Step E 收尾**：写 `22-21-SUMMARY.md`，同步 `.planning/ROADMAP.md`、`docs/STATE.md`、`docs/DESIGN-2027-01-01-overall-architecture.md`（L2/L6 读者已接通、源文件数 31 → 32、空 chart 从第 0 根跟随边界）、`README.md` 测试数、`docs/UNUSED-SYMBOLS.md`、`docs/DEBT-REGISTER.md`、`docs/RULINGS.md`、`.workbuddy/memory/2027-01-02.md`（或执行当日日期文件），删或标记 `.planning/NEXT-SESSION-L6.md` 为「22-21 已完成，历史交接存档」（若下一切片继续用交接文档，改写为最新下一批交接）。`MemoryUpdate` 更新长期记忆。commit + push，核 `git rev-parse HEAD origin/some-list-to-dict` 一致、`git status --short` 干净。

### 3.3 门禁命令速查（本机已验证，必须照抄防坑）
- 机制脚本必须 `bash`（含 `<(...)`，用 `sh` 会语法报错造成假绿）：
  `for s in scripts/check-*.sh; do bash "$s" || exit 1; done`
- 六门禁：`gleam format --check src test`、`gleam check`、`gleam test`、`gleam docs build`、`gleam export package-interface`、`gleam build --warnings-as-errors`（WAE 预算 = 基线 11，退出码非零属预期，数 `warnings generated` 或日志 warning 数核对恰好 11）。
- 变异脚本 `set -e -o pipefail`，日志落 `/tmp` 后核内容；恢复源码用 `cp` 后**隔 2 秒 `touch` 源文件**并 `grep -c "Compiling glibe"` 确认重编。
- 提交只 `git add` 本批文件，**禁 `--amend`、禁 force push**；每次完成一个可独立验证步骤立即 commit + push `origin some-list-to-dict`。

---

## 4. 继续挂起 / 本批不做（别顺手越界）
- **不做** K 线 canvas 细节、不改 `chart_app.gleam` 的 `databar_pushed` 逻辑与 `view`（R116.7 整体优先于细节）。
- **不做** L1 provider WS/REST 真实网络泵接入（Binance WS 生产源喂 `inboxes` 是下下步，届时再核 R115.2 provider API 完结标志与 L1 原生类型到 `SourceBar` 转换门）；本批只到「worker 泵 + 进程拓扑 + 窗口 `emit` 闭包接线 + 根 `Desk` 合并循环」闭环。若 `main` 挂载真实窗口会让 `gleam run` 默认开 OS 窗口：保留现状即可（`gleam test` 不执行 `main`）；正式单测**严禁**调用 `main()` 或 `plushie.start`（避免 WorkBuddy 环境 `CODEBUDDY_SKILL_TIERS` 导致 renderer FFI `Badarg` 与链接退出波及测试进程）。
- **不碰** R115.1 `AccountEntry`/`account_entry_applied`（继续暂停，WAE 3 条挂账）；**不启动** 22-13 Binance 交易研究（须 owner 明确积分/启动令）；不动 IB 22-11a/b/c 细节与 `keepUpToDate=True` partial 禁直喂契约；不碰 R116.2 `apply_manual_strategy`、R116.3 无关闲置符号清理、22-12 废弃终检。
- 预算纪律：owner 本次说剩余约 **44.18** 积分只够写 review 与交接文档（本文即为此而写）；**新会话执行 22-21 前先看 owner 给的可用积分**，积分不足一整批时优先做文档/PLAN/RULINGS 落盘 + Step B，不要半路停在未提交工作区（Git 铁律：每完成一个可独立验证步骤立即 commit + push）。

---

## 5. 新会话开启方式（复制下面这段给新会话即可）

```text
工作目录 /Users/jk/gits/hub/tools_ib/glibe，分支 some-list-to-dict，目标 erlang，纯 BEAM 无 JS。
请读 .planning/NEXT-SESSION-L6.md（含当前实测基线、6 条经源码/FFI 核实的 review 修正、22-21 完整 GDLTDD 计划、门禁命令与变异矩阵）以及其中列出的现行源码文件，按 22-21 计划继续执行。
硬性提醒：
1. 严格 GDLTDD：PLAN/RULINGS → Step B 骨架 → 纯 test RED（真跑记录 X passed, Y failures）→ 纯 src GREEN → 隔离 worktree 变异 → Step E 文档与 memory 同步。每完成一个可独立验证步骤立即普通 git commit 并 push origin some-list-to-dict，禁 --amend、禁 force push。
2. 四个机制脚本一律 bash scripts/check-*.sh；测试文件名不得含纯数字段；恢复变异备份后隔秒 touch 并确认 Compiling glibe 重编；禁 rm -rf build / gleam clean / Python 文件操作 / sed 改文件（用 Edit/Write）。
3. 测试绝不调用 main() 或 plushie.start（不弹 OS 窗口、不依赖 CODEBUDDY_SKILL_TIERS 环境清理）。
4. worker 的 inbox 必须在 worker 进程内部 process.new_subject() 再经 ready Subject 握手交还；main 在进 desk_loop 前完成 put_broker 初始注册与 plushie.start 窗口挂载，main 里绝不调 plushie.wait。
5. R113：不引用任何待决专属文档或条目；R114：能按四原则自裁的直接做并标注 AI 自裁，不问 owner 可自裁的问题。先简要确认当前剩余积分预算再动手，积分紧就先落 PLAN/RULINGS 与 Step B。
```
