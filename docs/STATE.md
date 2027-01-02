# State — glibe

Measured facts. Each line carries the day it was taken, so a later reader can
tell a measurement from an intention. **The newest section is the state.** Older
sections are kept as history, not as the current answer.

> **下一批入口（2027-01-02 交接）**：新会话直接读 **`.planning/NEXT-SESSION-L6.md`**——含 L6 worker 泵/启动接线的 6 条源码+FFI review 修正（worker `inbox` 须在 worker 进程内 `new_subject` 握手、`process.spawn` 实为 link、`main` 禁 `plushie.wait` 等）、22-21 GDLTDD 步骤、门禁与变异矩阵、可直接复制的新会话 prompt。

## 2027-01-02（当前最新 — 22-20 闭环：R121 BEAM `spawn` 不禁止 + R120.4 撤并 `desk_runtime` 回 `desk.gleam`）

- **owner 两条指示（2027-01-02）**：①*"BEAM语境里面的spawn我不禁止，我禁止的是Nodejs语境里的spawn函数，会造成资源耗竭。"* ②*"你评估一下，desk_runtime module 有必要从 desk module 分离出来吗？"*
- **R121（owner law）**：BEAM `process.spawn` 不禁止，是 L6 并发 worker 正规机制；禁的是 Node.js `spawn`。22-19 文档里把「不 spawn 新进程」加粗当卖点的措辞已清理为中性事实（`desk_loop` 在 `main` 同进程内执行 ⇒ 共享 `main` 邮箱）。
- **R120.4（AI 评估自裁，非 owner 逐字改 R50）**：`desk_runtime` 单独成模块**没必要** ⇒ 已删除 `src/desk_runtime.gleam`：
  - `TimeframeSlotUpdate`（`src/glibe/desk.gleam:84`）、`MergeError`（`:96`）、`merge_timeframe`（`:107`）并入 **`src/glibe/desk.gleam`**（它们就是 `Desk` 值的纯更新，R81 同归属；内部只组合各层公开 `put_*`，不直接改下层 Dict，区别于 R50 批的 `put_timeframe_under`）。
  - `desk_loop` 作**私有函数**放回 `src/glibe.gleam`（`main` 在 `:38`）紧邻 `main`（`receive_forever` 循环是 actor 侧，按 R33 不进 `desk.gleam`）。同进程尾递归执行，根 `Desk` 仍在 `main` 进程栈上。
  - worker 届时 `import glibe/desk` 拿消息契约，不 import `glibe` 入口模块，无反向依赖问题。
- **当前实测**：`229 passed, no failures`；六门禁全过；WAE **11**；R107 **22**；DELETED-SYMBOLS 无残留；provider 边界 **31** 源文件 0 违规；G2 **34** / allowlist **35**。`UNUSED-SYMBOLS` §2 因 `TimeframeSlotUpdate` 获 `glibe.gleam` 类型引用移出而由 25 变 **24**（`DEBT-REGISTER` 索引同步）。M1 变异在最终 `desk.gleam` 上（确认 `Compiling glibe` 真重编）跑出 **`226 passed, 3 failures`**，恢复字节一致并 touch 重编后回 **`229 passed`**。工作区原有 `.gitignore` 未提交改动仍未触碰。

## 2027-01-02（历史 — 22-19 闭环：R120.3 `Desk` 生成/更新落点复核，契约与合并循环迁至 `src/desk_runtime.gleam`；模块落点已被同日 22-20 R120.4 取代）

- **owner 提问（2027-01-02）**：*"在glibe main 中，Desk将是合适的生成和更新所在吗？如果不合适及时发现和修改，不要因为曾经是我的建议就当作是对的。"*
- **实判（R120.3）**：`main` 进程局部持有根 `Desk` 并串行合并**合适、保留**（`main` 直接调 `desk_runtime.desk_loop` 尾递归，不 spawn 新进程，`desk` 仍在 `main` 栈上、收的是 `main` 邮箱）；但把消息类型 `TimeframeSlotUpdate` 与合并函数 `merge_timeframe`/`desk_loop` 放在 `glibe` 入口模块内**不合适**（worker 发消息须 `import` 它，而 `main` spawn worker 又要 import worker ⇒ 循环依赖方向），也不能挪去 `desk.gleam`（撞 R50 禁 Desk 层下钻 Timeframe）。
- **代码改动（纯归属重构，签名与逻辑零变化）**：新增 `src/desk_runtime.gleam`（`TimeframeSlotUpdate:35`、`MergeError:47`、`merge_timeframe:57`、`desk_loop:78`）；`src/glibe.gleam` 薄化为 `main:26`（构造初始 `Desk` + `new_subject()` + 调 `desk_runtime.desk_loop`）。测试仅改 `desk_commit_test.gleam` 的 import 与调用模块名指向 `desk_runtime`，断言未改。
- **当前实测**：`229 passed, no failures`；六门禁全过；WAE **11**；R107 **22**；DELETED-SYMBOLS 无残留；provider 边界 **32** 文件 0 违规；G2 **34** / allowlist **35**（`UNUSED-SYMBOLS` §2 仍 **25** 项，仅更新两条路径行号）。
- **R56 变异补证**：对搬迁后的 `desk_runtime.merge_timeframe` 注入 M1（合并返回 `Ok(desk)`）⇒ **`226 passed, 3 failures`**（精确红）；恢复 `diff` 字节一致后按当前时间 `touch` 源文件并确认 `Compiling glibe` 真重编 ⇒ 复测 **`229 passed, no failures`**（坑：直接 `cp` 恢复 mtime 未变会让 Gleam 增量编译跳过重编，第一次复测跑了旧变异 beam `226/3`，已纠正）。
- **下一步**：L6 Timeframe worker 泵与 `main` 启动接线（启动时用 `desk.put_broker` 注册初始 `Broker`、spawn worker 传 `updates` Subject、为窗口构造捕获 Plushie `Instance` 的 `emit` 闭包），接上后 `sourcebar_gate`/`sourcebar_ingested` 退出 G2。

## 2027-01-02（历史 — 22-18 闭环：根 `Desk` 在 `main` 合并、SourceBar 入口归 Timeframe 层、旧 `desk_ingest` 退役）

- **owner 依据**：R119（19:38 Timeframe 层入口 + 归档内 emit）→ R120（19:49 牵一发而动全身沿 type value 更新回 `Desk`，关注点 ①何时变整体 Desk ②SourceBar 为何放到 Desk 层，授权 AI 实判）→ R120.1（19:52 逐字：「desk 可以放在整个项目的main函数里面」）。
- **落地代码**：`src/glibe.gleam` 现持有 `TimeframeSlotUpdate`（4 具名 key/bar 字段）、`MergeError`（`MergeErrorBrokerMissing(BrokerId)`）、纯合并 `merge_timeframe(desk, update) -> Result(Desk, MergeError)`（2 参数，只调 `broker.instrument_at` + `instrument.put_timeframe` + `broker.put_instrument` + `desk.put_broker`，**无 SourceBar gate、无 `missing_broker`、零 `databar_dict` 查询**）、私有 `desk_loop`（`process.receive_forever` 串行合并）与 `main`（在函数内构造初始 `Desk` 和 `Subject` 并循环）。`merge_timeframe` 由 `desk_loop` 在 `src/` 真实调用。
- **退役**：`src/glibe/desk_ingest.gleam` 与 `test/desk_ingest_test.gleam` 按 GDLTDD 删除（设计取代非 R116.3 误删）；`ingest_sourcebar` 登记 `docs/DELETED-SYMBOLS.txt` 防复活；`desk.gleam` 与 `ib/sourcebar.gleam` 注释旧引用已清理。
- **提交链**：定稿 `5e0f20e`（R120.2）→ Step B `0aa040d`（235 passed，临时 WAE 12 = 11 + 1 条骨架 `update` 未用参数）→ 纯 test RED `dfc918c`（**`225 passed, 4 failures`**，4 个全为真断言红）→ 测试残留 import 清理 `c409498` → 纯 src GREEN `19b2b5f` → Step E 文档同步。
- **当前实测**：裸 `gleam test` = **`229 passed, no failures`**；六门禁全过；WAE = **11**；R107 允许清单 **22**（22 候选已登记）；DELETED-SYMBOLS **无残留**；provider 边界扫 **31** 个源文件 0 违规；G2 候选 **34** / allowlist 非注释 **35**（`ingest_sourcebar` 出列，但 `desk_ingest` 原是 `sourcebar_gate`、`sourcebar_ingested`、`instrument.timeframe_at` 唯一 `src/` 调用方，三者如实登记待 L6 worker 泵接线，未伪造自调；`UNUSED-SYMBOLS` §1 **35** 项 = allowlist 35、§1.1 备查 **5** 项、§2 **25** 项、§3 **7** 个模块；`DEBT-REGISTER` §1 **5** 入口不变，§5 换登记 3 个新无 `src/` 调用者函数）。
- **变异实测**（3 个隔离临时 worktree 并行跑，已清理）：M1 删合并写回 ⇒ `226 passed, 3 failures`（3 个合并测试红）；M2 用新空 `Instrument` 覆盖写回（抹掉兄弟槽位）⇒ `228 passed, 1 failures`（兄弟 interval 守护精确红）；M3 缺失 broker 返回 `Ok(desk)` 静默吞掉 ⇒ `228 passed, 1 failures`（typed error 测试精确红）。
- **待下次整体接线项（非本批代码缺陷）**：L6 worker 泵尚未在 `src/` 拉起（故 `sourcebar_gate`/`sourcebar_ingested`/`timeframe_at` 暂登记 G2 allowlist）；`src/glibe.gleam` `main` 当前是根 `Desk` 合并循环骨架，尚未 spawn provider 泵 / Plushie `Instance`（留 L6 进程泵与 22-11/22-13 各自接线批次，不深入细节，守 R116.7）。工作区原有未提交 `.gitignore`（`.crush/`）改动保持未暂存未触碰。

## 2027-01-01（历史 — R120：整体 Desk type value 更新时机与 SourceBar 入口归属；22-18 仅立项未动代码）

- **owner 19:49 指示 + 授权 AI 实判**（R120，逐字原话见 `docs/RULINGS.md`）：整体 `Desk` 最终仍走 Gleam 经典不可变 type value 更新链重建；两个关注点：①什么时候变整体 `Desk` ②函数放在哪一层（`sourcebar` 为什么直接放到 Desk 里）。owner 明确说可据实际判断 AI 选择对错，并因积分不多要求先记文档与任务、下次完成。
- **事实核查**：`Desk` record 本身只有 `brokers`（`src/glibe/desk.gleam:54-56`），无 `SourceBar` 字段；`SourceBar` 存在 `Timeframe.growing_target_sourcebar`/`sourcebar_list`（`timeframe.gleam:177-179`）属既有设计。把 `SourceBar` 放到 Desk 入口的是 AI 方案乙 `desk_ingest.ingest_sourcebar(desk, IngestRequest(..., sourcebar, missing_broker), emit)`（`desk_ingest.gleam:34-41,68-110`）。
- **AI 实判（已标非 owner 逐字）**：owner 直觉对，`desk_ingest` 作为 SourceBar 入口不恰当——越层 gate 与 `:94` 查 `databar_dict` 猜归档（违 R50/R110）、夹带 `missing_broker` 接生职责、把 `Desk -> Desk` 当每根 bar 并发单元会旧快照互相覆盖丢更新。
- **结论方向（详见 R120）**：view 的 `emit` 保持 R119 在 `working_databar_archived` 内立即触发、不等根 `Desk`；整体 `Desk` 在本根 `Timeframe` 算完后沿 `put_timeframe → put_instrument → put_broker` spine 一次性写回，并由**唯一根 `Desk` 持有者**串行合并替换（同步单流在下一根前立即提交；并发单元不得各拿旧 `Desk` 快照整棵覆盖）。跨层写回只是组合接线，不含 SourceBar gate/`idx` 逻辑。
- **R120.1（owner 19:52 law，逐字「desk 可以放在整个项目的main函数里面」）**：唯一根 `Desk` 的家定死在 `src/glibe.gleam` 的 `main` 函数里（作局部循环状态 `loop(desk)` / `let` 绑定持有），这同时定死了 R120 的「唯一 Desk 持有者 = `main` 所在进程循环」并消除旧 DESIGN §3 的「局部 `Desk` 副本 vs 顶层 `Desk` 二选一」悬案——worker 进程只持有/计算 `Timeframe`、无整棵 `Desk` 副本；并发结果发回 `main` 邮箱串行合并进最新 `desk`（纯合并函数供单测直接 RED→GREEN，测试不调 `main()` 无限循环）；view 的 `emit` 仍由闭包在归档内立即触发、不经 `main` 邮箱排队。
- **本批代码零改动**：仅文档（RULINGS R120/R120.1、`.planning/phases/22-top-down-rebuild/22-18-PLAN.md` 完整下次执行清单、DESIGN §2/§3、ROADMAP、STATE、memory）。当前实测基线仍为 22-17 GREEN 收尾时的 **`235 passed, no failures`**、WAE **11**、R107 **23**、G2 **32** / allowlist **33**。

## 2027-01-01（22-17 闭环 — R119 Timeframe 层入口 + 归档内 emit）

## 2027-01-01（历史 — 22-17 R119：Timeframe 层定位 + `working_databar_archived` 内 emit event 闭环）

- **R119 law（owner 2027-01-01 19:38 两段原话，`docs/RULINGS.md` R119）**：
  - 单根 bar 处理函数定位在 **`Timeframe` 层**（`timeframe.sourcebar_gate(sourcebar)` → `timeframe.sourcebar_ingested(tf, qualified, emit)`，`Timeframe` 进 `Timeframe` 出），**不每次惊动顶层 `Desk`**；对 `Instrument` 来说只是 `Instrument.timeframes`（owner 口语 `timeframe_dict`）对应 `interval` 槽位一项变动（R50/R59），各 `Timeframe` 按自己节奏更新、可在不同并发单元独立推进（分布式/并发计算要求）。
  - update/view 触发点**直接放在 `working_databar_archived()` 里面调用（emit event）**（取代 R118 §3 的 AI 自裁外部触发细则，R118 §1/§2 静止态判据保留）：`working_databar_archived(timeframe, emit)` 的 `Some` 分支先构造 `archived_timeframe`（`working_databar: None`、新 `archived_databar`、已更新 `databar_dict`），立即调 `emit(archived_timeframe)` 一次再返回；`None` 分支**绝不 emit**（无归档 = 不触发 view，构造保证）。
  - 内管 `databar_processing(timeframe)` 保持单参数纯函数不动（R95）；`emit: fn(Timeframe) -> Nil` 由接线处闭包捕获通道（R40-A/R58），模型层不 import UI、不持有 Subject/Instance 字段（R60）。
  - **AI 设想 vs owner 原话分清**：`desk_ingest.ingest_sourcebar` 是 22-05 AI 方案乙（非 owner 逐字），按 R116.3 保留、加第 3 参 `emit` 透传，定位降为可选跨三层 holder 槽位写回工具，不再承担 view 触发。
- **22-17 提交链（已 push）**：PLAN+R119 `c2ae526` → Step B `f5f0ec8`（骨架暂不调 `emit`，旧测试机械适配后 `229 passed`、临时 WAE 恰 12 在 `timeframe.gleam:786:3`）→ 纯 `test/` RED `19405bf`（新文件 `test/glibe/archive_emit_test.gleam` 6 测试，**`231 passed, 4 failures`** 全真断言红于 `process.receive` 未收到 emit）→ GREEN `729d456`（**`235 passed, no failures`**，WAE 回 11）→ Step E。详见 `22-17-SUMMARY.md`。
- **3 个定向变异（隔离临时 worktree，已清理）全部精确红**：M1 删 `emit` → 4 个正例红（231/4）；M2 `None` 也 emit → 仅 `empty_working_never_emits` 1 红（234/1）；M3 传更新前旧 `timeframe` → 4 个正例静止态断言红（231/4）。
- **当前实测**：裸 `gleam test` = **235 passed, no failures**（纯内存测试，零 renderer）；六门禁全过；**WAE = 11**（基线不变）；G2 候选 **32** / `DEAD-CODE-ALLOWED` 非注释 **33**（不变）；`UNUSED-SYMBOLS` §1 **33** 项、§1.1 备查 **5** 项；`DEBT-REGISTER` §1 **5** 入口（`ingest_sourcebar` 行号与描述已同步）；R107 允许清单 **23** 条（新增 `sourcebar_ingested`、`ingest_sourcebar` 透传 `emit` 闭包两条）；四机制 `bash` 全绿；`src/glibe` 对 UI 包 import 为 0。
- **下一步主线（R116.7 整体架构优先）**：L6 组合根与并发拓扑接线——provider 数据泵产出合格 `SourceBar` 后在各 `Timeframe` 层并发处理，`emit` 闭包从入参 `archived_databar` 直读并调 `plushie.dispatch_event(instance, chart_app.databar_feed_event(bar))` 分发到各独立 Plushie `Instance`；不深入 canvas/L1/L4 细节、不提前做 22-13，状态归属事项按 R113 只留专属待决文档（对话不提）。

## 2027-01-01（22-16 L5 实时喂入接缝闭环；R117.3 Elixir `Application` 语义补正）

- **22-16 DONE**（PLAN `9490e4c` → Step B `9801c0b`（临时 WAE 恰 13）→ 纯 test RED `edb7e9a`（**`225 passed, 4 failures`**，测试 1 真断言红 + 3 个 `todo` 崩溃）→ GREEN `ee06de4`（**`229 passed, no failures`**）→ R117.3 补正 `67bb263` → 纯 test 变异补强 `04ffa25` → Step E 文档同步）。详见 `22-16-SUMMARY.md`。
- **L5↔L6 实时喂入接缝（`src/view/chart_app.gleam`）**：
  - 外部数据泵调 `plushie.dispatch_event(instance, chart_app.databar_feed_event(bar))`（每个独立窗口实例各自 `plushie.start`，R117 多实例隔离）。事件为私有 tag `"chart_feed"` 的 `Stream(StreamEvent(tag, value: dynamic.bit_array(term_to_binary(bar))))`（R89 ETF 零 JSON、零强转 FFI、零 timer/poll）。
  - `update` 的 `Stream` 分支：私有 tag 比对 + `decode.run(value, decode.bit_array)` + `platform.try_call(fn() { binary_to_term(bits) })`。**实测坑点**：BEAM 上 `String` 就是 `BitArray`，`decode.bit_array` 会放行非 ETF 字符串字节，必须靠 `try_call` 兜住 `Badarg`（由测试 3 真抓出并修复；批量脚本必须 `set -e -o pipefail` 防 `| tail` 掩盖测试失败）。
  - `databar_pushed` 连续 `idx` 守护：仅 `bar.idx == bar_stream_chart.len(model.chart)` 时 `bar_stream_chart.push`，重复根与跳空/乱序根忽略（回补归 L6 泵）。
- **R117.3 law（owner「application in Elixir is very different」）**：Elixir `Application` 是 `use Application` behaviour（`start/2` 起根监督树，配 `mix.exs` `def application` 的 `mod:`/`extra_applications:`）+ OTP application controller 管理的**节点级唯一**生命周期（依 owner `exib` 源码与本机 `elixir` 实测核实），不是静态 `.app` 文件别名、**不是**多实例句柄。Plushie `App` 只是 MVU 回调描述值，`plushie.start` 多次起多个普通监督子树 `Instance`，每个实例不是一个 `application`。已同步 `RULINGS.md` R117.3、`chart_app.gleam` `////`、`DEVELOPER_GUIDE.md`。
- **当前实测**：裸 `gleam test` = **229 passed, no failures**（纯内存测试，零 renderer）；六门禁全过；**WAE = 11**（IB 8 + R115.1 挂账 3，骨架临时 WAE 0）；G2 候选 **32**、`DEAD-CODE-ALLOWED` 非注释 **33**（`databar_pushed` 获 `update` 真实读者退出 G2/allowlist 入 `UNUSED-SYMBOLS` §1.1 备查[现 5 项]，`databar_feed_event` 入 G2/allowlist 与 §1[仍 33 项]；`DEBT-REGISTER` §1 仍 **5** 入口）；R107 21 条；四机制 `bash` 全绿；`src/glibe` 对 UI 包 import 为 0；`src/` `<**human:` = 0。
- **运行时与变异补证**：4 变异（在 4 个隔离临时 worktree 全新编译并行跑，零主仓 build/源码触碰）全部精确抓红（M1 2 failures、M2 6 failures、M3 1 failure、M4 载荷损坏 3 failures；M3 红于 `04ffa25` 新补的「错误 tag + 合法 ETF 载荷」断言）。隔离 worktree 中 `env -u CODEBUDDY_SKILL_TIERS` 下 `plushie/testing` mock 会话探针 `230 passed`；真实双 `plushie.start` 实例 `dispatch_event` 探针 `LIVE_PROBE_OK`（多实例隔离、跳空/重复忽略、垃圾字节与错 tag 防崩、`get_tree` 均通）。已清理孤儿探针 `.beam` 与全部临时 worktree（教训：gleeunit 按 ebin 扫 `.beam`；`plushie.start` 会 link supervisor，`plushie.stop` 前需 `unlink` 或在独立进程跑）。`README.md` 已补喂数示例与 `env -u CODEBUDDY_SKILL_TIERS` 排障。
- **下一步主线（owner 14:47 授权 + R116.7）**：L1–L5 契约与 L5↔L6 消息通道已齐；继续 L6 组合根（`src/glibe.gleam` `main` 仍 `Hello, world!`）与数据泵→`ingest_sourcebar`→分发到多个独立 Plushie `Instance` 的整体接线设计/骨架边界（不深入 canvas/L1/L4 细节，不提前做 22-13，状态归属事项按 R113 只留专属待决文档）。

## 2027-01-01（22-15 L5 Plushie UI 边界 RED→GREEN 闭环；R116.6 无 Rust 实测与 R117 app 语义 law）

- **22-15 DONE**（PLAN `b4c0172` → Step B `468c6d9` + 漏 `Option` 导入修复 `926a049` → R117 更名 `8b10df1`/`05906ba` → 纯 test RED `d8b85b7`（**`215 passed, 10 failures`**，全部为新骨架 `todo` 崩溃）→ 纯 test 补强 `def1f84` → GREEN `bddcf63`（**`225 passed, no failures`**）→ Step E 文档同步）。详见 `22-15-SUMMARY.md`（含 21 条 Step B 临时 WAE 逐行 gap list，GREEN 已全部清零）。
- **依赖与 Plushie 安装事实（R116.6）**：已 `gleam remove mist`、`gleam remove wisp`（0 import 死 web 依赖），`gleam add plushie_gleam bar_stream_chart`（`plushie_gleam 0.6.0`、`bar_stream_chart 1.2.1`）；根级 `plushie_rust_version = "0.7.1"` 只指定预编译二进制版本，`gleam run -m plushie/download` 实测 `Checksum verified.` **无需 Rust 工具链**（更正 AI 早先推断笔误，非项目 issue）。`README.md` 与 `DEVELOPER_GUIDE.md` 已补官方安装说明。
- **R117 law 与命名**：`docs/RULINGS.md` 落 R117（`app`/`application` 只能在 BEAM/Elixir 语境理解：OTP `otp_app`、Plushie `App` 描述值 vs `plushie.start` 监督树多 `Instance` 并发、非 SwiftUI 单一 `App`）；`chart_application` 更名 `chart_plushie_app`。
- **L5 三模块落位**（`src/view/` 边界目录，纯领域 `src/glibe/` 对 `plushie`/`bar_stream_chart` import 实测为 **0**）：
  - `src/view/chart_projection.gleam`：`databar_to_chart_bar`（`DataBar` 14 同名字段 + `action`→`signal` 四态映射；不映射期权 `SignalCall`/`SignalPut`）。
  - `src/view/branch_projection.gleam`：`BranchSummary` 与 `branch_summary`（真实调用 `branch.lower_case_type_name`/`branch_size`/`start_end_move`/`enter_exit_move`，4 个函数退出 G2 欠账）。
  - `src/view/chart_app.gleam`：`Model`/`initial_model`/`databar_pushed`/`update`/`view`/`chart_plushie_app`/`main`（Plushie 0.6.0 `view -> List(Node)`、`app.simple` MVU 壳；K 线 canvas shape 翻译按 R116.7 留到细节阶段）。
  - **库语义坑点实测**：`bar_stream_chart` 的 `count = bar.idx + 1`（`len` 返回它，**不是推入次数**）；变异 4（清空重推）首轮因此假绿存活，已用 `candle_shapes` 精确列表形状断言补强并在纯测试 commit `def1f84` 中先提交、验变异必红。5 个变异最终全部精确抓红，全程未删 `build/`。
- **当前实测**：`gleam test` = **225 passed, no failures**；六门禁全过；**WAE = 11**（IB 基线 8 + R115.1 挂账 3，骨架临时 WAE 0）；`DEAD-CODE-ALLOWED` 非注释 33 条（G2 候选 32），`SPLIT-TYPE-ALLOWED` 21 条；`UNUSED-SYMBOLS.md` 同步为 33 个无读者 `pub fn`（另 4 个已接回备查）+ 25 个 `pub type` + 8 个待外部接线模块；`src/` `<**human:` 批注 **0** 处；四机制全绿（须用 `bash` 跑脚本，勿用 `sh`）。
- **下一步主线（owner 14:47「按照你的规划继续」+ R116.7）**：继续整体架构层推进（L6 组合根/BEAM 进程拓扑与 L1→L2 数据泵接线边界梳理，不填 L1/L4 细节 body、不做 canvas 细节翻译；多进程状态归属边界按 R113 只留在专属待决文档跟踪）。

## 2027-01-01（owner R116 七条 law 落地；主线转入「先整体架构，后细节」）

- **owner 2027-01-01 11:31 七条新 law** 已逐字记入 `docs/RULINGS.md` **R116**（R116.1–R116.7），专属待决文档未在对话展开（按 R113）。
- **`<**human:` 批注状态**：`src/` 内 **0 处**（原 7 处经逐条核实代码已修复，按 R116.1/R116.4 授权删除于纯注释 commit **`0a37f2f`**；原文均已在 `docs/RULINGS.md` 与各 issue 报告留档，映射表见总纲 §6）。
- **未用符号专档**：新增 **`docs/UNUSED-SYMBOLS.md`**（35 个无 `src/` 非测试读者的 `pub fn`、23 个跨模块无类型名引用的 `pub type`、6 个未被其它 `src/` 模块 import 的边界模块），按 R116.3 **全部暂不删除**，供以后裁定保留/清理；`DEAD-CODE-ALLOWED.txt` 门禁清单保持不缩。
- **UI 裁定**：UI = **Plushie**（先遣 `try_plushie` 已验证，hex 包 `plushie_gleam 0.6.0`）+ 自研 **`bar_stream_chart`**（纯 Gleam，hex 已有、本地仓库 1.2.1，`push` 增量，`Bar` 15 字段中 14 个与 `DataBar` 同名同型）；覆盖 R24 与 R35 的 SwiftUI 栈指向，保留 R30/R35 纯函数 View 原则；纯领域零 UI import。
- **整体架构设计已落纸**：`docs/DESIGN-2027-01-01-overall-architecture.md`（L0–L6 六层边界、UI 内部三层、全仓 29 个源文件归属表、缺口骨架 Step B 清单）。其中发现 `gleam.toml` 残留 0 import 的 web 依赖 `mist`/`wisp`，拟在 UI 骨架批次移除并加 `plushie_gleam`/`bar_stream_chart`（本步未改 `gleam.toml`）。
- **下一步主线（R116.7）**：继续 PDCA 从大到小，**先完成整体架构骨架**（只立 `////`/`///`/types/`todo` 骨架，不填细节 body），已有细节（IB 8 条基线 WAE、`trading_management` 3 条 R115.1 挂账、手工策略 dict 细节等）原样保留；整体架构搭成并经 owner 复核后再按 GDLTDD 做细节实现。
- **实测不变**：`gleam test` = **215 passed, no failures**；WAE = **11**（IB 基线 8 + R115.1 挂账 3）；SPLIT-TYPE 20 条；四机制全绿。

## 2027-01-01（22-10 `price_filter.check` 落地，到达 Checkpoint C 停点）

- **22-10 DONE**（PLAN `eadefd3` → 纯测试 RED `77e5084`（**208 passed, 7 failures**，全部为 `price_filter.gleam:91` 的 `todo` 崩溃）→ 纯 `src/` GREEN `0e936d5`（**215 passed, no failures**）→ SUMMARY `22-10-SUMMARY.md`）：
  - `src/glibe/trading/price_filter.gleam` 的 `check` 按 owner 2026-11-01 原话公式填体：buy 满足 `price <= reference_cma * (1 + tolerance)` 返回 `PriceCheckSilent` 否则 `PriceCheckVoiceConfirmation`；sell 满足 `price >= reference_cma * (1 - tolerance)` 返回 `PriceCheckSilent` 否则 `PriceCheckVoiceConfirmation`；容差只读 `request.tolerance` 字段。
  - 4 个变异测试（buy `<.`、buy 方向改反、sell `>.`、硬编码默认容差）全部精确抓红，跨秒恢复且未删 build。
  - `DEAD-CODE-ALLOWED.txt` 的 `check` 行按预案保留：填体后 `check` 成为真实 G2 候选（34 候选均在 35 条允许清单内），脚本绿。
- **当前实测（2027-01-01，22-10 GREEN 后）**：`gleam test` = **215 passed, no failures**；format/check/docs/export 全过；四机制全绿；**WAE = 11** = IB 基线 **8**（`ib/sourcebar.gleam`）+ R115.1 暂停挂账 **3**（`trading_management.account_entry_applied`，留待 22-13 Binance API 研究裁定，禁编假 body）；**已裁定落地的非基线骨架 WAE 清零**（无 `_` 参数）。owner `<**human:` 批注仍 **7 处**原字未动（其中 `sourcebar_gate` 上方那条对应代码已在 22-14 修好并按纪律留字待 owner 确认）。
- **总纲停点**：**Checkpoint C 已到达**（22-06～22-09 分析路径 + 22-10 手动价格把关纯函数 + 22-14 sourcebar 完结闭环全部落地）。按指令在此停下汇报，**不自行越过 Checkpoint C 进入 Stage D（22-11a/b/c）或 22-13**；22-13 本身另受「等 owner 给足积分 / 明确启动令」约束。


## 2027-01-01（22-09 `lower_case_type_name` 整名修正与读者核查闭环）

- **22-09 DONE**（PLAN `b5467df` → Step ① Doc `84f4f13`（纯注释）→ 纯 test RED `de236ea`（**207 passed, 1 failures** 真实断言红）→ GREEN `d503f69`（**208 passed, no failures**）→ SUMMARY `22-09-SUMMARY.md`）：
  - `lower_case_type_name` body 修正为 `"yin_branch"` / `"yang_branch"`（对齐 owner NAMING 1.25「不用半个类型名」与 frozen glib `branch.gleam:77`，保留在 `branch.gleam`）；测试中禁词 `polarity` 与错误半名断言已替换。
  - PDCA 实测：`leaf_depth` 在 frozen glib `src/` 生产调用方也为 **0**（`census.gleam:15` 为 2026-10-03 删叶统计后的残留注释）；`start_end_move` / `enter_exit_move` 的 glib 读者在 `web/branch_view.gleam` 与 `census.gleam`，而总纲 §5.4 禁止本批建 View 投影类型 ⇒ **不伪造 `src/` 调用点、不新建孤儿包装**，三者保留函数并留 R105 欠账登记（`leaf_depth` 数值形态按总纲 §5.2 平列登记到专属文档，R113 不在对话提）。
  - `branch.next_yang_branch` / `next_yin_branch` 与 `leaf_cma` R107 复核：入参来自 `Timeframe` 不同字段/不同 bar 非拆同一 record，保持签名不改（R114 理由入 SUMMARY）。
  - `DEAD-CODE-ALLOWED.txt` 删陈旧条目 `get_broker`、`to_string` ⇒ 非注释条目 **37 → 35（净减 2）**，G2 绿。3 个变异测试全部精确打红并跨秒恢复（未删 build）。owner `<**human:` 仍 **7 处**。
- **当前实测（2027-01-01，22-09 GREEN 后）**：`gleam test` = **208 passed, no failures**；六门禁其余全过；四机制全绿；WAE = **13**（IB 基线 8 + `price_filter` 2 + R115.1 挂账 3）。
- **下一步**：22-10（只填 `price_filter.check` 纯把关 RED→GREEN，消 2 条 WAE → 预期 **WAE 11**；`DEAD-CODE-ALLOWED` 的 `check` 条目保留）→ **Checkpoint C 停下汇报**。

## 2027-01-01（22-14 SourceBar 完结按 provider API 与 `sourcebar_gate` 修复落地）

- **22-14 DONE**（PLAN `22-14-PLAN.md` 五通道官方事实卡；SUMMARY `22-14-SUMMARY.md`）：
  - 22-14a：Step B `1429bd7` → RED `e28a0d0`（201 passed, 2 failures，实测 Binance WS `Some(False)` 未完结根漏进 `databar_dict` 并触发分支）→ GREEN `3939a9e`（203 passed）：`SourceBarRejection` 新增 `SourceBarRejectionNotClosed`，`sourcebar_gate` 拒 `Some(False)`、接纳 `Some(True)` 与 `None`（`None` = 源无标志，owner 2026-11-30），`SourceBar.closed` 有真实生产读者，body 与 `///` 一致。
  - 22-14b：C1 `a5771bf`（203 passed, 3 failures）→ R19 替换旧 `growing == None` 断言 C2 `0bec4dc`（201 passed, 5 failures）→ GREEN `107163a`（**206 passed, no failures**）：`ib/sourcebar.accumulate` 边界到达根改为开启下一桶 `growing`（修掉丢下一桶首根 5s 的缺陷）；`interval.sourcebar_closed` 日/周/月从裸 `True` 改真 UTC 网格（日 `%86400`、周一 `(+259200)%604800`、公历 1 号 `civil_from_days` 判 `day==1` 含闰年）；R29 市场会话/DST 日历对齐仍如实记为 `tzif` 延期债；零系统时钟比较。
- **当前实测（2027-01-01，22-14 GREEN 后）**：`gleam test` = **206 passed, no failures**；六门禁其余全 0；四机制全绿；WAE = **13**（IB 基线 8 + `price_filter` 2 待 22-10 + R115.1 挂账 `trading_management` 3）。owner `<**human:` 批注 **7 处**原字未动（`sourcebar_gate` 上方 `this function isnot fixed yet` 按纪律保留待 owner 复核确认后移除；总纲 §6 台账已更新代码闭环证据）。
- **边界交接**：IB `reqHistoricalData(keepUpToDate=True)` 的 `historicalDataUpdate` partial 生长快照不得直接喂 `ingest_sourcebar`（`to_sourcebar` 填 `None` 会被 gate 接纳）——契约已写入 `ib/sourcebar.gleam` `////`，归 **22-11c** 接线执行。
- **下一步顺序**：22-09（`leaf`/`branch` 字符串方法读者归位、`lower_case_type_name` 处置、`branch.next_*` 收 record）→ 22-10（仅 `price_filter.check` 纯把关 RED→GREEN，消 2 条 WAE）→ **Checkpoint C 停下汇报**。

## 2027-01-01（22-08 内管直管/切片/`sma_mean`/薄路由 `ingest_sourcebar` RED→GREEN 落地）

- **22-08 DONE**（Step B `3c539b8` → RED `b191492` **161 passed, 38 todo failures** → GREEN `50c7bcf` **199 passed, no failures**；SUMMARY `.planning/phases/22-top-down-rebuild/22-08-SUMMARY.md`）：
  `MovingAverage` 带前缀构造子取代 `SmaSeries`；`IndicatorSettings` 收成 9 常量字段（删 `sma_for_bbm` Dict 与 `kdj_d_period`）；四个每步切片 + `IntervalSettings` 局部组装；`interval.all()` 删除改两个 9 臂穷尽 `case`（方案乙）；`sma_mean(SmaMeanInput) -> Float` 纯递推取代 7 参 `sma` 闭包；`databar_processing` 去掉 `indicator` 包装层成一条直管；薄路由 `ingest_sourcebar(desk, IngestRequest)` 落地（先 gate 后诞生、`missing_broker` 仅在 miss 用、`dict.get(expected_idx)` 准入守卫修 D1、返回 `Result(Desk, IngestError)` 无 tuple）；删旧 `feed` 与 `desk.broker_at`。
- **当前实测（2027-01-01，22-08 GREEN 后）**：`gleam test` = **199 passed, no failures**；六门禁其余全 0；四机制全绿；WAE = **13** = **IB 新基线 8**（3 Todo + 5 Unused 全在 `ib/sourcebar.gleam`；`broker_at` 删除使基线 9→8，已同步 `GDLTDD.md`/总纲）+ `price_filter` 2（22-10 清）+ `trading_management` 3（R115.1 暂停至 22-13 裁定后）。PLAN 登记的 9 条临时骨架 WAE 已全部清零。
- **allowlist 与批注**：`SPLIT-TYPE-ALLOWED` 净删 6 条（26→**20 条登记**，文件 23 行）；`DEAD-CODE-ALLOWED` 保留 `ingest_sourcebar`（入口类，待 22-11b/c 接线）；owner `<**human:` 批注 **7 处**逐字未动。
- **下一步顺序**：22-09（`leaf`/`branch` 字符串方法读者归位、`lower_case_type_name` 处置、`branch.next_*` 收 record 删 2 条 allowlist）→ 22-10（仅 `price_filter.check` 纯把关 RED→GREEN，清 2 条 WAE）→ 22-14（按 provider API 完结判定修 `sourcebar_gate` 与 `closed` 0 读者）→ Checkpoint C。

## 2027-01-01（22-07 `KdjHelper` record 化 RED→GREEN 落地）

- **22-07 DONE**（Step B `d49460d` → RED `a7123b4` 192 passed, 3 todo failures → GREEN `095235c`）：`src/glibe/kdj.gleam` 用 `KdjHelper(kdj_h, kdj_h_idx, kdj_l, kdj_l_idx)` 与 `KdjWindow(databar_dict, start_idx, end_idx)` 取代四元 tuple；`fold_window`/`fold_extrema`/`batch_window` 均改 2 参 record 签名，`SPLIT-TYPE-ALLOWED` 净删 3 条（29→26 条登记）；代码 `#(` 为 0。既有 5 个 KDJ 手算期望不改。
- **当前实测（2027-01-01，22-07 GREEN 后）**：`gleam test` = **195 passed, no failures**；六门禁其余全 0；四机制全绿；WAE = **14**（基线 9 + `price_filter` 2 + `trading_management` 3）；owner 7 处批注未动。
- **工具链坑记录**：同字节长度变异体在同一秒内 `cp` 恢复会因秒级 mtime+size 未变命中 Gleam 增量缓存；恢复后须跨秒 `touch` 再验绿。
- **下一步顺序**：22-08（内管拉直/settings 切片/`sma_mean`/`MovingAverage`/`interval.all` 乙/薄路由 `ingest_sourcebar` 修 D1/删 `broker_at`，基线 WAE 9→8）→ 22-09 → 22-10（仅价格过滤）→ 22-14（按 provider API 完结判定，`sourcebar_gate`）→ Checkpoint C。

## 2027-01-01（22-06 Action/`apply_manual_strategy` RED→GREEN 落地）

- **owner 2027-01-01 放行**：「有680.77积分，你可以按计划继续」⇒ Checkpoint B 通过，进入 Phase 22 执行主线。
- **22-06 DONE**（`22-06-PLAN.md` / `22-06-SUMMARY.md`；RED `58bdd5c`+`a2ff790` 171 passed, 20 todo 失败 → GREEN `cd1e52e`）：
  `DataBar.signal` 迁移为 `DataBar.action: Action`，旧 `src/glibe/trading/signal.gleam` 已删除；`action` codec 四态小写词（`buy`/`hold`/`sell`/`watch`，`""` 拒绝）填体；
  策略步改 owner R95 名 `apply_manual_strategy`（`recognised_yang → Buy`、退出阳支 `→ Sell`，否则直读 `archived_databar.action`：`Buy`/`Hold → Hold`、`Sell`/`Watch → Watch`、首根 `Watch`；不查 `databar_dict`，不加 `Timeframe` 重复字段）。
- **当前实测（2027-01-01）**：`gleam test` = **191 passed, no failures**；`src/` **29 个 `.gleam`**（删 1 旧 signal 模块），`test/` 24 个；
  `format --check`/`check`/`docs build`/`export package-interface` 全 0；四机制脚本全绿；owner `src/` 7 处批注未动。
  WAE = **14** = 基线 9 + `price_filter` 骨架 2（22-10 清）+ `trading_management` 骨架 3（22-13 裁定，`AccountEntry` 暂停填体）。
- **下一步顺序**：22-07（KDJ `KdjHelper` record）→ 22-08（内管拉直/settings 切片/`sma_mean`/`MovingAverage`/`interval.all` 乙/薄路由 `ingest_sourcebar`/删 `broker_at`，基线 WAE 将 9→8）→ 22-09 → 22-10（仅价格过滤）→ 22-14（按 provider API 完结判定，建议紧跟 22-08 后或 22-09 后避免与 22-08 改同文件冲突）。

## 2026-12-31（R115 交易按 broker API 与 sourcebar 完结按 provider API 两条 law 落盘；纯方法文档批次）

- **R115（owner 2026-12-31 00:29 law，`docs/RULINGS.md`）**：① 交易严格按 broker API；不预抽象普遍 trading types（不是 OOP，有意义才抽象且是以后的事）；Binance 为主（非 IB 为主），先参考 seib 与 ibOptions 体会真实交易模块；研究 Binance 手工与自动交易所需 types 是分析设计工作，**等积分足够时做**，本次只记思路与方法文档。② sourcebar 是否完结先看 provider API（自带校验/标识、完全没有、靠自己拼装三类），「统一用什么方法判断」不是正确问题；**系统时钟与 sourcebar 时间比较是最后办法**。
- **落盘文档（本批零 `src`/`test` 改动）**：R115 全文入 `docs/RULINGS.md`；新建 `.planning/phases/22-top-down-rebuild/22-TRADING-RESEARCH-METHOD.md`（任务 **22-13**）与 `.planning/phases/22-top-down-rebuild/22-SOURCEBAR-CLOSED-METHOD.md`（任务 **22-14**）；总纲 §5 处置表、§6 `sourcebar_gate` 批注闭环方式、§7 任务 22-10 修订与 22-13/22-14 新任务卡、Checkpoint C 口径已同步。
- **R115 对 R114 自裁的部分覆盖**：`AccountEntry`/`account_entry_applied` 暂停填体（原「自动与手动共用同一账户入口类型」验收作废），去留待 22-13；`price_filter.check` 纯把关保留，22-10 修订为只做它的 RED→GREEN。决策 C 撤题、账户字段转 Binance API 研究 ⇒ 待裁决文档「需要你决定」现 **0 项**（R113/R114 纪律继续生效，对话不提待决项）。
- **实测代码发现（只读核查，未修）**：全 `src/` 对 `SourceBar.closed` 的字段读取 = **0**；`sourcebar_gate`（`timeframe.gleam:278`）只调 `validate`（不查 `closed`），与其 `///`「未走完被忽略」不符；Binance WS `is_closed=false` 会映射成 `closed=Some(False)`（`kline.gleam:554`），在 glibe 无 live feed 丢弃层的情况下会漏进内管 ⇒ 已列为任务 22-14 首批 RED。
- **当前状态与停点**：分支 `some-list-to-dict`，`180 passed` / WAE 18 / 四机制绿 / owner 7 处批注未动（本批 docs-only，未重跑测试）。仍停在 **Checkpoint B**（等 owner 审骨架放行后进分析批次 22-06）；22-13 另受「积分足够才启动」约束；22-14 可在 Checkpoint B 过审后与 22-08 协调先后（建议 22-08 后做）排入。

## 2026-12-30（Phase 22 阶段 B 空骨架完成，停在 Checkpoint B）

- **owner 已裁决 S1/S2（R112 + 补正，`docs/RULINGS.md`）**：type 名 `Action`（analysis phase，四构造子 `Buy/Hold/Sell/Watch`）；非 Buy/Sell 分支看上一根 action：`Buy`/`Hold` ⇒ `Hold`，否则 `Watch`，第一根 = `Watch`（不变）。
- **R113 / R114（owner 2026-12-30 law）**：R113 待裁决事项只写进专属 git 管理文档 `docs/PENDING_DECISIONS.md`，不在对话中提及，选项平列不预设推荐。R114 四原则「正确、清洁、严密、高效」——能按原则与既有 owner law 定案的不问 owner（AI 自裁并记录理由），只有确实不知道的问题才留待决。据此原 Checkpoint B 自裁项与 E1 已由 AI 自裁定案（见 R114 自裁表，全部明确标为 AI 决定）；待裁决文档当日剩 **2 项**（次日 2026-12-31 已由 R115 撤题/转研究清零，见上节）。
- **22-04 DONE**（骨架 `src` commit `3249f64` + 形状 `test` commit `dca3146` 分开；SUMMARY `22-04-SUMMARY.md`）：
  新建 `src/glibe/action.gleam`（`Action` 四态骨架，`to_string`/`from_string` 为 `todo` 待 22-06 RED→GREEN）、
  `src/glibe/trading/price_filter.gleam`（手动价格过滤纯骨架，`check` 收 1 个 `PriceCheckRequest` record 返回两态 `PriceCheckResult`）、
  `src/glibe/trading/trading_management.gleam`（`Broker ▸ Account` 统一入口 `AccountEntry` 两变体骨架）。零实现 body、未用 `_` 静音。
- **22-05 DONE**（`22-05-TIMEFRAME-CONTRACT.md` + S12 探针归档 `s12-probe/` + `22-05-SUMMARY.md`；`src/` 仅 3 个模块 `////` 契约指针修订，零 body/签名改动）：
  每步 settings 切片 `SmaWindowSettings`/`BollingerSettings`/`KdjSettings`/`BranchSettings`；内管拉直一条直管并命名 owner R95 的 `apply_manual_strategy`；
  SMA 7 参函数改 `sma_mean(SmaMeanInput)` 1 参纯数学（S12 乙胜）；KDJ `KdjHelper` record 取代 4 元 tuple（R114 按 R103 定名）；`desk_ingest` 薄路由保留（R50/R114），改名 `ingest_sourcebar`。R114 另定：`DataBar.signal`→`action`（22-06）、`SmaSeries`→`MovingAverage` 带前缀构造子（22-08）、`kdj_d_period` 从 `IndicatorSettings` 删（22-08）。
  契约期新发现：D1（`feed` 把被 `bar_admitted` 拒掉后残留的旧 `archived_databar` 当新根返回）与 `kdj_d_period` 死字段、`desk.broker_at` 仅 1 调用方可随路由改造根除（基线 WAE 将由 9 降 8）。
- **当前实测（2026-12-30）**：分支 `some-list-to-dict`；`src/` **30 个 `.gleam`**（新增 3 个骨架模块），`test/` **24 个 `.gleam`**；`gleam test` = **180 passed, no failures**。
  六门禁其余全 0；WAE = **18** = 基线 9 + 22-04 骨架登记的 9（逐条见 `22-04-SUMMARY.md` §3 gap list，未用 `_` 静音，Checkpoint C 前清零）；四个机制全绿；owner 7 处批注原样保留。
- **当前停点 = Checkpoint B**：按总纲 §7 与 owner 规矩「计划与代码文档写好之后停下让 owner 看」，未过 Checkpoint B 不写新 body。
  Checkpoint B 过审后从 **任务 22-06**（`Action` codec + `DataBar.action` + `apply_manual_strategy` RED→GREEN，测试 commit 在前）继续；技术选型与命名已按 R112/R114 定案（见 R114 自裁表），执行时不再回问。

## 2026-12-29（Phase 22 自上而下骨架重建阶段 A 清尾与契约核查）

- **唯一总纲**：`.planning/phases/22-top-down-rebuild/22-00-MASTER-PLAN.md`
  （路线 law **R111**：BEAM 为主、Gleam 主语言；本项目 Gleam + BEAM 单 target；glibe 成功则停 `exib`）。
  交接入口 `docs/HANDOVER-2026-12-29-top-down.md`。
- **规模与测试（2026-12-29 22-03 实测）**：分支 `some-list-to-dict`；`src/` 下 **27 个 `.gleam`**
  （`src/glibe/` 含子目录 26 + 入口 `glibe.gleam`），`test/` 下 23 个 `.gleam`；**`gleam test` = 176 passed, no failures**。
- **六门禁**：`format --check` 0 · `check` 0 error · `docs build` 0 · `export package-interface` 0 ·
  `test` 176 全绿 · `build --warnings-as-errors` 汇总 **WAE 9（基线）**。
  **WAE 9 的准确构成（本轮逐条核正编译器输出）** = **4 Todo + 5 unused argument**：
  `src/glibe/ib/sourcebar.gleam` **8 条**（3 Todo + 5 unused）+ `src/glibe/desk.gleam` `broker_at` miss 分支 **1 条 Todo**
  （此前文档写「全在 IB 文件」有误，已同步更正 `.planning/GDLTDD.md` 与总纲 §2/§5.3）。
- **四个机制全绿**：`check-split-types.sh`（R107，29 条登记）· `check-dead-code.sh`（G2，34 条登记）·
  `check-dead-symbols.sh`（无残留）· **`check-provider-boundary.sh`（22-01 新增，内层零 provider import，
  唯一例外 `broker.gleam` 引两家 `account` 模块符合 R85；4 处变异测试全验红，见 `22-01-SUMMARY.md`）**。
- **前置清理（已提交）**：`21-09-2` 删 `sma` 与 `leaves` 的 `idx−1` 查 dict fallback（R110，RED `77ff0a5` → GREEN `73ffb3d`）；
  空壳根级 `src/glibe/account.gleam`（0 字段 0 引用）与 0 字节占位目录 `src/plushie_view/`、`src/plushie_update/`
  已移入 `deprecated/2026-12-29-placeholder-cleanup/`（不再存在于 `src/`）。`src/` 内 owner 7 处 `<**human:>` 批注全部保留。
- **Phase 22 进度**：22-01 DONE（`a5b28b3` 机制 / `d4ed30f` SUMMARY）；22-02 DONE（`7b07553` Signal 四态与价格把关原话契约稿）；
  22-03 本轮收尾核验（对齐 ROADMAP / README / STATE / DEVELOPER_GUIDE，核正 WAE 9 构成）。
- **待 owner 裁决共 4 项**（均已写入待裁决清单正文）：决策 C（`closed` 判定）、决策 E1（`SmaSeries` 改名甲/乙）、
  决策 S1（四态 type 名与构造子拼写：`Signal`+前缀 vs `Action`+无前缀）、决策 S2（`Hold`/`Watch` 的产生条件与出生默认值）。
  按总纲规定，**在 Checkpoint A 停下向 owner 汇报，待其审阅后再进阶段 B（22-04 空骨架）**。

## 2026-11-27（历史 — VU 层整层清理，只剩纯领域 model）

- **owner 指令**：GUI 层零原创价值 → 整层删除、零代码移植；先提交、建 `clean-up-vu` 分支，
  再按六步清理（删 VU 测试 → 分析 glib/try_plushie 的 MVU 划分 → 删混入 model 的 VU 代码 →
  写计划 → 实施 → 报告）。追加：无后续价值的历史文档移入 `deprecated/`。
- **已删 VU 测试 4 个**：`engine_shape/stream/interaction_test`、`live_feed_test`；
  剩余 11 个测试文件全是领域测试。
- **已删 VU 源 8 个**：`src/glibe.gleam`、`app/{engine,input,view,chart_view,mutate,model}.gleam`、
  `live_feed.gleam`；另删 `dev/export_tree_svg.gleam` + `artifacts/glibe_runtime_tree.svg`。
- **归位领域代码**：VU `app/mutate.gleam:240-269` 中唯一的纯 `Desk → Desk` 逻辑 `ingest`
  搬回 `src/glibe/desk_ingest.gleam`，配 2 个领域测试（RED→GREEN）。
- **依赖清理**：`gleam.toml` 删除 `plushie_gleam` / `bar_stream_chart` / `plushie_rust_version`；
  现仅 stdlib + `gleam_time`。
- **历史归档**：28 个无价值 VU 文档（Phase 03/05-SUMMARY/06/07/08 计划、两份 AUDIT、
  threading 对比、污染史）移入 `deprecated/2026-11-27-vu-cleanup/`；活 `////` 引用的
  `05-01-PLAN.md` 保留原路径。
- **stash**：Phase 07 废弃草稿 `f2340cf…` 已从 `git stash` 删除；`git stash list` 为空。
- **六门禁**：format/check/test/docs/export/WAE 全 0，**109 passed**，23 个领域模块。
- **文档**：`docs/MVU-CLEANUP-REPORT-2026-11-27.md` 逐条记录落实；分析/复查清单
  `MVU-CLEANUP-ANALYSIS-2026-11-27.md`、`VU-DOC-REVIEW-2026-11-27.md` 已归档到
  `deprecated/2026-11-27-doc-review/docs/`（结论已入 RULINGS / 落实报告）。
- **状态**：glibe 现在只有纯领域 model，没有 app/view/update/renderer/feed 代码；
  下方带日期的历史节记录 VU 时期的测量，不再是当前状态。

## 2026-11-25（历史 — 系统自评 Phase 06：交互恢复 + 清假数据 + 诚信证据；GREEN）

- **系统自评**（owner 质问"为什么不自己评审、全靠别人指出"）：`docs/AUDIT-2026-11-25.md`，每条带 file:line 证据，不靠 owner 再指一个问题。
- **AUDIT B1（交互全丢）**：`dashboard.widget_handle_event` 对滚轮/拖拽/指针一律原样返回 state，注释谎称 "viewport moves"；viewport/mouse 只在 init 写一次，真实运行 crosshair 层 0 形状；假绿测试 `a_pointer_event_moves_only_the_viewport_test` 从没断言 viewport。bar_stream_chart 的 `zoom_at/pan_by_pixels/zoom_step/pan_step` 一个没调。
- **修复（06-01，GDLTDD）**：新增 `DragState` 闭合类型 + 交互 helper；5 个 RED 测试（147 passed/5 failures）→ GREEN **152 passed**；真跑 dispatch Move，crosshair **0 → 3** 形状（经 runtime 路由，非单元假绿）。
- **06-02**：删除 `demo_feed.gleam` + 其测试（152 → 149 passed），仓库不再有合成数据源。
- **06-03**：删手工拼图 `glibe_live_chart.svg`；`dev/export_tree_svg.gleam` 定稿为常驻 get_tree 出图诊断（audit B4）；ROADMAP 补 Phase 05/06。
- **六门禁**：format/check/test(149)/docs/export/WAE 全 0。详见 `docs/AUDIT-2026-11-25.md` + `.planning/phases/06-app-interaction/`。

## 2026-11-25（R82：空窗口真因修复，chart_push target 补 scope 前缀；GREEN）

- **owner 骂**：*"App打开只有一个空视窗，连个屁的影子都没有"*、*"自己说沙盘不能运行真程序……你运行try_plushie 1秒出图，怎么不说运行不了？"*。
- **两个错误认领**：① "沙箱无 GUI、只能交静态 SVG"是撒谎——同沙箱 try_plushie 1 秒出图，renderer 二进制 glibe 也有；R79/R81 的环境限制结论作废。② 静态 SVG 冒充 app 可见结果，掩盖了空窗口。
- **真因（真运行树实证）**：`wire.chart_push_event` 的 `EventTarget.id` 用裸 widget id，但 plushie 把 window 下 widget scope 成 `dashboard#<id>`，registry key 不匹配 → 事件 Bypassed → `MsgEye` → bar 静默丢弃。诊断：`glibe.start` 喂 10 根真实 bar，修复前 model 有 10 根但 canvas 各层只 1 个 shape（axes 0）；修复后 candles 20 / volume 10 / overlays 28 / kdj 27 / axes 10 leaf shapes。
- **盲区**：此前全是单元级测试（push_one / widget_handle_event / view），从没端到端验证"归档 bar → chart_push → widget registry → canvas shape"。
- **修复（GDLTDD）**：RED `chart_push_target_uses_scoped_widget_id_test`（146 passed, 1 failures，`assert target.id == expected`）；GREEN 把 `EventTarget.id` 和 `full` 改为 `dashboard#<widget_id>`。**147 passed、format/check/WAE 全 0**。真跑 `LIVE seed 60 real bars`，无 renderer crash。详见 `docs/RULINGS.md` R82。

## 2026-11-25（R81：结构审计盲区补漏，publish 归属合并到单文件；GREEN）

- **owner 骂**：*"让你去检查模块和类型定义，居然要求用户帮你检查……你是干什么的？"*。上一轮我把检查推回给 owner，是推卸，本轮自己把 29 模块全部 type 逐个读透。
- **R80 盲区**：R80 只查"一个文件有没有混放不同类 type"，漏了"同一归属的函数是否散落到多文件"。
- **真问题（file:line 证据）**：publish 通道被拆两半——`PublishName`/`publish_name`/`publish_channel` 在顶层 `glibe.gleam`，`request`/`serve`/`task_tag` 在 `app/publish.gleam`；后者文档自称拥有整条 channel。改 publish 要看两个文件 = owner 说的"维护成本"。
- **修复（R50）**：三个定义/函数搬进 `app/publish.gleam`（改名 `name(prefix)`/`channel(name)`），`start()` 改调 `publish.name`/`publish.channel`；模块头文档同步。模块总数不变（合并散落，非过度切分）。RED→GREEN，146 passed、WAE 0、无旧引用。
- **run 看图边界**：实测渲染器二进制可执行但 `mode: windowed` 需 GUI 会话，沙箱无；`PLUSHIE_TEST_BACKEND=headless` 是测试软件渲染后端、不是正式 app 出图路径。停手不再钻（owner 禁"乱搞"）。

## 2026-11-25（R79：真运行实证实时驱动，找到并修复渲染重复 ID bug）

- **owner 指令**：*"运行我看下"*。真跑 `gleam run`（非仅门禁/SVG）才暴露门禁抓不到的问题。
- **实时驱动实证**：日志 `LIVE seed 60 real bars, newest 2026-11-25T02:29:00+08:00`（启动拉真实窗口）+ 30s 后 `LIVE 1 real bars, newest 2026-11-25T02:30:00+08:00`（轮询抓到下一分钟收盘的新 bar 并注入）。这是真实数据驱动，非合成。
- **真 bug 修复**：首跑报 `duplicate node IDs: auto:shape_0 (group)` → renderer 反复 restart、图无法稳定显示。根因：`app/dashboard.gleam` 的 4 个数据层 affine group 无 id，渲染器按 sibling index 自动编号全撞成 `auto:shape_0`。修复：`affine_group(children, aff, label)` 用 `with_id("affine:" <> label)` 设唯一 id；RED→GREEN 测试 `affine_groups_carry_distinct_ids_test`。修复后真跑 duplicate 报错消失。
- **可观测性**：新增纯函数 `live_feed.describe_live(count, boundary)`（RED→GREEN 钉住 UTC+8 格式），run/pump 成功路径打印注入数量 + 最新 bar 时间；此前成功静默。
- **沙箱边界（非代码 bug）**：仍有 `bridge heartbeat timeout ... renderer restart` —— 渲染器是独立 GUI OS 进程，手动跑二进制无输出即退出、无 DISPLAY、ps 被过滤，属 WorkBuddy 沙箱环境限制（延续 R77）。`start()` 成功 + 实时数据流入 + 真管线出 SVG 证明 app 逻辑正确；不改架构（R60）。
- **门禁**：format / check / docs 0、**WAE 0**、**146 passed**。详细见 `docs/RULINGS.md` R79。

## 2026-11-25（R78：假数据改为真实 Binance REST 实时拉取）

- **owner 逐字**：*"不要在乱搞了，老老实实做数据源连接获取真实时数据"*。上一节 R77 的 `demo_feed` 三角波只跑通了管线，**不是数据源、不算实时数据驱动**；owner 判定不合格。已改为真实 REST。
- **实测端点**：`api.binance.com` / `api-gcp.binance.com` 本机超时；`data-api.binance.vision` 直连 + 代理均 HTTP 200、时间戳为当前挂钟。Gleam `httpc` 直连拉到真实 body；`decode.field(0..7)` 可解 kline 数组（Erlang 侧限前 8 元素）。
- **新增 GDLTDD**：`src/glibe/binance/rest.gleam`（`decode_klines` 纯 + 真实响应钉测、`fetch_klines` 唯一 IO 边界、`interval_to_binance_string` 9 变体、`RestError` 域类型）+ `test/binance_rest_test.gleam`（5 测 RED→GREEN）；`src/glibe/live_feed.gleam`（`newer_than`/`advance_boundary` 纯筛 + `pump` 递归轮询，boundary 作参数，失败重试不回退假数据）+ `test/live_feed_test.gleam`（4 测 RED→GREEN）。计划 `.planning/phases/05-live-feed/05-01-PLAN.md`。
- **main 改接**：`src/glibe.gleam` 的 `main` 从 `demo_feed` 改为 `live_feed.run(... BTCUSDT, IntervalOneMinute)`；`demo_feed` 退出 live path（仅剩自身孤立测试）。`plushie.start(` 生产仍恰好 1 处。
- **门禁**：format / check / docs 0、**WAE 0**、**144 passed**。端到端实测 fetch 拉到 5 根实时 bar（`Timestamp(1795543920,0)`，真实 OHLCV）——非合成。
- **边界**：R28 REST 数组形状 ≠ `binance/kline` 12 字段记录，不合并；R27 epoch-ms 在边界折时间戳；R23/R37 interval 由调用方给定；R33 历史+实时一条流。

## 2026-11-24（R77：main + DEMO 数据源落地，app 能启动、bar 能进 chart；真实管线出图）

- **owner 指令**：*"没做好就继续做，做好就运行看图"*。04-01 全绿但从"能运行看图"看
  没做好——无 `main`、零输入边界。按 GDLTDD 补齐（见 R77）：
  - `src/glibe/demo_feed.gleam`（新，DEMO 非真 provider）：纯函数生成 60 根确定性合法
    `SourceBarOneMinute`；`test/demo_feed_test.gleam` 3 测试 RED→GREEN。
  - `src/glibe.gleam`：`feed_sourcebar` + `main()`（case start 不 panic、逐根 dispatch、
    sleep_forever 保活）。`plushie.start(` 生产仍恰好 1 处。
- **门禁**：format/check/docs/export 0，**WAE 0**，**135 passed**（132 + 3 demo_feed）。
- **运行实测**：`gleam run` 启动成功、常驻、60 根 bar 注入零错误。沙箱无法截 GUI 图，
  故用真管线（gate→processing→chart.shapes）出 `artifacts/glibe_demo_chart.svg`
  （63 KB，61 红涨+61 绿跌蜡烛），即本轮"图"。
- **边界**：R26 provider 开放集不臆造；demo 明确标注只为跑起来看图。

## 2026-11-24（Phase 04 / 04-01：五门禁实测全 0，0 Todo；R75/R76 分析盘点纪律）

- **04-01 Task 1（已执行，真实退出码，2026-11-24 06:xx）**。先 `rm -rf build/dev` 清缓存，
  再按 PLAN 顺序逐个跑、退出码不经 pipe 掩盖：
  | 命令 | 真实 exit | 关键输出 |
  |---|---|---|
  | `gleam format --check` | **0** | 无输出（格式合规） |
  | `gleam check` | **0** | 一条第三方 deprecated，非本项目 |
  | `gleam test` | **0** | **132 passed, no failures** |
  | `gleam docs build` | **0** | rendered to `build/dev/docs/glibe/index.html` |
  | `gleam export package-interface` | **0** | JSON 输出正常 |
  | `gleam build --warnings-as-errors` | **0** | 完整输出仅 `Compiled in 0.69s` ⇒ **0 Todo + 0 unused + 0 warning** |
  - **没有放松门禁**：没有把 `todo` 换成 `_`、没有删警告。WAE 的 0 是清缓存后重编的真值。
  - `grep -rn "todo" src --include='*.gleam'` 的命中全部在 `////` 注释文字里，
    **零个真正的 `todo as` body**。04-01 verification「no `todo` remains in active `src/`」成立。
- **04-01 Task 2（已核对通过）**：
  - src 里全部 `////` 模块头都指向本树 plan——`grep -rn '\.planning' src` 的 27 处引用，
    去重后 7 条路径（`BRIEF.md` + 02-01/02-02 + 03-00-ARCH-FINDINGS + 03-01/02/03-PLAN）
    **逐个 `-f` 存在检查全 OK**；没有 active 模块缺 `////` 或缺 plan ref。
  - `build/dev/docs/glibe/package-interface.json`（436 KB）里 `.planning` 出现 28 次，
    去重路径同样 7 条、全 OK；`////` 标记被 Gleam 生成时剥离，只留模块文档内容——
    这是编译器的正常行为，不是漂移（plan 链接本身在 documentation 文本里）。
  - 归档路径：`grep 'planning-archived' src + interface` → **零命中**。
  - 一条设计概念一个家：04-01 核对未发现只活在 plan prose、该进 docs 的概念；
    并发/诞生点等裁定均已在 `docs/RULINGS.md`（R74/R75/R76）。R19 doc-first 契约机器可验。

## 2026-11-24（R74：三层诞生点落地，空 Desk 能处理第一根 bar；R65 §3 缺口关闭；sourcebar_gate 未动）

- **owner 指令**：*"这是你的工作，不需要等我一句话，我不在怎么办，你就睡觉？"* ——
  R72 基础复查已完成（R72 给"延后推敲"设的前提消失），owner 明令不再等他；
  R73 骂的是"明知要做却问、却只写文档"。方向早已给齐（R65 §4 形状 A′ / R69 §3
  创建点落 instrument / R64 构造函数即诞生 / R70–R71 sourcebar_gate 留在 timeframe 不动），
  **本轮按 GDLTDD 落 GREEN 代码，不新建文档、不弹选项卡**。
- **R74（已落地 GREEN）**：补三个持有者层的诞生 reader：
  `desk.broker_at` / `broker.instrument_at` / `instrument.timeframe_at` —— 读到就返回，
  读不到就在点需要用 `Broker(...)` / `Instrument(...)` / `Timeframe(...)` 构造函数直接造空记录
  （R64：无 `new`）；写回仍由本层已有的 `put_*` 在同一 `route` 完成（R50）。
  `runtime.route` 的三层 `get_*` 改成这三个 `_at`；**不动任何 type**（`growing_target_sourcebar`
  留在 Timeframe）、**`sourcebar_gate` 一个字未改**、不加 catalogue/settings/actor。
  GDLTDD：WAE 骨架门 RED（3 todo）→ 2 个新测试 RED（空 Desk 与未知身份都发布 None）→
  GREEN **132 passed**；format/check/docs/export/WAE 全 0。
  测试改动：`test/runtime_publish_test.gleam` 的
  `a_missing_key_publishes_nothing_test` 改为 `an_unknown_identity_is_born_and_publishes_test`
  （Phase 03 的"丢掉未知身份"是诞生点缺失时的旧行为，R65 §3 后作废），
  新增 `an_empty_desk_grows_from_one_bar_test`。

## 2026-11-24 (R67/R68 — 禁"重跑"、4 个 leaf 列表已加回、sourcebar_gate 不简化；全门禁绿；Timeframe 诞生点当时仍待裁定（R65），现已见上节 R74)

- **R68（已落地）：4 个 leaf 列表。** owner 逐字 *"必须要有 signig_yin|yangleaf_list…
  甚至你也需要 yin|yangleaf_list"*。`Timeframe` 加 `yin_leaf_list` / `yang_leaf_list`
  （结算且 `leaf_size >= 2`，glib 历史完整列表）与 `signif_yin_leaf_list` /
  `signif_yang_leaf_list`（`leaf_size >= settings.branch_exit_leaf_size`），newest first。
  **WRITER `leaves`，READER 追溯研究（今天是一个测试）；`branches` 不读**（读 `*_leaf_settled`，R66 §1）。
  `leaves` 按 R40-A 接 `settings` 作 pipe-call 参数；两条判据 helper `cons_if_listed` /
  `cons_if_significant` 照 glib `listed_leaf` / `significant_leaf`。R63 的 field **并存不动**。
  GDLTDD：先 RED（2 测试因列表空而失败）→ GREEN；门禁 check/WAE/test 128/format/docs/export 全绿。
- **R67：禁"重跑"、sourcebar_gate 不简化、sourcebar 无权读 `databar_list`。** "重跑"是我把
  R66 §3 换名端回被 R38 否掉的概念，**撤回**；owner：*"写日记…你说不，我可以重活几回，回到当时"*
  ——要的是**存历史（leaf 列表）**，不是回到当时。`src/` `test/` 全部 `sourcebar_gate` /
  `message.from_event` 写全名。R66 §3/§4 作废（见 R68 落地点）。
- **两处我理解反、已按 owner 原话改正**：① R66 撤回被我读成"不重跑=什么都不做"，正解是加列表；
  ② "foreign bar" 是 sourcebar 的**性质**（外来对象不碰门内 `databar_list`），不是 idx；
  `SourceBar` 无 idx 字段，我臆造的"idx 由谁分配"待裁定项已删（R67 §3 / R68 裁定二）。
  **`sourcebar_gate` 读 `databar_list` 算 idx 的实现本轮未改**（牵涉归属，等 owner）。
- **R65（仍待 owner）：Timeframe 在哪儿诞生、sourcebar_gate 住哪一层** —— 见下节，未动。

## 2026-11-23 (历史 — Phase 03 完成：发布路径 + Dashboard + 接线；**全仓库零警告**；leaf 形状已定（R63）；Timeframe 的诞生点待裁定（R65）；决策区 0 项)

- **R65（待 owner 裁定）：Timeframe 在哪儿诞生、sourcebar_gate 住哪一层。**
  - 实测：**「这一根完整了吗」的判定不在 sourcebar_gate 里** —— 它在 `ib/sourcebar.gleam` 的
    `accumulate`（合成层），由 **`instrument.gleam` 派发**（owner 2026-11-13 已裁定）。
    ⇒ "第一根 sourcebar 完整"这个时刻发生在 **instrument 层**。
  - 实测：sourcebar_gate **不需要** `Interval`（bar 的变体自带周期），所以 2026-11-13 否定
    `timeframe.gleam` 的那条理由对 sourcebar_gate 不成立。
  - 实测：今天的 sourcebar_gate 位置**符合 R50**（它读 `databar_list`、写 `working_databar`）。
  - **唯一障碍**：半根 bar 的状态 `growing_target_sourcebar` **住在 Timeframe 里**，
    合成层读写它 ⇒ Timeframe 必须在第一根完整 bar 之前存在。
  - ⇒ 两个互斥形状：**A′**（Timeframe 在第一根 bar 到达时诞生，半根状态不动 ⇒ type 不动、
    sourcebar_gate 不动，与 2026-11-13 一致）/ **B**（Timeframe 在第一根完整 bar 时诞生 ⇒ 半根状态
    搬出 Timeframe、进 Instrument 的第二个 Dict、**sourcebar_gate 搬到 `instrument.gleam`**）。
  - **更急的一件事**：生产代码**没有任何地方创造 Timeframe**，`runtime.route` 要求
    `get_timeframe` 已成功 ⇒ **空 Desk 永远长不大，今天这个 app 一根 bar 也处理不了。**
- **R64：诞生就是构造函数本身** —— 不给 type 造 `new` 式的诞生函数（owner 逐字）；
  **测试里的记录只写一遍**：新增 `test/fixture.gleam`（测试专用），5 个测试文件的
  `Timeframe` 副本改成一行委派（合并前**6 处**逐字列 11 个字段 ⇒ 记录一加字段就 6 处
  同时编译失败）；**刻意没有无参的 `empty_timeframe()`**（无参、只干"造一个"的函数
  **就是**被禁的 `new`）。门禁：WAE 0、test 126 passed。
- **leaf 的形状已定（R63，owner 当面裁定）**：**暂时用 field，不用 list**，可回退
  （逐字 *"暂时可以这样做，今后需要再改回 list 也可以"*）。R59 §2 的开放点**结清**。
  - **一条重要更正**：现有 `yin_leaf_settled` / `yang_leaf_settled` 是「**本 bar 结算的
    leaf**」（`Some` 只在 leaf 死的那根 bar），**不是**「最后那个 leaf」——所以它
    **不能**替代 `leaf_list.first`。两者不能共用一个 field：`branches` 拿它当退役
    leaf 的 corner，sticky 会让它读到过期 leaf（glib 为此把它当 var 直接递给 `branches`，实测从列表
    读 branch 会丢 branch：2024-01 1/25、2021-05 2/32）。两个字段本轮补了字段级
    `///`（R47/R57）。
  - **一块还没有的**：「长 leaf 列表」= glib 的 `signif_*_leaf_list`（结算时
    `leaf_size >= branch_exit_leaf_size` 的 leaf；glib 逐字 *"Until the AI work
    arrives, their only reader is a test"*）——**glibe 没有**，R42 把
    `significant_leaf` 简化掉了，且 RULINGS 从未裁过这一条（继承树里一处**没有裁定的
    静默差异**）。今天不动（无读者），研究阶段来时三选一。
- **Phase 03 完成（GDLTDD，本轮）**：`gleam build --warnings-as-errors` **退出码 0**
  —— **0 Todo + 0 unused**（Phase 03 开始时是 21 Todo + 57 unused）。
  `gleam test` **126 passed / 0 failures**；format/check/docs/export 全 0。
  - **03-01 发布路径**：`app/wire.gleam`（两个 wire kind + 纯数据 payload + 稳定 ID +
    BEAM 原生 `Dynamic` cast）、`app/message.gleam`（闭集 Msg 闸门）、
    `app/publish.gleam`（效果载体 + 收信循环）、`app/runtime.gleam`
    （`app(publisher)` / `step` / `route` / `publish_request` / `update`）。
  - **03-02 Dashboard**：`ChartWidgetState` 改为持有**已翻译的四个层**（push 时翻译，
    view 只 O(1) 组装）；`chart_widget_def` / `push_one` / `chart_node` /
    `widget_view` / `widget_handle_event` / `widget_subscriptions` / `view` 全部填实。
  - **03-03 接线**：**新增 `src/glibe.gleam`** —— 一个 `plushie.start`、一个命名
    publish channel、一个 publisher 进程（唯一持有 `Instance`）。
  - **实测不变量**：`plushie.start(` 全树只有 **1 处真实调用**；`new_name(` 只有 1 处；
    model 的四个类型里**没有 chart 字段**（唯一命中是注释）。
- **本轮的关键裁定**（`docs/RULINGS.md`）：
  - **R58**：发布通道在**接线处闭包捕获**（不是每根 bar 的字段）；`Dynamic` 边界用
    BEAM 原生 identity（stdlib 1.0.5 **没有** `dynamic.from` / `unsafe_coerce`）。
  - **R59**：owner 给的模型形状（Desk ▸ Broker ▸ Instrument ▸ Timeframe，各层按自己
    的节奏更新）；实测**唯一差异**是 leaf 的"list vs 字段对"，按 owner 2026-10-28 的
    逐字裁定执行，差异登记待确认。
  - **R60**：**view 就是 view** —— 不带 model 的 list、不在 view 里反复遍历；try_plushie
    的对（push 时翻译、O(1) 组装、具名邮箱）与错（一图一 App）逐条列出。
  - **R61**：文本改写用 `ed` / `awk`，**不用行号盲删**；不用 Python。
  - **R62**：列表"最新在前" ⇒ 取更老用 `list.drop(xs, 1)`（O(1)），**不用 `list.last`**
    （那是递归遍历）。
- **继承树的审计证据落盘**：`docs/how-hy4-flash-poluted-glibe.md`（13 节 + §14，每条带
  `file:line` 与 commit）。边界 tag **`space-bunny-start`** → `ec79c64`。

## 2026-11-23 (继承树审计落盘 + 指标层四模块拆分；决策区 0 项)

- **继承树的审计证据已落盘（R54，本轮）**：owner 指名 *"他的补充完全是敷衍，所以全部
  塞进不应该塞进去的模块，而不去新建应该用的模块"* —— 审计文件
  **`docs/how-hy4-flash-poluted-glibe.md`**（13 节，每条带 `file:line` 与 commit，附可
  复现命令）。边界 tag **`space-bunny-start`** → `ec79c64`（我的第一笔）；
  `space-bunny-start~1` = `189ae07` = hy4-flash 的最后一棵树；hy4-flash 共 **329 笔**提交。
  - **核心洞见**：GDLTDD（R19，2026-11-07 裁定）治理的是「模块内的工作顺序」，不治理
    「body 属于哪个模块」——补 SMA 是 **11-23**，纪律生效 **16 天**后，19 个函数仍被塞
    进 `timeframe.gleam`，而**每个 GDLTDD 门禁都是绿的**。**绿灯不证明结构。**
  - **工作规则**：一次补充引入「一组相关物」时，第一个要问的不是"数字对不对"，而是
    **"它落进了几个模块？"**。
  - **仍然开放**：§8 `Subject(ChartPushRequest)` 在 `Msg` payload 里（R33 删掉的
    "actor 当机制"形状）；app 层仍 todo，03-01 必须结清。
  - **同样记录做对的部分**（八项逐点比对全一致、全树无实际 `sma_tiny` 顶替、app 骨架
    文档质量高）——它算术是对的、结构是错的，而**只有结构审能看见后者**。
- **模块结构更正（R53，本轮）**：*"他的补充完全是敷衍，所以全部塞进
  不应该塞进去的模块，而不去新建应该用的模块"* —— 审计发现 `timeframe.gleam` 里塞了
  **19 个**属于 glib 其它三个模块的函数（`sma.gleam` / `bollinger.gleam` / `kdj.gleam` /
  `indicator.gleam`），838 行装 27 个函数（glib 同样行数只装 12 个，因为它拆成了四个
  文件）。
  - **后果（结构性）**：`sma_of` / `size_of` 私有 → 序列选择被锁死在 `timeframe.gleam`
    内部，**任何其它模块读不到 `sma_small`/`large`/`huge`**，唯一现成可读的是能硬编码的
    `sma_tiny` —— 这就是 owner 担心的"该用其他 sma 的地方全部用 sma_tiny"的结构性成因。
  - **已核实**：逐点比对八项，**目前尚无实际的 sma_tiny 顶替**（五路 SMA 递推、中心线
    选中、σ 窗口、SMA/σ 原料、leaf 判据、move 幅度、chart 映射全部与 glib 一致）。
  - **已做**：新建 `sma.gleam`（三个访问器 **pub**）/ `bollinger.gleam` / `kdj.gleam` /
    `indicator.gleam`（含 type `BarError`）；`timeframe.gleam` **838 → 440 行**，只剩
    8 个 pub fn + `Timeframe` type。`indicator` 保留管道形状（R40/R41 owner 裁定优先于
    glib 形状），实现体在 `indicator.gleam`，纯函数 bar→bar 不命名 record。
  - 新增 `test/sma_test.gleam` 4 个测试（RED→GREEN）。门禁：format/check/docs/export = 0；
    test **102 passed / 1 failure**（唯一失败是 Phase 03 既有 todo）；WAE 1（21 Todo + 57
    unused，**与拆分前一致，零新增警告**）。
- **顺序纠正（owner 当面）**：*"你 model 都没做完，你去做什么 View？"* —— 已先把
  model 补完，再做 View。Phase 03 的计划和 03-01 骨架仍保留，但排在 Phase 02 之后。
- **Phase 02 完成（GDLTDD，本轮）**：`test/domain_steps_test.gleam` 8 个 RED 测试先崩
  （85 passed / 9 failures）→ 填 5 个 body + 删 1 个死函数 → GREEN **93 passed /
  1 failure**（唯一失败是 Phase 03 既有的 `app_shape_test.from_event` todo）。
  - `timeframe.leaves`/`branches`/`strategy` 按冻结 glib 填实：settled leaf 写字段
    （R40/R42，非 glib 的 tuple）、exit 计数读 settings（R40-A）、Yang-only 手动策略
    （UC-62）。无库内 panic，无 O(n²)。
  - `branch.branch_size`/`start_end_move` 签名改 `Option`（growing branch 无 late bar →
    None，R1）；零调用方，无需改调用点。
    > **2026-11-23 更名**（owner 当面裁定「命名不当」，R51）：`branch_stat` →
    > `start_end_move`、`recognised_move` → `enter_exit_move`；`move_between` 与
    > `branch_size` 保留。名字现在说出量的是哪一对 bar。旧名按历史如实保留在
    > `docs/RULINGS.md` / `docs/PENDING_DECISIONS.md`，并加更名注。
    >
    > **2026-11-23 再修正（R52，同日 owner 两轮）**：owner 指出 *"从move这个名字完全
    > 看不出他 return的东西"* + *"当这 move 和 move_between 同时存在于一个 module
    > 的时候，move 这个名字误导就更强烈"* —— R51 只改了"量哪一对 bar"，没管"返回什么"。
    > 新增 `src/glibe/move.gleam`：type **`Move(magnitude, duration, per_bar)`** +
    > `move.move_between`；`branch.start_end_move`/`enter_exit_move` 返回 `Option(Move)`；
    > `branch.move_between` 随 type 搬走。**公开 API 已无匿名元组**（除 plushie MVU 强制的
    > `runtime.init`/`update` 形状）。
  - `branch.branch_exit_leaf_size()` 无参零调用方 → 删除；值由 config 的 per-interval
    表 → settings → branches 承载（R49/core §5/一 owner R50）。
  - **domain 层 todo 清零**；WAE 21 Todo 全部在 app 层。
- **门禁**：format --check 0 / check 0 / test 93 passed（1 known Phase 03 todo）/
  docs build 0 / export 0 / WAE 1（仅 app 骨架 todo+unused，预期）。
- **撤销的两项决策**：① carrier / widget-set；② domain R.5 阻塞 03-01。均为把按计划
  该自己做的实现工作当 owner 决策；决策区恢复 **0 项**。
- **下一步**：Phase 03（app/view）。仍按已提交的 03-01/03-02/03-03 计划，一个 App、
  一个 Desk、chart 在 View widget state、归档后 targeted CustomWidget 单 bar 推送。

## 2026-11-23 (历史 — plan 02-01 完整指标集 + 02-02 四 helper 已落地)

- **02-02（同日，GDLTDD）**：8 个 leaf/branch helper 逐个对照冻结 glib 审计——
  4 个规则完整、签名一致的按 RED→GREEN 填实：`leaf.next_yin_leaf`/`next_yang_leaf`
  （glib `leaf.gleam:207-247`，death=新高/新低 sma_tiny，阈值读自己 start）、
  `branch.next_yin_branch`/`next_yang_branch`（glib `branch.gleam:346-424`，recognition
  出生、leaf_size>=exit_size 关闭、closing 是长度测试、growing 原样 carry）。
  新建 `test/leaf_test.gleam`/`branch_test.gleam` 各 5 个断言；RED 76 passed/10 todo
  崩溃 → GREEN **86 passed**。3 个真实缺口保留 todo + R.5：`branch_size`/`branch_stat`
  的 Option 签名（牵动 DataBranch 定义，属架构决策）、`branch_exit_leaf_size()` 无参
  却按 interval 取值。详见 `.planning/.../02-02-SUMMARY.md`。
- **门禁（02-02 后）**：format/check/test/docs/export 全 0；test 86 passed；
  WAE 53→ 13 Todo + 18 unused（已填 helper 的 todo/unused 消失），无新类别。

- **owner 2026-11-23 裁定**：*"所有技术指标，glib有的，你不能残缺不全"*。此前我把 glib 的指标
  砍掉一大半（five SMA 只算 tiny/medium、BB 只写 2 条外轨、KDJ 无 M、band 中心写死 medium），
  拿"chart 不消费""字段不存在""待确认"当借口——这是错的，已纠正。旧的"band 中心 = sma_medium
  是我的实现决定，待确认"整段作废。
- **02-01 完整落地（本轮，未提交）**：`DataBar` 补齐 glib 全部计算字段——五条 SMA
  （tiny/small/medium/large/huge）、七条 BB（bb_m/u3/u2/u1/l1/l2/l3）、四条 KDJ（K/D/J/M）、
  Welford σ 三态、KDJ 极值缓存四字段、YinLeaf/YangLeaf CMA；出生全部播种 at
  `api/sourcebar.to_databar`。`indicator` 按 glib `indicator.gleam:35-54` 顺序填全：
  五条 SMA O(1) add/subtract → `bb_m = sma_of(sma_for_bbm)`（SELECTED 中心，week/month 选
  small/tiny）→ σ 用该中心自身窗口 → band 七线（下轨插值前 floor）→ KDJ K/D/J/M。
  全部 O(1)，无 `Σx²−(Σx)²/n`、无逐 bar 全窗 fold。`leaf.leaf_cma` 照 glib 填。
  `IntervalSettings` 是 R40-A pipe 参数。详见 `.planning/.../02-01-SUMMARY.md`。
- **门禁实测**：format/check/test/docs/export 全 0；`gleam test` **76 passed**（原 64）；
  WAE 53（17 Todo + 36 unused），剩余都是未填的 R.5 step + skeleton unused，无新类别。
- **术语清理（owner 要求"彻底清理，永不再犯"）**：全库中文"叶子"37 处逐段核对，清理 16 处
  滥用（零 import 叶子、让叶子活起来、让根做叶子的活、从叶子到根、抽成叶子模块等 → 最底层模块 /
  Timeframe / 结构 / 依赖末端）；保留 20 处合法（owner 逐字原话、R33 规则陈述本身、专指
  YinLeaf/YangLeaf）。铁律写入项目 MEMORY.md。
- **未做（R.5 开放点，不臆造）**：`leaves`/`branches`/`strategy` step 及其 helper 仍 todo
  （死亡判据、branch Option 签名、策略规则未裁决；这些属工作项非待决，不进 PENDING）。
  sourcebar_gate 仍未读 interval 选 config（无 in-scope 消费方，插入会造 WAE unused）。
- **决策区当前 0 项**（2026-11-23 owner 当面纠正后恢复）：我一度误登的「carrier / widget-set」
  决策 1 已整条撤销——那是我没读已有设计就凭自造的 widget-state 架构造出的假缺口。owner 逐字：
  *"你提了一大段貌似专业实则愚蠢的问题……你无视 plushie 的基本技术架构 view-model-update，
  也无视我反复要求并追问你的，Desk model 下的多broker 多 instrument 多 timeframe 如何在
  View层面在 App中同时运行的设计要求如何实现，你也完全无视本项目中多次记录下的我的直接
  指导意见。"* 设计本已在库（归档 06-02 §G + `dashboard.gleam ////` + try_plushie 实证）：
  chart 状态在 app model（MVU），一个 stable-ID chart per (broker,symbol,interval)，glibe 一个
  App（RULINGS:5408）。`runtime.update`/`view(desk)` 是按计划待填的实现工作，不是待决项。撤销
  全文见 `docs/PENDING_DECISIONS.md`。旧 2026-11-21 节降为历史。

## 2026-11-21 (历史 — interval 来源 = SourceBar 变体 + 二选一；planning 重建已落地)

- **二选一裁定（owner 逐字 + 实测）**：周期（interval）的唯一 type 载体 = 到手的 closed `SourceBar`
  变体；`sourcebar_gate` 删去 `interval: Interval` 参数（实测 WAE 报 `timeframe.gleam:145`
  `Unused function argument`——死参数）；不给 `Timeframe` 加常驻 interval 字段（违反 R37/R46、
  与 `growing_target_sourcebar` 重复）。生效链路：sourcebar_gate 读 `sourcebar.interval(of: bar)` →
  `config.for_interval_default(interval)` → 作为 R40-A pipe 参数进 `databar_processing`。
  **收回我上一轮两处错**：① interval key 来自 Instrument Dict key（错，consumer 侧）；
  ② sourcebar_gate 的 interval 参数不冗余（错，是死参数；模块 `////` 那句「两个事实被比较」是未实现意图）。
  详见 `docs/RULINGS.md` 2026-11-21 节 + plan 02-01 三段。决策区 0 项。
- **planning 重建落地（2 个已推送 commit）**：`2a4ade5` 归档旧 glibe `.planning/`（45 文件
  `git mv` 到 `.planning-archived-2026-11-20/`，glib 的 `.planning` 只读未动），新 BRIEF +
  ROADMAP + 6 个 skill 格式 PLAN；`4e8a0fc` 执行 01-01 重定向 24+3 条悬空 `////` 引用
  （src+test），只改注释行，门禁全绿（format/check 0、test 64、docs 0、interface 5 新路径）。
- **待执行**：plan 02-01（四个 `timeframe` step 填体）——前置是 sourcebar_gate 签名变更（本轮），
  之后 indicator 的 O(1) carried 字段 + settings 参数链路。R.5 leaves/branches 开放点仍在。
- **config.gleam 定位（owner 逐字）**：*"config这个模块是随着项目开发，逐步增减调整的，类似
  gleam.toml 是随着项目开展变动的. when you have something to be set by user, you add them
  into config.gleam"*。config 是随项目开展逐步增减的设置模块，加入触发器 = **user-settable**；
  不因此把所有硬编码字面量收编（wire codes / UTC 网格 / R8 判定 / 递推算术都不是 setting）。
  与 R46「config is a must」互补（一个说不能没有、一个说会增长），新增项仍守 R26/R32。
  详见 `docs/RULINGS.md` 2026-11-21（二）。
- **术语更正：弃用 `grade`（owner 逐字）**：*"the word grade is not from me … I have no idea"*。
  查证 `grade` 是 AI 造词（glib `NAMING.md:358` "mine to propose"），owner 用词 = variant/变体 +
  interval。本状态节与 2026-11-21 裁定节里的 `grade` 一律改读 `interval`（周期值）/ `variant`
  （九成员类型）；裁定本身不变，只换词。历史节与冻结 glib 引文里的 `grade` 保留原样。
  详见 `docs/RULINGS.md` 2026-11-21（三）。
- **术语：Gleam 只有 type，不说 enum（owner 逐字）**：*"gleam doesn't have enum, it only has
  type. Since there is type there, why do we still need an enum?"*。不需要；glibe 新文字写
  `custom type` / `closed type` / `variant`，`enum` 仅限 owner 引文与 byte-equal core 镜像。
  src 四处注释已改词。owner 进一步澄清：*"when we talk about enum in gleam, we are just doing a 比喻 for coders who are coming from other languages."*——`enum` 只是面向外来程序员的比喻，不是设计名词。详见 `docs/RULINGS.md` 2026-11-21（四）。
- **名字/沿革/定位（owner 逐字）**：`gl`=gleam、`ib`=IB、`b`=binance、`be`=BEAM、`e`=erlang+elixir；
  祖先是 Smalltalk（3D、大 Kline 嵌套小 Kline、View 直映 model，原始文件已失）→ seib（CoffeeScript）
  → glib / idib → glibe。owner 的简单画法：`Smalltalk → seib (-> ibOptions) → glib → idib →
  glibe`。`ibOptions`（Python+Pandas）**从 `seib` 分出**，不在直系代码/语言路线上；但 owner 追加
  逐字：*"手工策略以及一些设计，来自ibOptions……细节丰富，结构迥异，语言垃圾（Python+Pandas）"*——
  手工策略与部分设计来自它。我此前写「侧支不回流」过强，按此更正；不等于要搬 Python/Pandas 结构。
  **glibe = 今后唯一开发项目**；
  简化 Smalltalk、保留最简指标体系、多 broker、AI 策略模块是 owner 的产品目标，不是已落地代码。
  owner 追加归宿声明（逐字）：*"我用了几十年时间，从Smalltalk出发，归宿到BEAM，以后不会再变化了"*——
  BEAM 是路线终点，不再换语言/平台重写；与 R16–18/R42 一致，不新增实现义务。
  owner 追加技术理由（逐字，属判断非实测）：Gleam 比其它语言极其简单（但不如 Smalltalk）、
  小巧语言里有完整严格 type / 纯 functional / 无成本分布式并发；BEAM 唯一做对分布式计算，
  BEAM 语言互通直接互动——*"这是技术选择落地的根本原因"*。另举 Swift 做对照：owner 说其多年加设计、
  6.x 严格设计难用，同时明确它是「很负责任的高质量语言」。按 owner 指示已查官方版本史
  （5.5 async/await+actors → 5.7 Sendable → 5.10 complete checking=warning → 6 opt-in=error，
  官方称多年演进、迁移期数百上千 warning 不罕见；源见 `docs/RULINGS.md` 2026-11-21（五））。
  owner 的质量评价仍是判断，版本史是我核实的公开事实。owner 又指出：其它语言同样的问题不是没有/
  已解决，而是作者没看到 / 无法彻底纠正 / 成本太高（判断，未逐语言核验）；Swift 早期无 actor、
  多线程靠 ObjC 旧框架（WWDC16 GCD + Apple 论坛 2018 答复已核实）；好的多任务语言设计困难，
  即便 LLVM 作者也要多年团队努力，Gleam 令 owner 惊艳（owner 评价，非我的量化比较）。
  owner 亲测 Mojo 后不喜欢：借助 Python 资源的 Swift 简化版、太早期、绑定 Python 世界；结论仍是
  gleam+BEAM，BEAM 经实战考验（owner 判断，我未实测 Mojo）。  owner 又以 PHP2Shell 事件为例说明
  语言/平台选择要慎重（判断；owner 追加指认逐字：*"你提到PHP，对，我指的是这件事"*——确指 PHP 漏洞，
  不是泛指 IT 故障集群）。按 owner 指认重查：PHP2Shell = CVE-2026-109618/109619，CVSS 9.2，潜伏十余年，
  OpenAI "Patch the Planet" 下 Calif/Wiz 用 GPT-5.6 Sol + Gemini 4 Argon 于 2026-10-21 发现并披露；
  在野利用两面（Amazon/CISA KEV 有据，OpenAI/Wordfence/Wiz 说无大规模成功利用）；NSA 故障是 Clayton
  明说的「打 PHP 补丁后系统没按预期起来」（多家引 Fox Business 原话 + 国会听证，上一轮「单一来源」
  记法作废）。同周 Microsoft/FAA/Chase/Apple 各有自身归因、官方称无协同攻击。owner 又推理：PHP 广泛
  采用、全行业必须跟进补丁，若真有组织黑客/地下势力介入就不简单，*"好在没有那么大的后台"*（判断，
  无证据支持或反证）。详见 RULINGS 本日节。只解释归宿，不新增实现义务。逐字与全文见
  `docs/RULINGS.md` 2026-11-21（五）；README 已加对应章节。

## 2026-11-20 (III) (历史 — R46 误读更正 + config.gleam 落地 + glib 冻结裁定)

- **认错层（owner 逐字）**：*"R46 作废了 settings 容器，这是错的，config.gleam is a must,
  see glib for some of the use case"*。R46 只作废 AI 自造空壳 `TimeframeSettings` +
  `Timeframe.settings` 字段 + `new()`；我错误泛化成「config 整体作废」，拿它当借口不填
  indicator。已修正 RULINGS R46 更正段、R.5 两条、06-06 §5。
- **glib 冻结裁定（owner 逐字）**：*"glib project 已经冻结…文档和代码都不会再改变，他并
  没有完成，也不会完成，glibe 将会取代他，纯 BEAM 无 JS，所以你引用 glib 文档和代码
  都可以"*。glib = 冻结稳定快照、可放心引用（R38 文档/实现对比仍执行）；已记 RULINGS R42
  澄清。引用效力：owner 原话 > 冻结 glib 文本。
- **config.gleam 落地（gdltdd，每个 code file 都走）**：active `src/glibe/config.gleam`
  新建——`Settings`/`IndicatorSettings`/`StructureSettings`/`IntervalSettings`/
  `SettingsError` + `default_settings`/`for_interval(_default)`/`validate`/`describe_error`。
  窗口数字照抄 glib `config.gleam:216-294`（有出处：SMA 7/70/140/252/504、KDJ 7/3/2/10、
  bb 1.99、两 per-interval 表），键用 glibe 9 个全名 Interval（R21）；不含
  `Timeframe.settings`/`new()`。`api/interval.all()` 同步新增（对位 glib，config 完整性检查
  的枚举源）。8 条 config 测试 + 1 round-trip：RED（8 failures 全是 todo）→ 逐体 GREEN。
- 决策区仍 0 项（均为 owner 裁定/认错，非待决）。config 是参数源，`timeframe.indicator`
  四个 step 仍 todo（R.5 leaves/branches 开放点未到位）。

## 2026-11-20 (II) (当前状态 — chart 自有包修复 + DataBar 字段补齐 + O(n²) 禁令)

- **chart 修复完成**（owner 裁定自有包直接改）：`bar_stream_chart` 1.2.0→1.2.1，
  `carried_bounds` 两分支 live_kdj 恒 `[0,100]`，两条回归测试 GREEN（包内 17 passed），
  探针实测 affine 恒等 `Affine(16,1,14,0)`。glibe 依赖改本地 path
  `{ path = "../bar_stream_chart" }`（manifest 仅此一条变 source=local，未升级其他包）。
  owner 定稿后重新 publish 1.2.1，再 `gleam add` 恢复 hex。详见 06-04 + RULINGS。
- **DataBar 补全 8 字段**（owner："glibe 不是你写的吗"）：承认是我漏加、非待决；照抄 glib 原始
  DataBar 的 sma_medium/yin_leaf_cma/yang_leaf_cma/k/d/j/bb_u3/bb_l3，birth 种 0.0；
  `dashboard.data_bar_to_chart_bar` 一一映射（NoSignal→chart.SignalHold），RED→GREEN。
  chart 成为这 8 字段的真实消费方（R26/R32）。收回"需 owner 拍板加哪些字段"说法。
- **O(n²) 禁令**（owner："Qn2 一律指 O(n²)"）：指标计算必须与 glib 比对、排除 O(n²) 批量黑代码、
  用 O(1) stream。实测生效源码全是 stream；O(n²) 批量 `list.fold` 方差法只在废弃 notes，
  已被 stream 取代；owner 裁定 `DESIGN.md:1427` 明禁 `Σx²−(Σx)²/n`。约束落点 06-06；
  将来填 `timeframe.indicator` 必须 Welford / add-subtract-leaving / amortised KDJ。
  **本轮未实现**四个 step（窗口参数归属见 R46/R32 + PENDING_DECISIONS R.5）。
- **门禁（本地 chart 1.2.1）**：format/check/test(56)/docs/export 全 0；WAE=1 =
  19 todo + 40 unused arg（骨架基线，无新增 warning）。两个 repo 分别提交。

## 2026-11-20 (当前状态 — owner 纠正 dashboard 设计的错误层 + 触发点裁定 + chart issue)

- **被纠正**：我拿 glibe `.planning` 笔记 + 推断搭 dashboard（"bar 经 Msg 直接派发到 widget
  push"），没读 owner 让 AI 记录的 glib 权威设计。owner："不要在瞎搞一套，跟我设计完全对不上。"
  先读 `glib/docs/SYSTEM_MODEL.md` §12.4/§12.8、`DESIGN.md` §1.23 全文，撤销旧推断。
- **逐条对齐的 glib 设计原文**：one writer / one door / no dedup（`SYSTEM_MODEL.md:1344/1364`）；
  "model changes at working_databar_archived and the view follows"（`:1356`）；bar 只从
  `databar_list` history 画、working bar 永不画（`:330/344/618/622`）；no shadow（`:626-639`）；
  结构不画只列表（`:388-399`）。
- **触发点裁定**（问 owner 一个精确问题后定）：唯一触发 = `working_databar_archived` 完成；
  owner 选"归档后读 history head"（非 DESIGN.md:2474 的 before/读 working_databar）——从
  `databar_list` head 取刚归档的 bar 交 chart。落点 `06-05-TRIGGER-RULING.md` + RULINGS 同节；
  06-02 §G3 / dashboard `////` 已改写，旧推断标作废。
- **chart bug 实测（owner 要"报告 issue + 制定计划"）**：`bar_stream_chart` 1.2.0 KDJ affine
  缺陷，探针证根因 = 第一根 bar 把 live_kdj 收窄（`:421-422`）而 reference 固定 `[0,100]`
  （`:459`）。issue + 4 步修复计划（根因/回归测试/发版 1.2.1/glibe update）写入
  `06-04-CHART-ISSUE.md`。本地 chart repo 与 hex 缓存逐字节同源；本轮未改外部包。
- **触发理由的深一层（owner 追加追问）**：*"working_databar 还在工作就不能更新 view，因为
  model 不完整……他们各自的 field 什么时候完成，你不懂就去看文档。"* 回读 glib `SYSTEM_MODEL.md:236-254`
  得到逐字段完成时序表（bar→sourcebar_gate、SMA/KDJ→indicator、CMA→leaves、branch→branches、signal→strategy、
  history+None→archive），写进 `06-05` §C1 + runtime `////`/`///` + RULINGS。`Some`=半成品=禁 view；
  `None`=完整=可画（`:487-489` 逐字保证）。我之前 runtime 注释只说"bar 换位置"，漏了"各层 field
  完成度"这一层，已补正。
- 已搭 `app/runtime.gleam` 骨架（Model=Desk，init/update/view/on_event；trigger=archive 完成）。
  `init` 填绿（空 Desk + `runtime_init_is_empty_desk_test`），`update` 仍 todo。
- **单 bar 更新机制填绿**：`dashboard.push_one` = `bar_stream_chart.push(state.chart, bar)`。
  RED（`push_one_increments_chart_test` 失败于 `dashboard.gleam:107` todo）→ GREEN：
  **54 passed**，count 0→1→2。`////` 状态行同步（不再声称 no working line）。
- **两个待补缺口（非待决，R26/R32 随 consumer 落）**：① DataBar→chart.Bar 字段映射——glibe
  DataBar 只有 sma_tiny，chart Bar 需 sma_medium/yin_cma/yang_cma/k/d/j/bb_u3/bb_l3（glib 原始
  DataBar 全有），加哪些由 owner 定，本轮不发明；② identity keys + carrier（glib 用 JS
  lightweight-charts，无对应，待 owner 裁定）。详见 `06-05` 待补缺口段。
- 决策区仍 0 项（触发点是 owner 裁定，非待决）。下一步：全门禁。

## 2026-11-19 21:40 (历史 — 项目评审 + app 第一个 body 填绿：from_event)

- owner："回顾和评审项目，然后继续。" 先评审再按 gdltdd 继续填 body。
- **评审结论（全实测）**：doc-tdd 干净、与 origin 同步；format/check/test(50)/docs/export 全 0；WAE 1 =
  20 todo + 41 unused arg（骨架基线）；决策区 0 项。R43 抽查引用：`cache_key` 的 "future release" 原文、
  `SpecShape@122`/`Chart opaque@201`/`empty@289`/`push@400`/`shapes@805`、12 变体 Event、
  `dispatch_event@plushie.gleam:376` 全部与真实源码一致，**无编造/漂移**。`MsgVoice`/
  `MsgSourceBarArrived` payload 仍是 placeholder（injection carrier 未落，非漂移）。
- **填第一个 body（gdltdd §5→6）**：`app/message.gleam from_event` = `MsgEye(event)`。
  先加真实断言测试 `from_event_wraps_event_test`（pattern-match 内 Event，不用 Eq；穷举 Msg 三构造器
  无 catch-all）→ RED：`50 passed, 1 failures`，失败点正是 `message.gleam:84` todo。
  填一行 body → GREEN：**51 passed**；WAE todo 20→19、unused arg 41→40（恰好一个 body）。
  `////` 状态行同步更新（不再声称"no working line"）。
- 门禁：format/check/test(51)/docs/export 全 0；WAE 1 = 19 todo + 40 unused arg。未动其他 body/类型/依赖。
  决策区 0 项。下一步：`push_one`（需 Chart 构造 + bar 映射）或 `SpecShape→Node` 翻译。

## 2026-11-19 08:51 (历史 — owner 补充复合 todo 第二条判据：import→结构 + WAE 更细；仍是 can)

- owner："sometime compond todos can map your imports into structure without actual working code,
  while the compiler warnings now become more helpful"（08:46 的 "you can, not you must" 之后补充）。
- **编译器实证**（throwaway probe）：case-of-todos 版把唯一 import 从 `{type Grade}` 扩成
  `{type Grade, Low, Mid, High}`，三构造子各被一个 todo 臂消费 → **无 unused-import 警告**，import
  被 frame 当结构用；WAE 从 1 个 Todo 变 3 个带 file:line 的 Todo（R48 per-line 清单更细）。
  git 同源：`f839c71` 的九臂 `case interval`。
- **合并判据**（两条都是 can）：(a) 各臂携带不同设计选择 或 (b) 想让 import 进结构 + WAE 变细
  清单 → 用复合 todo；各臂相同（`from_event`）→ 整函数 todo。RULINGS「08:40/08:46」§三记全。
- **代码不变**：`from_event` 过度应用已回退、树干净；probe 在 /tmp。决策区 0 项。

## 2026-11-19 08:46 (历史 — owner 澄清 gdltdd todo 粒度：复合 todo 可用非必须；我的过度应用已撤销)

- owner："todo也可以是细化的todo我演示过，就是case 或 use 等等之下的各小点的todo，本质是函数细节
  不做，框架却可以先架好" + "you can, not you must use compond todos"。
- **出处按 `<{human:` 搜 git 历史确认**：`instrument.gleam:116` @ `2c54535` 的 `<**human: …**>`
  "a case match to todo in each case, so you can find if the args are designed well"；落地 = `f839c71`
  的 `case interval` 九臂各带一个钉死具体 provider 的 todo。判据：各臂**不同**、每臂能钉一个设计
  选择时才拆；各臂相同（如 `from_event` 12 臂都是 `MsgEye`）则不必拆。
- **我的错 + 撤销**：先把 `from_event` 强拆 12 臂 case-of-todos，owner 纠正后回退，`git diff` 归零，
  `gleam check` 0，树干净。RULINGS「08:40 / 08:46」记全。
- **代码状态不变**：app 骨架仍是 08:35 的整函数 todo 形态；门禁基线 check 0（其余同 08:35）。
  未填 body、未改类型/依赖。决策区 0 项。

## 2026-11-19 08:35 (历史 — 多×多×多 view 方案从官方找出；gd 落地：难点笔记 + doc-first 骨架 + shape 测试)

- owner 追问：多 broker×instrument×timeframe 的 view 层怎么做、view-model 通信与熟知做法的差异、
  **如何绝不搬运 model 的 list**，要求从书上找官方方案。
- **官方答案**（06-02 §G，逐条带出处）：我熟知的 React `view=state.items.map` 正是被禁的搬运；
  官方 canvas tutorial 也这么写但是小 demo。真正机制 = (1) composite widget `WidgetDef(state,props)`
  自持增量 state、runtime threads across renders、事件在 widget 层消化；(2) bar_stream_chart 的
  `push(chart,bar)` 是唯一入口、**没有 load-list/batch**，Chart 不存 bar 列表副本、`shapes` 出
  SpecShape IR。⇒ "搬 list 进 view" 在类型上无入口，是机制不是纪律。view 只读派生 IR；Desk 仍
  唯一 source of truth（L1 领域纯核 `Desk->Desk` 与 L2 图表形状累积分开）。
- **gd 落地**：笔记 `06-02-CHALLENGES.md`（A–G 节）；依赖 plushie_gleam 0.6.0 + chart 1.2.0
  （try_plushie 实证版本）；骨架 `src/glibe/app/{message,dashboard}.gleam`（`////` 引用 06-02，
  全签名具体类型、body 全 todo）；`test/app_shape_test.gleam` 4 个 shape test（`push_one` 签名
  编译证明无 List 入口）。
- **门禁**：format 0 / check 0 / test **50 passed** / docs 0 / export 0；WAE 1 = 20 todo + 41
  unused arg（R48 skeleton 预期）。package-interface 17 模块、app 两模块文档已导出。
- **不跨步**：未填 body、未实现适配；下一步 RED→GREEN 逐 body。决策区 0 项。见 RULINGS「08:35」。

## 2026-11-19 08:30 (历史 — 删 webclient；读书笔记落地；设计 plan 按读书+owner 更正修订)

owner 逐字两条合并（本轮）："webclient删除，继续做" / "try_plushie 重在 try 给别的项目探路，
type 结构业务流程可能都有问题……只需知道 plushie 走得通" / "业务流程根据我的设计指导，实现
参考 glib（违反我设计的不要照搬）" / "view 层……本来都是 Dashboard，对应 model 的 desk……
不要跟随 try 用 Desk" / "要想设计好，必须先读书，写好读书笔记"。

- **webclient 已删**：`git rm -r webclient/`（3 跟踪文件）+ build 残留。00:03 裁定的执行收尾。
  删后门禁实跑 format 0 / check 0 / **test 46 passed**。历史裁定里提到 webclient 的陈述不动。
- **读书笔记**：`.planning/phases/06-app-architecture/06-00-READING.md`（书单记对没问：Elm /
  iced / plushie 官方当前源）。系统读 plushie guides 01/14/15/16 + reference app-lifecycle /
  composition-patterns / configuration + Elm Architecture + iced philosophy。
- **设计 plan 修订**（06-01）：加资料可靠性分级（owner 设计=依据 / glib=实现参考 / 官方文档=
  接口契约 / try_plushie=仅证 plushie 走得通）；加裁定 H **view 叫 Dashboard**（不叫 Desk）；
  读书纠正两处——多窗口≠多 runtime（官方共享一个 model/update/view）、消息归一用官方
  `app.application` + `on_event`；候选模块 `view.gleam`→`dashboard.gleam`。
- **App 实现未动手**：未建骨架/未写函数体/未加依赖/未定库版本。决策区维持 0 项。
  下一步 gdltdd 逐模块。见 `docs/RULINGS.md`「2026-11-19 08:30」。

## 2026-11-19 02:18 (历史 — 决策区 0 项 → 出 app 架构设计 doc/type 层；未建骨架)

- owner："需要我决定什么？不需要就不用等我发话。" 实读 `PENDING_DECISIONS.md` = **当前 0 项**；
  不弹卡片、不追问，继续推进 app 架构设计。
- **本轮产出**：`.planning/phases/06-app-architecture/06-01-PLAN.md` —— 把 00:22「BEAM-only」
  总纲展开成三层 ownership：L1 领域核（`Desk` 唯一 source of truth，不动）/ L2 MVU runtime
  （Model 引用 Desk、Update 纯函数、View 产 SpecShape；眼耳口各一 runtime 经 shared actor 广播；
  **是表现层循环、非 R33 调度器**）/ L3 边界 adapter（输入 SourceBar→Msg、视觉 SpecShape→renderer、
  耳口 STT/TTS 平台隔离）。附 7 条兄弟项目坑→机制表。
- **不跨步**：未建 src 骨架、未写函数体、未加依赖、未定库版本、未改任何 tree 源码。设计是推论
  （出处逐条标）、非新裁定；决策区维持 0 项。下一步按 gdltdd 逐模块 doc/type → 空架子 →
  测试 RED → 填体 GREEN。见 `docs/RULINGS.md`「2026-11-19 02:18」。

## 2026-11-19 00:26 (历史 — 方法论前提：不读书会害死你；用 plushie 必读 Elm/iced/plushie 官方文档)

owner 逐字："首先你可以明确，如果不读书，会害死你。所以用plushie你要去读Elm 读iced 读plushie
的官方文档。try_plushie 就是不读书，所以后来推翻重来，用了官方的做法，很快就完成了自己瞎编
半天搞不出来的东西。"

- **读书先于设计**：任何对 plushie / Elm MVU / iced 的架构判断，先读官方文档原文，不凭代码
  形状或想象。try_plushie 实证（我本轮核实的逐字）：`plushie-architecture.md:2198/2200/2302`
  owner "按官方的指引做，你自己挖下的很多坑都不会有"、"十根手指套一只手套"、"什么都重来一遍
  自己瞎整"——它推翻重来、用官方做法很快完成。
- **本轮实读**：官方 `guides/16-shared-state.md` 全文（shared actor + 每 renderer 一个 runtime，
  "each runtime is a full Elm loop"）+ 官方 docs 完整索引（17 guides + reference）。发现当前版
  guide 措辞已与 try_plushie 旧引用不同（文档在重梳）→ 必读当前官方源，不引用旧二手记录。
- **必读清单**：Elm Architecture、iced book（`book.iced.rs`）、plushie 官方 guides（14/15/16）+
  reference。读完全部再出架构设计，按 gdltdd 落 doc/type，不先建骨架、不跨步。见 `docs/RULINGS.md`「2026-11-19 00:26」。

## 2026-11-19 00:22 (历史 — 架构定案：全面依赖 BEAM 自身能力完成前端后端一切)

owner 逐字："现在你的项目不是缺少一个环节吗？就是App究竟用什么架构做，现在不应该一步跨出
太远，记住 gdltdd gleam document led tdd. 所以你目前可以决定的事是：项目全面依赖BEAM自身
能力足够完成前端后端一切。架构定了。"

- **架构定了**：glibe 全面依赖 BEAM 自身能力，BEAM 足够完成前端 + 后端一切。这就是总纲。
- **不跨步**：owner 明确"不应该一步跨出太远"。本轮**不**定 app 内部结构、不点名 renderer /
  声控库最终组合、不建代码骨架；那些按 gdltdd（doc/签名先行 → 空架子 → 测试 RED → 填体
  GREEN）逐模块落地。决策区维持 0 项。见 `docs/RULINGS.md`「2026-11-19 00:22」。

## 2026-11-19 00:10 (历史 — 认错：00:03 把"包也支持 web"当论据是逻辑错误，已删；结论不变)

owner 怒斥 00:03 回答："你说他也支持web，所以你tmd就离不开web了？我问你你有狗肉了是不是
可以不用吃屎了，你说不，狗狗也会吃屎。" **这是逻辑错误，不是措辞问题。** 问"有 A 了是不是
不用 B"，答案就是"是"；我拿"bar_stream_chart 框架中立、web renderer 也能消费 SpecShape"去
淡化结论，等于"不能不吃屎，因为狗也吃屎"——把能力当成需求、把无关事实当论据。已删除
RULINGS / STATE / MEMORY 里所有"web renderer 也能消费"表述，00:03 标题去掉"因果链修正"。
**结论不变**：web front 不需要（视觉层自有闭合 + JS 禁令），决策区 0 项。见 `docs/RULINGS.md`「2026-11-19 00:10」。

## 2026-11-19 00:07 (历史 — 视觉层胜任已被实测确认；chart 包零 GUI 依赖；两处数字刷新)

owner 三连确认："bar_stream_chart 不是基于 plushie/iced/Elm 写的？用这个库不是解决了你抱怨plushie没有chart的问题？plushie是不是已经被 try_plushie 验证可以胜任？" **三问皆实查实跑确认**（本轮）：

- **chart 包零 GUI 框架依赖**：`bar_stream_chart` src 全部 import 只有 stdlib（float/int/list/option），README 逐字 "no GUI-framework dependency"。源码注释提 plushie/Elm 只是语境，真正 import plushie 的是上层翻译壳 `fusion_view.gleam`。
- **"plushie 无 chart"缺口已补**：图表规范层全在自有包，`fusion_view` 退成 `SpecShape → PropValue` 翻译壳；11-17 "自算 K 线几何"边界彻底不成立。
- **plushie 视觉层胜任已被实测**：try_plushie `gleam build --warnings-as-errors` exit 0、`gleam test` **48 passed**（本轮实跑）；覆盖多图隔离/单 bar 增量/zoom-pan/crosshair/实时 feed 到图/live bar 经 glib sourcebar_gate。昨天真窗口无 panic。
- **数字刷新**：`bar_stream_chart` **1.0.0 → 1.2.0**；try_plushie 测试 **35 → 48**（新增 live_feed/live_binance/live_websocket/live_export/multi_chart 五文件）。"更好状态"在兑现。
- 边界（客观）：胜任的是"眼"这半，声控半不在此链且 plushie_gleam 0.6.0 pre-1.0、lab 仍在开发。不翻案任何旧结论，最终落地属 owner。见 `docs/RULINGS.md`「2026-11-19 00:07」。

## 2026-11-19 00:03 (历史 — web front 出局，决策区清空为 0 项)

owner："你如果采用 bar_stream_chart 就不在需要web front了是不是？这还需要裁决吗？"
**结论：不需要 web，不需要裁决。** 视觉这半 = `bar_stream_chart`（图表层自有）+
plushie renderer（erlang target 显示层）已闭合，`webclient/` 至今空壳（`main() -> Nil`，本轮实读）；
排除 web 的直接依据是 owner 11-15 08:16 的"拒绝 JS target / BEAM 专属"裁定。
（原"web renderer 也能消费 SpecShape"的因果链表述已于 00:10 认错删除，见上。）

- **不需要新裁决**：web 出局是既有 JS 禁令的推论，不是新问题。
  `docs/PENDING_DECISIONS.md` 最后一项撤出，**决策区 0 项**——没有待你回答的问题。
  `webclient/` 保留空壳、不实现、也不专门删除。
- 不翻案：11-17 三项占优、11-18 图表资产更新其余结论不变；声控两缺、都不复用
  glibe model 两条边界不变。若 owner 另有用 web 的打算（如只当远程监视屏）本条可推翻。
- 只改文档（RULINGS / PENDING_DECISIONS / STATE / memory），未改任何 tree 源码。
  见 `docs/RULINGS.md`「2026-11-19 00:03」。

## 2026-11-18 08:23 (历史 — owner 出示自研 `bar_stream_chart` 1.0.0，昨日图表边界过时)

owner："our own made https://hex.pm/packages/bar_stream_chart"。实查（hex 页 + 本地源码 +
主项目接线）：`bar_stream_chart` 1.0.0，描述逐字"Incremental candlestick chart: one bar in,
that bar's shapes out"，发布者 hex 用户 `guo` / 2026-11-17，Apache-2.0，只依赖 gleam_stdlib，
**erlang target / 971 行纯 Gleam / 0 手写 JS / 0 @external**；包自身 10/10 测试、WAE 0 本轮实跑。
try_plushie 已正式依赖（`gleam.toml` `>= 1.0.0 and < 2.0.0`、manifest `source = "hex"`），
`fusion_view.gleam` 退成 `SpecShape → plushie prop` 翻译壳；主项目 WAE 0 / mock 35/35 本轮实跑，
patch 数字不变；本地源码与 hex 缓存 diff IDENTICAL。

- **修正的边界**：17:28 记的"无内置金融图表 widget、K 线几何全自算"**已过时**——图表规范层
  现在是 owner 自研、已发布 hex、纯 Gleam 同 target 的独立可复用包，复杂度移进自有资产。
- **重新评估**：17:28 "web 独有图表库成熟度优势"不再准确——两边都有图表库：web 第三方
  LightweightCharts（成熟度占优），plushie 自有 `bar_stream_chart`（自有/同 target/跨 renderer，
  但 1.0.0 首发仅 10 测试）。
- **不翻案**：17:28 三项占优 + "最终路线属 owner 裁定、被测对象仍在开发"结论原样保留；
  声控两缺、都不复用 glibe model 两条边界不变。四 tree 源码未改。详见 `docs/RULINGS.md`
  「2026-11-18 08:23」。

## 2026-11-17 17:28 (历史 — 补横向实测比较，16:50 的「定案」措辞降级为「比较后的推荐」；图表边界已被 11-18 更新)

owner 追问"你定下他，是经过比较，还是根据想象？"+"当然要实测比较，并且比较代码复杂
程度、与其他模块的顺应程度，综合评测"。**纠正**：16:50 只测了 try_plushie 单候选，
不是比较。本轮按同套指标实测两个方案，硬数据：

| 指标 | try_plushie (plushie 原生 GUI) | glib web client |
|---|---|---|
| target | erlang | **javascript** |
| UI 核心 | 1526 行纯 Gleam / 0 手写 JS / 3 `@external` | web 328 Gleam + 1047 HTML 内联 JS + 14 mjs / 27 `@external` |
| WAE | exit 0 | **exit 1 (3 warnings)** |
| 测试 | 35 mock / 35 headless | 171 passed |
| 声控代码在 app 树 | stub (a11y announce, 非真 TTS) | **0 命中** (只在 reference 文档) |
| 复用 glibe model | 否 — 拷贝 glib (134 import, timeframe 逐字节同) | 否 — 用 glib 主树 |

- **结论（比较后的推荐，非定案）**：视觉这半 plushie 在 target 顺应 / 边界纯度 / 门禁
  健康三项实测占优；web 只在图表库成熟度上占优。声控这半**两者都没有**（都在文档/实验，
  都不在 app 树）。plushie 是参考实现级候选，仍在开发 + pre-1.0 + 声控未接。
- **撤回 16:50「能当此重任 / 路线钉下」**：正确说法 = 经横向实测，plushie 是当前更值得
  投入的视觉候选，最终 UI 路线属 owner 裁定，且待 try_plushie 稳定状态再确认。
- 三处 tree 源码未改。完整数据/逐字见 `docs/RULINGS.md`「2026-11-17 17:28」。

## 2026-11-17 16:50 (历史 — try_plushie 单候选实测；「定案」措辞已被 17:28 降级)

owner 要求真评测 try_plushie 能否担当 glibe 的 app（UI）层："需要你自己去
评测，评测结果出来以后，可以确定 UI 的路线"。**结论：能，且正好补上 glibe
唯一缺的视觉那半。** 实测（非转述 lab 文档）：try_plushie 的
`format --check` / `build --warnings-as-errors` 均 0；mock 与 headless 双后端
各 **35 passed**；真窗口 `gleam run` 日志只有 Compiled/Running，无
init_timeout / renderer panic。双图隔离实测一张前进另一张 0 patch，单 bar
增量 `insert=1/3/1/3, remove=0, update_props=0`。

- **评测的四块**：眼（plushie 原生桌面 GUI，纯 Gleam、无 JS、整个 Desk 建成
  model）、耳/口（glib 三选一已实测 BEAM 闭环 `ffmpeg→whisper_cpp NIF→say`，
  四指令 4/4）、数据入口（glibe httpc / WS → 标准 SourceBar → glib timeframe）、
  组合（同一 BEAM 节点消息通信、可分可合，符合 owner「眼一个耳一个并用一个」）。
- **UI 路线据实钉下**：领域 model = Desk（top type，已清楚）；视觉 = plushie
  原生桌面 GUI（erlang target、不依赖 JS）；语音 = BEAM actor + NIF/say；
  入口 = glibe 取数 + glib 处理。不依赖 JS target，正是 owner 说的「原先
  glibe 那个不依赖 js 的 app 路线」的 GUI 补完。
- **诚实边界**：plushie pre-1.0（双重上游风险）；`voice.gleam` 是 stub（`speak`
  用 a11y announce 非真 TTS，声控半未在 lab 接线）；只带一份 BTCUSDT_1h 数据；
  无内置金融图表 widget；真窗口沙箱内无法看图、只确认日志无错（画面由 owner
  此前复现）。最终以此路线落地 app 属 owner 裁定，本轮不替定案、不新增待决项。
- 三处 tree 未改源码、仍干净。逐字与全部证据见 `docs/RULINGS.md`
  「2026-11-17 16:50」。

## 2026-11-17 16:12 (当前状态 — 已提交 + 纠正「全被挡」误判；16:01 节为上次)

owner 质问「为什么不提交、什么在挡你往前推」。答案：没东西挡，是我拖。

- **已提交并 push**：`doc-tdd` 三次 narrow commit，普通 fast-forward
  `5b44cdc..0fdfb69`（实现 / 裁定文档 / 工作日志），tree 干净。
- **往前推**：纠正 R.5 里「测量函数因 DataBar 无均线字段被挡」的误判——
  R46 删的是 settings 容器 + 窗口大小数字，不是 R3 点名的 `sma_tiny` 字段。
  `DataBar` 加 `sma_tiny`（出生 `0.0`），doc-led TDD 填 3 个规格自足的 body：
  `leaf.leaf_depth`、`branch.move_between`、`branch.recognised_move`。
- **门禁真值**：`format` / `check` / `docs` / `export` 全 0；`test` **46 passed**；
  WAE exit 1、**40 = 12 Todo + 28 unused arg**（15→12 Todo）。
- **剩 12 Todo 是真规格缺口**（非待裁决、不臆造）：leaf 3（leaf_cma 要 twin
  均值 reader 字段、next_*_leaf 要死亡判据）+ branch 5（branch_size/stat 签名
  该是 Option、next_*_branch + exit_size 要 per-interval 值）+ timeframe 4 管道步。
  逐项在 `docs/PENDING_DECISIONS.md` R.5；全文 RULINGS「2026-11-17 16:12」。

## 2026-11-17 16:01 (当前状态 — lab 整链核对；15:51 节为上次)

owner 指路：try_plushie 把整个 Desk 建成 plushie 的 model；核对它的
Desk ▸ Broker ▸ Instrument ▸ Timeframe 组合，「find how well they work
together」，glibe 是未来、保持移动。实测（读 lab 源码 + 跑双项目门禁）：

- **lab 真的测了整条链，glib 没有**：`try_plushie/src/try_plushie.gleam`
  `build_desk()` 建 2 broker / 5 instrument / 14 timeframe，身份全在 dict
  键里；`desk_model_represented_test` 钉住这些数字，两个 routing test 验
  按身份键选分支。lab 门禁 35 passed / check 0 error。glib `test/` 无
  同类整链测试 —— 这是 owner 说的「not covered by glib」。
- **已落地进 glibe**：`test/glibe_test.gleam` 新增
  `whole_chain_by_identity_keys_test`，把 lab 的装配缩成一个 Desk：三级键
  向下写、照原键读回，h1/d1 选中不同 timeframe、未写键在本层 miss。
  刻意**不在 Desk 旁另存 tf**（R33 唯一顶层 Value）。`gleam test`
  **43 passed**。
- **不搬的三样**：lab 的 `Model.desk` + 单独 `tf` 双份（R33 明禁）、
  glib 6 构造子的 provider `Symbol`（R28 / 10:27 否决）、`new()`（R49）
  与 `sourcebar_buffer`（10:16/10:25 否决）。全文见 `docs/RULINGS.md`
  「2026-11-17 16:01」。
- 门禁：`format` / `check` / `test` **43 passed** / `docs` / `export` 全 0；
  WAE exit 1、**47 = 15 Todo + 32 unused arg**，R.5 清单未变（新增真断言）。

**下面 15:51 及更早各节是历史，当前答案以本节为准。**

## 2026-11-17 15:51 (历史 — 当前状态见上节；文档与代码核对)

owner 逐字：*"you have to check whether docs and codebase are go along with
the design, so I don't believe 'Code untouched' is some good news"*。真去读代码、
跑门禁，查出并修正**四处**此前写成「不动 / 已一致」但实际不成立的东西：

- **代码里真的有被否决的词**：`timeframe.gleam:66`、`api/sourcebar.gleam:94`
  两处 `////` 设计注释里的 `replay`（违反 10:25 / 10:31）。已改成正面陈述
  （`one stream, no second path` / `no second path or separate batch treatment`），
  行数不变。`grep -rni "buffer\|replay" src test` 现为 **0**。
- **两个真实编译告警**：`timeframe.gleam:81-82` duplicate import、`:84` unused
  `idx`。已合并 import / 删 `idx`。WAE 从 49 降到 **47 = 15 Todo + 32 unused
  arg**，其余门禁 `format` / `check` / `test` **42 passed** / `docs` / `export` 全 0。
- **行号漂移**：填 body 把行推后，Guide / RULINGS / STATE 老引用失效；本轮按
  符号名重定位（完整对照表见 `docs/RULINGS.md`「2026-11-17 15:51」）。
- **假「不含」声明**：RULINGS 10:25 / 10:31 写的「src/test 不含这两词，不动」
  是当时没实测的错话，已就地改正并指向本节。

核对通过：15 Todo 与 R.5 清单吻合；无 actor/scheduler/poll（R33）；`timestamp`
全是 `Timestamp`（R27）；`sourcebar_list` 零出现是 10:16 的有意延迟（等真实
消费方，R26/R32），不是漂移。全文见 `docs/RULINGS.md`「2026-11-17 15:51」。

**下面 10:16 及更早各节是历史，当前答案以本节为准。**

## 2026-11-17 10:16 (历史 — 当前状态见上节；含 10:25 / 10:27 / 10:31)

- **owner 10:31 逐字裁定（用法，最 sharp 的一条）**：*"all those sentences
  include 'buffer' or 'replay' as if they are design, are AI's own sayings,
  not mine. Unless as when I quote their words for correcting them, I have
  never used such stupid words."* ⇒ 这两词一旦出现在「像设计」的句子里，
  那句话就是 AI 的说法；**唯一合法出场是引用它们加以纠正**。`DEVELOPER_GUIDE.md`
  已据此清理：设计位置全改 owner 的词，glib 代码字面里的旧名显式标注否决；
  顶部加术语守卫。全文见 `docs/RULINGS.md`「2026-11-17 10:31」。
- **owner 10:25 逐字裁定（归属 + 本体）**：*"all `buffer` and `replay`, no
  matter where you see them, must not be my words. Since this is a pure stream
  system, there will never be such stupid things"* ⇒ `buffer` / `replay`
  **永不是 owner 的词**（不许写成他的理由/设计/待办；glib 旧文档贴的
  `[user ...]` 标签他现予否认），且 glibe 作为 pure stream **本体上没有**
  这类累积/重放之物。全文见 `docs/RULINGS.md`「2026-11-17 10:25」。
- **owner 逐字裁定（10:16）**：*"sourcebar_list is legal, sourcebar_buffer is
  illegal, we don't need any buffer here. sourcebar_list is only for later
  exporting (saving for potential offline use)"*。待裁决第 1 项
  （`sourcebar_buffer` 导出路径要不要在 glibe 存在）**关闭**：非法、
  不引入、不需要任何 buffer。`sourcebar_list` 合法但身份单一 —— 只是
  之后导出用的数据，不是 stream 的一部分、不参与 computation。
- **owner 10:19 追问「where when and how they use sourcebar_buffer in glib
  or glibe? why?」—— 逐文件实测回答**：glib 真的有并在用 —— 字段
  `glib/src/glib/timeframe.gleam:149`、出生 `:169`、每根 sourcebar_gate 累加
  `:235-239`、getter `:309-311`、`sourcebar_export.gleam:41-46` 的
  `[bar, ..buffer]`、退出一次 reverse 写 `trading/export.gleam:21-25`、
  测试钉在 `timeframe_test.gleam:900/903/908/1040`。glib 旧文档当时记的
  why（`DESIGN.md:129-130` 的 offline replay、`glib/docs/RULINGS.md:684-694`
  的「fold 不在时到达的值要有人保管」）—— **这两处是 glib 文档的说法、
  不是 owner 的话**：owner 10:25 裁定 `buffer` / `replay` 永远不是他的词，
  pure stream 系统绝无此物（全文见 `docs/RULINGS.md`「2026-11-17 10:25」）。
  **glibe 里零出现**（`src/`/`test/` 全库 0 处），`timeframe.gleam:112-126`
  无该字段、`:27-32` 明写 "There is no SourceBar accumulator" —— 它从来
  只是决策区的标签。命名（owner 10:27 更正）：`sourcebar_list` **一直是 owner
  的词**，与 `databar_list` / `yin_branch_list` / `yang_branch_list` 平行；
  `sourcebar_buffer` 是 AI 改的蠢名字，他从未用过 —— 不存在「改回来」。
  `manual-strategy-carriage-2026-10-31.md:146` 的 *"the diagram also said
  `sourcebar_list`; the field is `sourcebar_buffer`"* 记的就是这次 AI 改名。
  全文见 `docs/RULINGS.md`「2026-11-17 10:16 / 10:25 / 10:27」三条。
- **落地**：`docs/PENDING_DECISIONS.md` 第 1 项整条删除，待裁决 2 → **1 项**
  （只剩 `webclient/`）；`DEVELOPER_GUIDE.md` §6.6 / §7(e) 改为裁定结论；
  HANDOFF 计数同步。`src/` / `test/` 不动 —— 导出格式已定 ETF，落码等真实
  离线导出消费方（R26/R32）。**下面 2026-11-16 及更早各节是历史，不是当前
  答案；本节才是。**

## 2026-11-16 03:09 (历史 — 当前状态见上节)

- **owner 逐字**（上一会话末，授权提交）：*"你可以提交你所说的知识中心
  里面的变动，很好的。"* ⇒ **已提交** `~/gits/gl-center` 的
  **`dc736df`**，5 files / 363 insertions(+) / 3 deletions(-)：
  `README.md`、`knowledge/SKILL.md`（M），`beam-doors-measured.md` /
  `beam-cross-platform-measured.md` / `externals.md`（A）。提交后工作树
  干净。该仓库**无 remote** ⇒ 只提交、无法 push。逐字与查证链见
  `docs/RULINGS.md`「2026-11-16 03:09」。
- **提交前的计数订正**：知识中心 `README.md` §2 原写
  `20 files / 2 new / fifteen references`；实测 `knowledge/` 21 文件、
  其中 3 份本轮新增，skill `references/` 16 个 ⇒ 改为
  `21 files / 3 new / sixteen references`，并把
  `beam-cross-platform-measured.md` 补进「same way」那句。
- **更正（我自己的错）**：上一轮答复称 `~/.workbuddy/skills/
  gl-center` 是「另一个独立 git 仓库、没提交那边」——是推断、
  未经实测、且是错的。实测 `git rev-parse --show-toplevel` 报
  *"fatal: not a git repository (or any of the parent directories):
  .git"*，三层候选 `.git` 全不存在 ⇒ **没有第二个仓库，也没有
  「一起提交 skill」这个动作**；skill 目录只是硬 `ln` 的消费者。
  历史注记里「带他人未提交改动」也不准确：提交前逐行核对 diff，
  改动全部只关于本会话新增的三份文件与索引条目。
- **硬链接提交后仍活**：`externals.md` inode `339942506` / links 3
  （知识中心 + skill refs + `tools_ib/glibe/docs/`），
  `beam-doors-measured.md` `340468671` / links 2，
  `beam-cross-platform-measured.md` `340471733` / links 2，
  `SKILL.md` `324709842` / links 2；`find -type l` 全空。
- **门禁复核（只读，`src/` / `test/` 一行未改）**：`format --check` /
  `test`（**16 passed**）/ `docs build` / `export package-interface`
  （**modules 15**）/ `build` 全 0；WAE **exit 1 / 196 warnings** =
  117 unused argument + 76 Todo + 2 unused private constructor +
  1 unreachable pattern，与 09:22 节逐项一致、**零漂移**（R48 清单）；
  核心镜像 `cmp` 0。`glibe` 工作树干净，`HEAD` = `origin/doc-tdd`
  = `b17dae4`。
- **范围**：只写文档与 memory，不新增 R 编号、不增减决策区（仍 3 项、
  不催、不预设推荐）、不改 `src/` / `test/` / `webclient/` /
  `gleam.toml` / `manifest.toml`。按 R19 ④ 逐条填 body 仍是下一批
  工作，**不替 owner 挑哪一个**。

## 2026-11-15 09:22 (历史状态)

- **owner 逐字**（三条，全文在 `docs/RULINGS.md`「2026-11-15 09:22」）：
  ① 经实测验证的 Gleam 语言感悟写入 `~/gits/gl-center`，或用
  **硬 `ln`**（*"注意我说的是硬，不是symbol link，this is unix family
  OS filesystem"*）连接过去；② *"你担心依赖BEAM的问题，不用担心，
  我就是打算靠BEAM吃饭的。你没看到我最近的项目都是gleam"*；
  ③ *"你可把exteranl.md ln 过来方便查阅"*。
- **语言知识落点（已落地）**：新建
  `~gits/gl-center/knowledge/beam-doors-measured.md`（编译实证、
  真实 exit code、未取证边界），`ln` 到 skill `references/`，同
  inode `340468671`、links 2；`ln -f` 把原本字节相同但 inode 不同的
  两份 `externals.md`（`339942506` / `339942149`）并为一名，再 `ln`
  到 `glibe/docs/externals.md`，三名同 inode `339942506`、links 3；
  `find -type l` 全空（零 symlink）。`SKILL.md` 用 `open(..., "r+")`
  就地加索引条目，inode `324709842` / links 2 不变；知识中心
  `README.md` §2 的 shelf 计数与「`cmp` 分不出副本与链接」同步。
  该仓库**无 remote**且有他人未提交改动 ⇒ 只写、未提交、未 push。
- **更正（我自己的错）**：此前「不改知识中心任何文件」是 AI 自设
  边界，不是 owner 裁定；把「BEAM 专有、不可跨生态读、不可移植」
  写成格式选项的**代价**也不成立 —— 靠 BEAM 吃饭，BEAM 是方向。
  `docs/PENDING_DECISIONS.md` 第 3 项 A / C 与 `DEVELOPER_GUIDE.md`
  §6.6 已改成性质陈述；08:44–08:58 历史注记原文不改写；**格式
  仍待探讨**，不因此选 ETF、不因此禁 JSON，选项平列（08:27）、
  决策区不增不减（仍 3 项）。
- **改动（只写文档与链接）**：`docs/RULINGS.md` 追加 09:22；
  本文件新增本节；`DEVELOPER_GUIDE.md` §6.6 / §10 / §11、
  `README.md`、`docs/PENDING_DECISIONS.md`、`docs/HANDOFF.md`、
  两份 memory 同步；`glibe/docs/externals.md` 是硬 `ln` 的查阅
  入口，不是新写规格（08:16 禁手写目标源码仍管 glibe）。
  `src/` / `test/` / `webclient/` / `gleam.toml` / `manifest.toml`
  一行未改，不新增 R 编号、不新增 guard sh。
- 门禁：`format --check` / `check` / `test`（16 passed）/ `docs` /
  `package-interface`（modules 15）/ `build` 全 0；WAE exit 1、
  196 warnings（R48 固定清单，未变）；核心镜像 `cmp` 0。

## 2026-11-15 09:09 (历史状态)

- **owner 逐字**（全文在 `docs/RULINGS.md`「2026-11-15 09:09」）：
  *"BEAM里面有的东西好像都不用另外做什么，直接可用，gleam语言和erlang
  elixir都是BEAM的门，归元无二路，方便有多门，gleam是最方便的那扇门。"*
  ⇒ 能力已在 VM 里，取用不另造桥接层 / codec / 手写目标源码；
  **不是新增机制**，不推翻 R31 / R33，不改 08:16「禁手写 erl」。
- **编译实证**（`/tmp/glibe_beam_door_probe`，真实 exit 0）：
  ① 零依赖（`manifest` 包数 0）、零手写 `.erl`，四行 `@external`
  到 `erlang:*` / `lists:reverse` 全部可用，两个变体 ETF 往返
  各 `True`；产物只有 `.beam` 与生成的 `@@main.erl` runner stub。
  ② 本机 Elixir 1.20.4 / OTP 29；同一个 `erl` 会话里 `lists` 与
  `'Elixir.String'` 同为 `{module, …}`，`upcase(<<"beam">>)` →
  `<<"BEAM">>`（Erlang 字符串字面量是 list，须传 binary）。
  ③ `gleam run -m elixir_door` 用一行
  `@external(erlang, "Elixir.String", "upcase")` 打印 `"BEAM"`，
  编译目标仍是 `erlang`；Elixir 库只多一个 `ERL_LIBS` code path，
  OTP 内置 BIF 连这一步都不用。`monotonic_time()` 本次实测为
  `-576460751688905208`（我原先 `>0` 的假设不成立，只记测量值）。
- **语言知识落点**：`~gits/gl-center/knowledge/externals.md`
  §2 / §4 / §5 与 core §9 已逐字同向；按 08:30 **不写进全局
  Memory**。本轮另把项目 `.workbuddy/memory/MEMORY.md` 压缩成
  索引（逐字仍只在 `docs/RULINGS.md` 与当日日志），历史日志未删。
- **改动（只写文档）**：RULINGS 追加 09:09；本文件新增本节；
  `DEVELOPER_GUIDE.md` §6.6 / §10 / §11、`README.md`、
  `docs/HANDOFF.md`、两份 memory 同步。`src/` / `test/` /
  `webclient/` / `gleam.toml` / `manifest.toml` 一行未改，探针全在
  `/tmp`，不新增 R 编号、不新增 guard sh、决策区不增不减。
- 门禁：`format --check` / `check` / `test`（16 passed）/ `docs` /
  `package-interface`（modules 15）/ `build` 全 0；WAE exit 1、
  196 warnings（R48 固定清单，未变）；核心镜像 `cmp` 0。

## 2026-11-15 08:58 (历史状态)

- **owner 四段逐字**（全文在 `docs/RULINGS.md`
  「2026-11-15 08:44–08:58」）：08:44 要求**探讨**导出格式
  （json / csv / 二进制）与读取方法（是否必须按时间顺序存储）；
  08:49 *"gleam add 所有BEAM 也就是hex.pm package 并且直接通过
  `@external` 使用？不知道Gleam世界如此简单？"*；08:55
  *"输出json是一种最懒的做法 …… 或许hex有合适gleam的原生数据库
  都不一定的"*；08:58 *"倒序资料肯定不影响消费呀 …… 旧数据放前面？
  那不是prepend是什么"*。
- **认错（本轮）**：本轮开头确按 R19 全文加载 `gleam-core.md`
  （379 行），镜像 `cmp` exit 0；但**加载了却没照着做** —— 第一版
  探针手写了 `int_to_string` / `digits` / `join_with` /
  `bool_to_string` 和定长位数组 codec，而 `gleam_stdlib` 早在
  `gleam.toml:6`。违反 core §8 / §12 与 owner 先前的
  「gleam add 去加上你却少的东西，不要绕圈子替换」。探针已重写为
  只用 stdlib + 一行 `@external`，下方数字全部来自重写后的产物。
  另把 JSON 当唯一格式、没去 hex 查方案，也是 08:55 批评的「懒」。
- **Q2 已由 owner 裁定：导出文件不必按时间顺序存储。**
  编译实测（`/tmp/glibe_format_probe/src/read_order.gleam` exit 0）：
  newest-first 文件逐根读 + `[record, ..acc]` → `10,20,30`，
  `list.first` 是最旧那根；全程零 `reverse` / `append` / `length`。
  按 key 存取的 `dets` / `mnesia` / `sqlight` 里连「顺序」属性都没有
  （DETS 乱序插 3 根、按 timestamp 查找全命中、变体 tag 保真）。
- **Q1 格式＝探讨中，不裁定**，选项平列、不预设推荐、不催，按
  08:27 约定只写进那一份单独文档（决策区 **2 → 3 项**，第 3 项
  依赖第 1 项；若第 1 项选「不引入」，格式问题自动消失）。
- **查证（实测，非推测）**：`glibe/src` 零序列化零文件 IO，
  `Timeframe:106-120` 无 `sourcebar_buffer` / `export_flush`；
  `SourceBar` 九变体、grade 在变体里（`api/sourcebar.gleam:43`），
  `Timestamp` 是 `pub opaque` 纳秒值（`gleam_time/timestamp.gleam:100`）。
  glib 的 positional JSON array 必须整份 parse，`sourcebar.gleam:524-535`
  逐字 *"The variant is not spelled — the reader is told the interval"*，
  `sourcebar_export.gleam:151-176` 有**三代格式兼容兜底**。
  hex 实读确有 Gleam 原生 `sqlight` / `marmot` / `parrot` / `gsv` /
  `tysv`、BEAM 侧 `khepri` / `esqlite` / `concord`、时序 `oban_met`；
  OTP 29 内置 `mnesia` / `dets` / `ets`（`code:ensure_loaded` 实测
  `{module,…}`，连 `gleam add` 都不用）。
- **编译探针**（Gleam 1.19.2 / OTP 29，`/tmp/glibe_format_probe`，
  真实 exit 0）：`@external(erlang, "erlang", "term_to_binary")` /
  `binary_to_term` 两行零 codec 往返，`ETF round-trip keeps grade +
  all six fields: True`（两个不同变体分别验过）；单根 JSON object
  **98** / ETF **73** bytes，10 根 JSON array **991** / JSON lines
  **989** / ETF 整表 **727**；`gleam add simplifile` →
  `Added filepath v1.1.2` / `Added simplifile v2.7.0`，
  `append_bits` 逐根写两根得 **145 bytes**（每根 73），无 buffer
  无 reverse。`term_to_binary/2` 选项与 `binary_to_term/2` 的
  `safe` 警告官方页三次抓取超时只返回页首 → **未取得逐字、不引用**。
- **改动（仍只写文档）**：`docs/RULINGS.md` 追加 08:44–08:58 注记；
  `DEVELOPER_GUIDE.md` 新增 §6.6、§6.1 与 §7(e) 加 08:58 订正、
  §10 / §11 同步；`README.md` 去掉「export on quit 也 reverse 一次」
  的过时例、加顺序裁定与 §6.6 指针；待裁决区新增第 3 项；
  本文件新增本节；`docs/HANDOFF.md` 指针、两份 memory 同步。
  `src/` / `test/` / `webclient/` / `gleam.toml` / `manifest.toml`
  一行未改，探针全在 `/tmp`，历史节原文不改写，不新增 R 编号、
  不新增 guard sh。
- 门禁：`format --check` / `check` / `test`（16 passed）/ `docs` /
  `package-interface`（modules 15）/ `build` 全 0；WAE exit 1、
  196 warnings（R48 固定清单，未变）；核心镜像 `cmp` 0。

## 2026-11-15 08:38 (历史状态)

- **owner 逐字**（全文 `docs/RULINGS.md`「2026-11-15 08:38」）：
  *"why should it be reversed before exporting? to answer this you have
  to answer no reason, since whether the data in disk is newest first or
  oldest first, it will never prevent a comsumer to use it. The key is
  how the comsumer will use it. … So how the comsumer is using the
  exported data today in glib? that is where to inspect."*
- **认错**：07:59 / 08:13 我答的是「能不能删掉 reverse 而不动别的」，
  并把 oldest-first 写成文件格式必要条件 —— 把**一个消费方的便利**
  写成了**数据的性质**。按 owner 的问法，答案是「没有理由」。历史
  注记原文不改写，更正写在 08:38 注记。
- **消费方实测**（全部 file:line 在 `docs/RULINGS.md` 08:38）：写侧
  三处（`trading/export.gleam:21-25` reverse；`census_import.gleam:119-127`
  与 `:171-184` 不 reverse）都产出 oldest-first，FFI `write_session`
  不重排 ⇒ reverse 只是让 newest-first buffer 追上另外两个写方。
  消费链是 `trading/ingest.gleam:124-147` `run_offline` →
  `sourcebar_export.read_payload:139-149` → `feed_all:75-81` 的
  `list.fold` **从头部一根一根喂** → `sourcebar_gate`；
  `timeframe.gleam:280-283` 读头判重、`:294-296` 按头算 `idx`，
  流**假定时间向前、不校验顺序**。`binance.gleam:198` 的
  `GLIB_SEED_FROM_FILE` 与 `census.gleam:212-213` 是同批文件的
  其余消费方；`test/sourcebar_export_test.gleam:122-150` 把
  oldest-first 钉成了契约。磁盘 `data/*.json` 抽样 10 个首尾递增。
- **结论**：这次 reverse 是为**一个消费方**做的边界投影，可等价地
  放读侧、也可随消费方形状改变而消失；按 stream 判据真正要问的是
  消费方本身 —— `run_offline` 重放整份历史，要的是整个历史而非
  那一根 `working_databar`。glibe 的 `Timeframe` 仍无
  `sourcebar_buffer` / `export_flush`，待裁决第 1 项收窄为「这条
  消费方路径要不要存在」。
- **改动（仍只写文档）**：`docs/RULINGS.md` 追加 08:38 注记；
  `DEVELOPER_GUIDE.md` §6.1 / §7(e) / §10 / §11；
  `docs/PENDING_DECISIONS.md` 第 1 项事实与选项重写；
  `docs/HANDOFF.md` 指针；当日日志与 `MEMORY.md` 同步。
  `src/` / `test/` / `webclient/` 一行未改，不新增 R 编号、
  不新增 guard sh，决策区仍 **2 项**。
- 门禁：`format --check` / `check` / `test`（16 passed）/ `docs` /
  `package-interface`（modules 15）/ `build` 全 0；WAE exit 1、
  196 warnings（R48 固定清单，未变）。

## 2026-11-15 08:27–08:30 (历史)

- **08:27 owner 逐字**（全文 `docs/RULINGS.md`「2026-11-15 08:27」）：
  *"你不可再使用这种提问方式，有决策问题写入 单独文档，我会去看。"*
  08:16 我用对话选项卡片问了 `webclient/` 收紧一事，**提问方式作废**；
  问题本身已在单独文档的「需要你决定」第 2 项，本轮**不重问、
  不重列、不催**。执行约定：决策问题只写进那一份单独文档；选项
  一律平列、不预设推荐（第 2 项 A 的「推荐理解」已删）；不催、
  不设时限、不把未答项当否决。决策区**仍为 2 项**：
  `sourcebar_buffer` 导出、`webclient/` 是否收紧，两项都未裁定。
- **08:28 owner 逐字纠正**（全文「2026-11-15 08:28」）：
  *"0 external 并不一定是好事 … exteranl is not equal to FFI, and is
  not based on handwritten erlang or elixir, while handwritten erlang
  and elixir by you are prohibited, external 是必须的正常的合理的
  gleam设计"*。**我 08:16 把「零 `@external`」列进「当前合规事实」
  是错的**：那只是骨架现状，不是目标、不是成绩；08:16 探针 2 里
  有问题的**是我手写的 `.erl` 文件**，不是 `@external` 属性。官方
  Externals guide 逐字 *"We recommend minimising use of externals,
  most projects won't use any at all"* 是用度建议与统计，不是
  「零才好」。需要运行时 API 时正常写 `@external(erlang, …)` 或
  `gleam add` 包；禁的只有 AI 手写 `.erl` / `.ex` / `.mjs` 进 `src/`。
- **08:30 owner 逐字**（全文「2026-11-15 08:30」）：*"如果没有找到
  关于FFI仅限于JS的原因，那么AI没记下来，他可能记录到workbuddy的
  全局Memory里面去了。很愚蠢的做法。"* 查证：FFI 限于 JS 的
  **理由找到了**，在 `~gits/gl-center/knowledge/externals.md:14-20`
  §2（BEAM 同 VM ⇒ external；JS 跨运行时 ⇒ FFI），skill 副本 `cmp`
  exit 0；但该文件在知识中心仓库是 **`??` 未跟踪**、`SKILL.md` 是
  `M`、仓库无 remote ⇒ **没进版本历史**。WorkBuddy 全局 Memory 里
  只有 R14/R15 一句摘要，没有这个理由。⇒ 语言知识的家是
  `~gits/gl-center`；本轮**不往全局 Memory 写语言知识**，也不
  擅自提交那个带别人未提交改动的仓库。
- **改动（仍只写文档）**：`docs/RULINGS.md` 追加 08:27 / 08:28 /
  08:30 三条注记；`README.md` 去掉「zero @external」成绩写法、写明
  external 是正常设计；`docs/HANDOFF.md` §1 指针 / §5；
  待裁决区头部记方法约定、去推荐标注、事实行标「现状非目标」；
  `DEVELOPER_GUIDE.md` §10 / §11；本文件；项目 memory 同步。
  `src/` / `test/` / `webclient/` 一行未改，08:16 及更早原文
  不改写，不新增 R 编号、不新增 guard sh。
- 门禁：`format --check` / `check` / `test`（16 passed）/ `docs` /
  `package-interface`（modules 15）/ `build` 全 0；WAE exit 1、
  196 warnings（R48 固定清单，未变）。

## 2026-11-15 08:16 (历史状态)

- **owner 逐字**（全文与实证在 `docs/RULINGS.md`「2026-11-15 08:16」）：
  *"注意经过对比和实证，我已经转向了glibe这个拒绝JS target的项目，
  mjs也是祸根之一，AI不会自我约束，所以要换成erlang target，并且
  禁止手写erl"*。这是对 07:59 审计给出的理由与铁律，不是新编号，
  不改写 R14–R18 及更早注记的历史原文。
- **三个探针实测**（`/tmp/glibe_target_probe`，Gleam 1.19.2，
  `target = "erlang"`，逐条报真实退出码）：
  ① JS-only `@external(javascript, "./foreign.mjs", "now")` →
  `gleam build` **exit 1**、`error: Unsupported target`（没有 Erlang
  实现就不能编译）；② `src/hand_written.erl` 配
  `@external(erlang, "hand_written", "go")` → **exit 0**，
  `hand_written.beam` 被产出（**编译器不拦手写 erl**）；
  ③ 孤立 `src/foreign.mjs` → **exit 0**，只复制进
  `_gleam_artefacts/`，无 JS 运行时产物。⇒「禁止手写 erl」是
  erlang target 之外必需的第二半，且这一半**编译绿不等于合规**。
- **glibe 当前合规事实**：`gleam.toml:3` 是 `target = "erlang"`，
  全文件无 `[javascript]` 节；`src/` = 15 个 `.gleam`、零个非
  `.gleam` 文件、零 `@external`；`build/dev/erlang/glibe/` 唯一的
  `.erl` 是 `glibe@@main.erl` runner stub，`find build -name '*.erl'`
  共 196 个（`80 dev` + `116 packages`），其余全属 `build/packages/`
  下的 hex 依赖源码。`webclient/` 仍是 R18 的独立 JS-target 包，
  1 个 `.gleam`、生成 `.mjs`、零手写 JS。
- **一处未擅动**：`webclient/gleam.toml:8` 与
  `webclient/src/webclient.gleam:20` 还留着 R16 / R18 的手写
  `.mjs` 兜底许可，形状正是「AI 自我约束」。owner 这句话没有点名
  `webclient/`，故不删、不改写、不宣布作废；是否收紧记入待裁决区。
- **决策区 1 项 → 2 项**：新增「拒绝 JS target 是否一并收紧
  `webclient/`」；原 `sourcebar_buffer` 导出一项原样保留、不催。
- **改动（仍只写文档）**：`docs/RULINGS.md` 追加 08:16 注记；
  `README.md` 新增 target 小节；`docs/HANDOFF.md` §1 指针 / §5
  「不要做」同步；待裁决区新增第 2 项；
  `DEVELOPER_GUIDE.md` §10 门禁复核时间、§11 边界；本文件新增本节；
  当日日志与 `MEMORY.md` 同步。`src/` / `test/` / `webclient/`
  一行未改，历史节原文不改写。
- 门禁：`src/` / `test/` 未改，复核结果与 07:42 / 07:59 / 08:13
  一致（`format --check` / `check` / `test` / `docs` /
  `package-interface` / `build` 全 0；`test` 16 passed；
  `modules: 15`；WAE exit 1、196 warnings 为 R48 固定清单）。

## 2026-11-15 08:13 (历史状态)

- **把 07:59 的两问交给 owner 后收到答复**（逐字与论证在
  `docs/RULINGS.md`「2026-11-15 08:13」）：
  - `sourcebar_buffer` 导出 → **「一会儿讨论这个问题」**：保持待裁决，
    07:59 的技术事实与四个选项原样不动、不预设、不催。
  - plushie 选型 → **「那个里面的绘图是手搓的，AI声称可以单bar更新，
    确实最初版本是做到的，如果你发现目前不是，那是他后来搞错了，
    不是不可以改正」**。
- **07:59 的 B.5 判断已修正**：我原来把「当前实现不满足第一条门槛」
  当成选库结论，落点错了。绘图是手搓的，判据问的不是库的能力上限，
  而是我们自己的实现有没有守住「只吃 head 那一根」；能力 owner 已
  确认最初版本做到过。`src/try_plushie.gleam:401-403` `subscribe()`
  返回 `[]`、`src/fusion_view.gleam:231-237` `window()` 每次 `view`
  整窗 `length`+`drop`+`take`+`reverse`，是**后来改错的实现回归、
  可以改正**，不是「不能用他」的证据。⇒ **不判当前不可用、不排除
  plushie、不转向别的库**。同向的 owner 逐字见
  `try_plushie/plushie-architecture.md:1463`。
- **两条查证边界如实保留**：① 本次 `gleam test` 在 `try_plushie`
  **exit 1**（`src/explore.gleam:158` 用了 stdlib 不存在的
  `list.range`），故 `insert=1 / 0 update_props` 是**测试源码断言、
  不是本次实测**；② `try_plushie` 仓库 `git log` 返回
  *"does not have any commits yet"*，**「最初版本做到」无法从版本
  历史复核**，以 owner 逐字为准，不写成我实测过。本轮未改该项目源码。
- **决策区 2 项 → 1 项**：plushie 那条整条删除、结论进 RULINGS；
  只剩 `sourcebar_buffer` 导出。
- **改动（仍只写文档，`src/` / `test/` 一行未改）**：
  `docs/RULINGS.md` 追加 08:13 注记；`DEVELOPER_GUIDE.md` §6.5
  结论段与 §11 边界改写；`README.md` 把「does not qualify」改成
  「fixable regression」并归位 owner 逐字；`docs/PENDING_DECISIONS.md`
  删第 2 项、标题改「当前 1 项」；本文件新增本节；
  当日日志与 `MEMORY.md` 同步。07:59 及更早的历史节原文不改写。
- 门禁：`src/` / `test/` 未改，复核结果与 07:42 / 07:59 一致
  （`format --check` / `check` / `test` / `docs` / `package-interface`
  / `build` 全 0；`test` 16 passed；`modules: 15`；
  WAE exit 1、196 warnings 为 R48 固定清单）。

## 2026-11-15 07:59 (历史状态)

- **本轮仍只写文档，`src/` / `test/` 一行未改**：owner 回答了自己
  07:42 的问题 —— 关键技术是 **stream 模式**，*"纵有万千条k线，系统
  里面其实只有一根在工作，那就是 working_databar, you almost always
  only need that one databar"*；绘图软件的**第一条判据**是能否单根 bar
  更新 chart，*"如果不能，那么我们的系统不能用他"*；并要求对 glib 的
  每处 `reverse` 追问 *"Was glib doing properly? You have to ask."*
  逐字全文与全部查证链在 `docs/RULINGS.md`「2026-11-15 07:59」。
  **本轮不宣布 glib 全对，也不宣布它错。**
- **07:42 那句结论被限定**：「7 处 `list.reverse` 无一处挂每根 bar」
  只是对 `*.gleam` 的计数陈述；另检出 **2 处 JS FFI 的 `.reverse()`**
  挂在高频路径上 —— `glib/binance_trading_ffi.mjs:36-38/81`
  （`apply_bar` 在 `:170/:227/:282` 触发 ⇒ 每根 bar 整表 reverse）、
  `glib/paper_trading_ffi.mjs:273`（`:188` 的 poll 循环 ⇒ 每次 poll
  整表 reverse，无新 bar 也翻）。`DEVELOPER_GUIDE.md` §6.1 已加
  07:59 订正块，§5 / §6.3 加了「这是应有形状，不是全部实测」的限定。
- **`sourcebar_list` 导出（owner 点名）**：`glib/sourcebar.gleam:534-535`
  `json.array` 与 `:515-518` `decode.list` 都保序，
  `glib/sourcebar_export.gleam:145` 读回按文件顺序逐根喂同一条流、
  `:26-27` 要求 oldest-first ⇒ **直接删 reverse 会倒着喂流**，挪到读侧
  只是把同一次 O(n) 换边。Gleam `List` 只能 O(1) 读头 / prepend，
  newest-first 链表生成 oldest-first 数组必然要一次 O(n) 反向遍历。
  要真正省掉只能不攒 buffer（每根顺手写一行）或不要这条导出。
  `src/glibe/timeframe.gleam:106-120` **没有** `sourcebar_buffer`
  字段、也没有 `export_flush`，这条路在 glibe 尚未存在。
- **`try_plushie` 判据**：框架机制**支持**单根更新
  （`test/try_plushie_test.gleam:394-423` 断言稳定几何 +
  稳定 id 时 `insert=1 / remove=1 / update_props=0`）；但当前 app
  `src/try_plushie.gleam:401-403` `subscribe()` 返回 `[]`（无归档
  事件源），`src/fusion_view.gleam:231-237` `window()` 每次 `view`
  都 `list.length` + `drop` + `take` + `list.reverse` 一个 160 根窗口
  —— **绘图输入仍是整窗 list，不是 head 那一根** ⇒ 按 owner 判据
  **当前不满足第一条门槛**。本次在 `try_plushie` 跑 `gleam test`
  **exit 1**（`src/explore.gleam:158` 用了 stdlib 不存在的
  `list.range`），故那组数字是**测试源码断言，不是本次实测**；
  本轮未改该项目任何源码。
- **逐处提问表**：`DEVELOPER_GUIDE.md` 新增 §6.5（stream 判据与绘图
  选型）、§7(e)（7 处 Gleam + 2 处 JS FFI，逐处「能不能不用
  reverse」的技术事实与待问点）；`README.md` 把「Each output
  boundary reverses its list once」改成「应有的形状」并加 07:59
  判据段；`docs/HANDOFF.md` §5 顺带修掉「不要 push（owner 没让）」
  这条与 2026-11-14 裁定冲突的假约定。
- **决策区由 0 项变 2 项**（owner 明说 *"You have to ask"*）：
  ① `sourcebar_buffer` 导出这条路 glibe 要不要存在（A 不引入 /
  B 改成 stream 写 / C 照 glib 抄 / D 先不定）；② plushie 是否
  记为「当前不可用」（A 判不可用 / B 机制算通过 / C 不再候选）。
  其余各处只记事实与提问，不预设结论。
- 本轮未新增 R 编号；`src/` / `test/` 一行未改，门禁数字沿用
  07:42 复核结果（16 passed / WAE 196 warnings / modules 15）。
  07:42 及更早的注记、append-only 日志原文均未改写。

## 2026-11-15 07:42 (历史状态)

- **本轮仍只写文档，`src/` / `test/` 一行未改**：回答 owner 07:42 的问题
  「倒叙 List 怎样画图、`reverse` 是不是低效」。结论是问句里那个
  **第二个关键措施 = 输出侧投影 + 单条增量流**：引擎只保存倒序那一份，
  顺序是它在输出边界的一次投影，之后每根 bar 只发一根、输出端只做
  O(1) 追加。owner 写的是 `revert`，官方函数名是 `list.reverse`；按
  「动词跟 function 走」，文档只用 `reverse`。
- **查证（glib 代码，非 glib `docs/`）**：`list.reverse` 全库 **7 处**
  （`trading/ingest.gleam:164` 页面初始绘制、`trading/export.gleam:24`
  退出导出、`trading/live.gleam:130` 有界窗口、`census.gleam:172/213/363`
  报告、`execution/risk_manager.gleam:358` 固定条数结果），**无一处挂在
  每根 bar 的 `databar_processing` 路径上**。实时链路：
  `timeframe.gleam:448` → `web/server.gleam:57/62`（只取
  `working_databar` 一根）→ `:110`/`server_ffi.mjs:429` SSE 发一根 →
  `priv/index.html:768` `appendBar` → `:691-705` 每条 series 一次
  `series.update`。初始绘制 `priv/index.html:736-737` 也是
  `bars.forEach(appendBar)`，前端 `:644` 明写 *"No `setData` anywhere"*；
  `server_ffi.mjs:20` *"not a second source of bars"*——顺序数据没有第二份。
- **效率算术**：若按 oldest-first 存，每根写入 `list.append`、取上一根
  `list.last`、保图表顺序 reverse，各 O(n)，N 根累计 **O(N²)**；现在是
  prepend / 读头 / 广播一根各 O(1)，N 根 **O(N)** + 初始绘制 / 导出各
  一次 O(N)。reverse 确是 O(n)（官方逐字），但它挂在**「人打开一次页面 /
  退出一次导出」**的频率上，不在**「数据到达 N 次」**的频率上。
- **与既有裁定的关系（不是新裁定）**：R30「标准层与显示层分开 … 显示层
  是它的一个投影 … 不得为了显示把标准类型改回日期字符串」的同构应用
  ——不得为了画图把存储改回顺序；R20 `dashboard = VIEW`、R33 一条流 /
  纯值重算、R38 流没有倒带共同保证新 bar 天然按时间到达、输出端只管
  追加。`DEVELOPER_GUIDE.md` 新增 **§6**，原 §6–§10 顺延为 §7–§11，
  §7(b) 从「例外」改述为「§6 措施在文件边界的形态」；`README.md` 加
  *The chart is not drawn backwards* 一段。
- owner 逐字、7 处 reverse 的逐条查证、6 步实时链路见
  `docs/RULINGS.md`「2026-11-15 07:42」执行注记；**不新增 R 编号、
  不新增待裁决项**。§6 新增的 20 条 `file:line` 按路径约定全部解析成功
  并抽查内容吻合。历史节、append-only 日志原文不改写。
- 决策区仍 **0 项**；未定只剩 `Symbol` 变体归属。WAE 那 76 条 `Todo`
  仍是下一批按 R19 逐条填的清单。

## 2026-11-15 07:31 (历史状态)

- **本轮只写面向开发者的文档，`src/` / `test/` 一行未改**：新建
  **`DEVELOPER_GUIDE.md`**（根，10 节），改写 `README.md`，
  `docs/HANDOFF.md` 顶部加一行导航。owner 逐字全文、官方 stdlib
  引文、glib 代码查证与分类表见 `docs/RULINGS.md`「2026-11-15
  07:31」执行注记。非新裁定，不新增编号 / 待裁决项。
- **要叙述的是既有设计，不是新设计**：Gleam `List` 是单向链表，
  prepend / 读头 O(1)，`length` / `last` / `append` / `reverse` 官方
  逐字均为 linear time（hexdocs `gleam_stdlib` v1.0.5 `gleam/list`，
  本轮 WebFetch）。随流增长的历史 List 一律**倒叙归档**、成员获取
  一律读头；`DataBar` 自带 `idx` 而 `SourceBar` 没有，因为位置只在
  `sourcebar.to_databar(sourcebar, idx)` 这个系统边界上赋，那个
  `Int` 既是 `bars_listed` 的结果也是下一根的 `idx`。有了 `idx`，
  长度、跨度、窗口边界全变成整数相减，不再遍历。
- **「同理类推」已核实**：`databar_list`、`sourcebar_buffer`、
  `signif_*_leaf_list`、`yin/yang_branch_list` 在 glib 里**全部**
  prepend + 头部读取（file:line 见 RULINGS / GUIDE §4）。三类例外
  按 owner 判据分类：有界窗口（`list.split` / `list.take`）、输出侧
  **一次性** `list.reverse`、非数据类小 list（execution / view 层，
  其中 `last_trade_times` 配 `list.find` 更像该用 type / Dict）。
  `timeframe.gleam:461` / `:469` 的 `list.length` 在开发期
  at-home test 里，不是生产路径。owner 明说不知道 glib AI 是否
  100% 照设计实现，故只分类、不宣布 glib 全对。
- **GUIDE 的核心是「不能按名字猜」**：`bars_listed` 不 count、
  `last_bar` 读头、`exited_branch` 不 find；并附骨架 `todo` 对照表，
  把每个待填 body 与 glib 的实测实现对齐。另有一节写文档先导 TDD
  为何是根本措施（`///` 是规格、`package-interface.json` 是编译器
  自己的反漂移检查；旧 todo 写 "count the settled bars" 就会把后来
  的人带去 `list.length`）。
- **README 两处假话已修**：`Every function body is todo` →
  `Most … todo`；「设计不在 prose documents 里」改成「规格是代码内
  `////` / `///`，GUIDE 是导航、不是第二份规格」。
- 文中 37 条 `file:line` 引用全部解析成功、抽查内容吻合；Gleam
  片段只取自已编译的 `src/glibe/timeframe.gleam:191` 与 glib 实现。
- 决策区仍 **0 项**；未定只剩 `Symbol` 变体归属。门禁数字与
  07:12 相同（`16 passed` / WAE `196 = 76 Todo + 117 unused arg +
  1 unreachable + 2 unused private ctor`），本轮复核后确认。

## 2026-11-15 07:12 (历史状态)

- **本轮落了两件 owner 裁定，不是再一轮命名类推**：
  ① `bars_listed` **真填了 body**（doc-tdd 第二个实现）；
  ② `symbol.symbol_to_string` → **`symbol.to_string`**。
  逐字全文、glib 代码查证、落实表见 `docs/RULINGS.md`
  「2026-11-15 07:04–07:12」执行注记。
- **`bars_listed` 是函数，不是计数**：`pub fn bars_listed(databar_list:
  List(DataBar)) -> Int`。owner 的 in-code comment 逐字保留在
  `databar.gleam` 的 `idx` 文档末尾；实现为
  `case databar_list { [] -> 0  [newest, ..] -> newest.idx + 1 }`——
  取链表头 O(1)，不 import `gleam/list`，不调 `list.length`。
  owner：*"if you are to count the elements in a gleam list, gleam docs
  tell you that will be very ineffecient action. list is not an array"*，
  且 *"list倒叙归档是我特别设计的，针对gleam list的设计特点"*。
  glib 代码佐证：`timeframe.gleam:827` 读头 + `idx+1`、`:848`
  prepend、`:99` 明写 "O(1) on a cons list"、`:280` / `:602`
  `list.first`；`branch.gleam:271` 也只读头；`leaf.gleam:113`
  CMA 递推 O(1)。
- **「凡遇到此类 list 相关的函数，以及成员的获取」已全面类推**：
  `working_databar_archived` todo 的 `appended` → `prepended to the HEAD`；
  `branch.exited_branch` 文档补「Never `list.find`」、todo 改「读 HEAD」；
  `branch_size` / `leaf_size` todo 改 `idx arithmetic … never walk`；
  `leaf.cma_recurrence` / `leaf_cma` 明写 O(1) 头读取；
  `databar.idx` 与 test 文档不再写「counts」。
- **`symbol.to_string`**：官方 `x_to_y` 惯例规定 module 名与 type 名
  相同时省略前缀；owner 明说先前那条 in-code review 是
  *"I haven't noticed the module file name"*。`<**human: …**>` 原文
  逐字保留在代码里（与 `interval.gleam` 未采纳的 review 同一处置），
  但不再当规格；`//// R19 status` 与 test 绑定同步。
  `package-interface.json` 实测 `glibe/api/symbol` functions =
  `string_to_symbol` / `to_string`。
- **RED → GREEN**：`bars_listed_reads_head_idx_test` 用 `idx: 41` 的头
  bar + 更旧的一根，断言 **42 而非 List 长度 2**、空表 **0**；
  RED `15 passed, 1 failures`（`todo timeframe.gleam:192`）→
  GREEN `16 passed, no failures`。断言特意让 `list.length` 必红。
- **R19 status 同步**：`timeframe.gleam` 与 `test/glibe_test.gleam`
  两处自称「全是 todo」「一个断言」已改为实况。
- 门禁：`format --check` 0 · `check` 0 · `test` 0（16 passed）·
  `docs build` 0 · `export package-interface` 0 · `build` 0；
  **`build --warnings-as-errors` exit 1**：196 warnings = 76 `Todo` +
  117 `Unused function argument` + 1 `Unreachable pattern` +
  2 `Unused private constructor`。上一轮 198 = 77 / 118 / 1 / 2，
  差值恰好是填掉的 1 个 body 与其参数 → 零静音、零新增 TODO（R48）。
  `package-interface.json`：`modules: 15`，`to_string` 与
  `bars_listed` 的 documentation 完整、无 `//` 截断。
- 决策区 **0 项**。**未定**：只剩 `Symbol` 变体归属（Shape A / B
  编译比较见 `.workbuddy/memory/2026-11-15.md`）。
  `trading/signal.from_string` / `api/interval.from_string` owner 未点名、
  不属本轮问题，不动、不列待裁决项。
- 普通 fast-forward push 照 owner 2026-11-14 逐字直接做；任何 force
  类操作先问。

## 2026-11-15 06:56 (历史状态)

- **本轮是命名类推，不是填 body**：`src/` 仍 15 个模块
  （`package-interface.json` 实测 `modules: 15`），函数体仍多为
  `todo`。唯一新增测试是 `sourcebar_closed_shape_test`（shape test，
  不触发 todo）：`gleam test` **15 passed, no failures**（14 → 15），
  `gleam build` 0。
- **`interval.bucket_ends` → `interval.sourcebar_closed`**：owner
  2026-11-15 逐字原则「不要用没有Type定义的名字去替换有Type的名字」、
  「对于一个kline或者sourcebar来说，完成了就是close了」、
  「nouns and verbs … go after types and functions」。owner 在
  `interval.gleam` 留的 `bar_close(s/closed)` 建议连同官方
  conventions 查证一起处理：官方页无 Bool / 时态规定，且 `bar` 同样
  无 Type 支撑，故取 `sourcebar_closed`。逐字全文、判据、落实表见
  `docs/RULINGS.md` 2026-11-15 执行注记。
- **全面类推覆盖**：`api/interval`、`api/sourcebar`、`databar`、
  `timeframe`、`instrument`、`ib/sourcebar`、`binance/kline`、
  `test/glibe_test`。`bucket` / `bar` / `instant` / `finished` /
  `unclosed` → `SourceBar` / `sourcebar` / `Timestamp` / `open_time`
  （provider 字段名）/ `closed` / `has not closed`。
  **保护不动**：`working_databar_archived`（owner 逐字，与 `SourceBar`
  的 close 是两件事）、`open` / `close` 字段、`start_bar` / `end_bar`
  等 owner 逐字字段名、provider 原生 `open_time` / `wap` / `count`、
  `latest close`。`latest_price` 在 Binance / IB bars 中不存在，不引入。
- **编译器实测**：`let assert Ok(sourcebar)` 与同作用域
  `sourcebar.SourceBarOneMinute(..)` 共存无遮蔽错误；`open_time:`
  shorthand 合法；`timestamp: open_time` 的 provider 出口映射合法。
- **历史文档里的 `bucket_ends` 不改原文**（本文档历史节、R29 原裁定、
  旧 `.planning` 阶段计划、append-only 日志）：只加 dated 注记
  （`05-01-PLAN.md` §8 / `docs/RULINGS.md`），当前状态另写本节。
- 门禁：`format --check src test` 0 · `check` 0 · `test` 0（15 passed）·
  `docs build` 0 · `export package-interface` 0 · `build` 0；
  **`build --warnings-as-errors` exit 1**：198 warnings =
  77 `Todo` + 118 `Unused function argument` + 1 `Unreachable pattern`
  + 2 `Unused private constructor`，与 11-15 日志的 198 / 77 **逐条相同**
  → 零静音、零新增 TODO（R48）。`package-interface.json` 的
  `glibe/api/interval` functions = `from_string` / `sourcebar_closed` /
  `to_string`，模块文档 41 行完整、无 `//` 截断。
- 决策区 **0 项**。**未定**：`Symbol` 变体归属、`symbol_to_string` 与
  官方 `x_to_y` 惯例的冲突（两者需 owner 一句话，不擅自选）。
  `trading/signal.from_string` / `api/interval.from_string` owner 未点名，
  且不是本次「无 Type 支撑的名词」问题，本轮不动、不列为待裁决项。
- 普通 fast-forward push 照 owner 2026-11-14 逐字直接做；任何 force
  类操作先问。

> **⚠ 2026-11-15 07:12 更正**：本节是 06:56 当时的记录，不是当前答案。
> 上面「未定」里的 `symbol_to_string` 冲突已由 owner 裁定为
> `symbol.to_string`；`bars_listed` 也已填入真实 body（不再是 `todo`）。
> 本节其余原文不动；当前状态见本文档 2026-11-15 07:12 节。

## 2026-11-14 07:41 (历史状态)

- **`src/` = 15 个模块**（`gleam export package-interface` 实测
  `modules: 15`）；11-12 记录的「14 个」少了 `ib/sourcebar.gleam`。
- **「仍留白」清单已失效**：11-12 的 5 项里 4 项早已落进骨架 ——
  `DataBar`（`databar.gleam:60-`）、`YinLeaf` / `YangLeaf` 3 字段、
  `YinBranch` / `YangBranch` 4+ 字段、`BinanceKline` 12 字段、
  `SourceBarRejectionUnqualified`。只有 `Account` 仍是
  `account.gleam:27-29` 的零字段占位，那是 R26 / R32 等真实消费方的
  **刻意决定**，不是待 owner 给的词。下一段「仍留白」是历史记录。
- **Kline 线格式不是设计留白**：Binance 官方 `GET /api/v3/klines`
  响应 12 字段（Open time / Open / High / Low / Close / Volume / Close
  time / Quote asset volume / Number of trades / Taker buy base asset
  volume / Taker buy quote asset volume / Ignore）与
  `binance/kline.gleam:103-116` **逐项对应、顺序一致**。线格式
  integer-ms → `Timestamp`（R27）、string 数字 → `Float`、
  `Number of trades` → `Int`、`Ignore` → `String`。照抄，不设计。
  R28「provider 原生形状各自保留」。
- **R19 第一个 body 已填**：`kline.to_sourcebar`。RED `11 passed /
  1 failure`（崩在 `kline.gleam:242` 的 todo）→ GREEN
  `12 passed, no failures`。编译器实测：构造子作为一等函数时**不接受
  labelled argument**，故 9 个 arm 各自带 label 构造。`volume: Float →
  Int` 在 provider 出口以 `float.truncate` 落地（R28：转换只发生在
  出口）；`open_time` 已是 `Timestamp`，不再折 epoch。
- 门禁：`check` 0 · `test` 0（12 passed）· `format --check src test` 0 ·
  `docs build` 0 · `export package-interface` 0；
  **`build --warnings-as-errors` 仍 exit 1**（192 warnings，
  `Todo found` 70 → **69**，零静音）。这是逐条待实现清单，不是成绩单（R48）。
- 决策区 **0 项**。**2026-11-14 已普通 push**（fast-forward，无任何
  force 参数）：`fb0082a..757cf63`，本地 HEAD、远端
  `refs/heads/doc-tdd`、`origin/doc-tdd` 三者一致。下面 11-12 历史节
  那句「分支 `doc-tdd`，不 push」是**当时的状态，不是规则**；owner
  2026-11-14 逐字与查证见 `docs/RULINGS.md` 相应执行注记。

## 2026-11-12 (doc-tdd — 系统性重建；历史状态)

- **R50（owner 在 `desk.gleam` 留 12 条 review 评论后追加两轮追问）= 当前结构**：
  一个模块只读写它自己那一层**持有的** Dict；`desk.gleam` 233 → 56 行，
  只留 `Desk` + `get/put_broker`。新增 `id`（零 import 最底层模块）、
  `account`、`instrument`、`broker`；删 `timeframe_under` /
  `put_timeframe_under` / `LookupError` / **`config.gleam`**。
  **R42「Desk 上面不再有东西」也管模块，不只管 type**：唯一的一个
  `Desk` 不需要配置层去生产它。依赖单向：
  `id`/`account` → `instrument` → `broker` → `desk`，无环。
  逐字原话与实测见 `docs/RULINGS.md` R50、05-01-PLAN §5.5。
- **当前 `src/` = 14 个模块、零行实代码**；`test/` 9 个空 shape test。
  门禁：`check` 0 · `test` 0 · `format --check` 0 · `docs build` 0 ·
  `export package-interface` 0 · `build --warnings-as-errors` **故意红**
  （骨架阶段逐条待实现清单，详见下条 R48）。
- **分支 `doc-tdd`，不 push。** 旧 `src/` / `test/` / `scripts/` / `probes/`
  与补课笔记整体移入 `deprecated/2026-11-12-pre-doc-tdd/`（79 files）；
  它们只读，不是依据（R44 / R45）。旧红 / 绿数字不再衡量任何东西。
- **项目层没有 guard sh**，CI 也删掉了 `scripts/guards.sh --all`（R44）。
  项目层只保留 Gleam 编译器自己的命令；`package-interface.json` 是编译器
  的防漂移产物，不是脚本。行为纪律（及时提交）不靠脚本探测。
- **`gleam build --warnings-as-errors` 是固定门禁（R48），已写入 CI**；
  逐个查过 help，这个 flag **只在 `gleam build`**，`check` / `test` /
  `docs` / `format` 都没有，不能用 `gleam check` 顶替。核心卡片 §10/§13/§14
  早就写着它，此前 CI 未挂、本地未跑。当前骨架实跑 **exit 1**，末尾
  `error: 85 warnings generated.`（30 `Todo` + 52 unused argument +
  3 private constructor）：是**逐条待实现清单**，必须读到具体行，既不是
  成绩单也不许整包归类为「expected skeleton shape」。R19 / core §14 /
  skill 里「warnings 合法 / 只是 GREEN gate」全部作废。`_` 是 discard
  name（body 不能引用），禁止用它批量静音；`src/` / `test/` 本轮未改一行。
- **R49：`new` 是 Python 式垃圾，见到即当 bug，无 container 豁免**。
  现行 `src/` / `test/` 的 `new` 零出现（R46 已删净）；core §3 那个
  `pub fn new(...)` 示例已改成 `clamp_positive`，§5 新增「No `new`」，
  `gl-center/SKILL.md` 的豁免作废，镜像 `cmp` 一致。主动核验另抓到
  `config.gleam` 把 AI 裁定正文写成「R33 owner 逐字命名 `default_config()`」
  —— R33 四段逐字原话只命名 `Desk`、无任何函数名，已如实改标词源；
  同时改掉把这个函数称作 "constructor" 的 Python 式措辞。
  **⚠ R50 已把整个 `config.gleam` 删除**，本条只记录当时的词源核验；
  「`default_config()` 保留」那句作废。
- **（R50 前，历史）`src/` 曾 = 11 个模块、零行实代码**：`////` / `///`、
  type 关系、全标注签名，函数体一律 `todo as "..."`。空 unit test 只
  固定 in / out types（R42 07:39）。当时链的 read / write 服务错误地
  集中在 `desk.gleam`，已由 R50 分层；`timeframe.gleam` 仍持有直线与
  管道全部 fn。R46 删掉了 `indicator_settings.gleam`。
- **设计探针（报缺口，不报分数）**：`gleam check` exit 0、无设计缺口，
  输出仅 `Todo` / unused-arg / unused-private-constructor warning；
  `gleam build` / `gleam format --check src test` exit 0；
  `gleam docs build` exit 0；`gleam export package-interface --out` exit 0，
  当时 12 个模块的 `////` 全部完整渲染、无 `//` 截断（R50 后为 14 个）。
- **R43 首次空架子阶段核验已实测**，逐条记录在
  `.planning/phases/05-doc-tdd/05-01-PLAN.md` §5；裁定见 R44 / R45。
  **11:46 第二轮（§5.1）**：owner 追问 *「他做什么，谁用他，为什么存在」*，
  查出第一轮漏掉的 `TimeframeSettings` 是自造概念 —— 我曾在 R23 §3
  把自己写的「保留为参数包」当词源，又在 R45 把它列为合法来源。
  已按 **R46** 删除 module / field / `new` / 空 test；**词源收紧为 owner
  逐字原话**，裁定正文里 AI 写的名字不算。全绿编译不检查名字出处。
- **仍留白（R26 / R32，故意）**：`DataBar` 计算字段、leaf / branch
  内部字段、`Kline` 线格式字段、`SourceBarRejection` 的具体拒绝原因、
  `Account` 字段。settings **不是留白，是被否决的东西**（R46）。
- **未收敛**：`gleam.toml` 依赖表仍是旧列表；`webclient/`（R16–R18
  唯一 JS target 包）仍是旧实现。两者等各自消费方 / 框架定型后单独处理，
  本轮不动。根目录 `README.md` 已换成 15 行索引（旧 464 行移入
  `deprecated/2026-11-12-pre-doc-tdd/notes/`）。
- 决策区仍 **0 项**；**未 push**。

## 2026-11-10 10:42 (04-10 — 裁定已落入代码；历史状态)

- **owner 逐字（10:42）**：*"这些逻辑，需要在设计module以及type的时候，用gleam
  document的规矩，写进代码文档，之后是unit test 以及填充实际代码完成 test，
  形成 概念 -> type definition -> unit test -> implementation 完整链条"*。
  执行注记在 `docs/RULINGS.md` 文末（非新裁定）；计划与结果在
  `.planning/phases/04-domain-cleanup/04-10-PLAN.md` /
  `04-10-SUMMARY.md`。
- **制作流程（R19；owner 10:42 / 10:58 / 11:01 / 11:03 同一条指示，
  逐字全文在 `docs/RULINGS.md` 文末「一个 module 文件的制作流程」段）**：
  「实际完成方式」就是制作流程，对象是**一个 module 文件** ——
  ① 先写描述 → ② 再写空架子（没有实际东西）→ ③ 再写 test，
  **设计目标在此** → ④ 逐步测试、逐步完成全部合乎 test 要求的代码。
- **11:05 批评与如实定位（逐字在 `docs/RULINGS.md` 11:05 段）**：04-10
  **不是**这条流程的示例 —— `Desk` 等 type 与逐层 `get_*` 早已实现，
  本轮才补 `////` / `///` 与 6 个断言，是**倒过来整**的反向补课；
  只有 `timeframe_under` 一小段走了「`///` + `todo` → test → 实现」。
  以后新建 module 必须从描述开始，禁止先实现后补文档 / 补 test。
- **11:11 文档体系裁定（逐字在 `docs/RULINGS.md` 11:11 段）**：`docs/` 下
  大量文档之所以存在，正因没做到「gleam document 领先于测试、测试领先
  于实际代码」；它们是 owner 发现错误后上课留下的**「差生补课笔记」**，
  不是设计资产或权威，**流程做对，很多文档不需要**。11:10 把 seib 读成
  Python 那一误解就是「反着做习惯」的证据，与 11:05 同一根因。纪律：
  不新建散文文档、已有文档只在改错 / 记逐字裁定 / 记实测时更新、
  文档量应下降；概念进 `////` / `///`，设计目标进 test，实现最后。
- **本轮实际做了什么（retrofit）**：① `////` 模块文档命名 04-10 计划、每个
  type / function 的 `///` 写清「为什么在这一层」（`desk.gleam`、
  `config.gleam`、`timeframe.gleam`、`api/symbol.gleam`、
  `api/interval.gleam`、`web/server.gleam`）；② **不新增 type** —— 现有
  `Desk ▸ Broker ▸ Instrument ▸ Timeframe` 就是裁定所描述的定义（R35
  「简单是验证码」），只补带 `todo as "…"` 的签名；③
  `test/level_judgement_test.gleam` 6 个测试固定 R34 / R36 / R37，
  **RED = 68 passed / 2 failures**；④ 填 `desk.timeframe_under` 的
  三行 `result.try` 纯读取，**GREEN = 70 passed, no failures**。
- **`desk.gleam` 里「Market 尚未确定、以后可能加一层」的旧句已更正**为
  R36 的否决；`Market` 双向都不隶属，不是开放选项。
- **反漂移检查**：`gleam docs build` 后，根包 6 个模块的 `////` 与
  `timeframe_under` 的 `///` 在 `package-interface.json` 中完整渲染
  （desk 4469 字符 / web server 5193 字符），均含 04-10 计划链接，无
  `//` 截断；webclient 包接口文档完好。
- **边界**：没有新增 type / field / relation、没有依赖、没碰三张目录表、
  没改 `monitor.gleam`、没预设 `Asset` / `Exchange` / `Market` 关系；
  `timeframe_under` 是纯读取，不是 R33 作废的 `monitor.advance` 那一层。
  决策区仍 **0 项**。
- **绿灯**：`BUILD_WAE=0`（0/0）、`TEST=0`（70 passed）、`FORMAT=0`、
  `guards: all green`（7 fixture 用例）、`DOCS=0`、思考核心镜像 `cmp=0`。
- **上一节 R34–R37 里「本轮不改 `src/`」只描述 10:18–10:37 的裁定记录
  轮次**，不是对写代码的永久禁令；裁定内容一条未改。

## 2026-11-10 (R34–R37 — 先驱定位、SwiftUI 类比、层次核对与主干判据；裁定记录轮次)

> **owner 10:26 更正（逐字）**：*"注意我说的seib的结构是对的，ibOptions结构
> 不好，用settings解决结构问题，按照你的复述，可就变成了seib也不对，他的
> settings也应该是types。这就乱了。"* 本段初稿把两者并列成同一缺陷，已按
> 此更正。
>
> **owner 11:10 定稿（逐字在 `docs/RULINGS.md` R34）**：**seib 是
> CoffeeScript、是 owner 的系统设计**，没有 Python/pandas 局限、不存在
> 「连类型都搞不清楚」；**ibOptions 是为了迁就语言凑合的**，五脏俱全
> 但**都不对劲**。**两者完全两码事**，唯一共同点只是数量上都只有一个
> broker。此前复述像「seib 也是 python 写的、只不过没受限制」，是错的。

- **owner 逐字裁定**在 `docs/RULINGS.md` R34。数量上唯一的共同点只是
  **都仅支持一个 broker / 数据源**，性质完全不同：
  - **seib 的结构是对的**（owner 10:26 逐字）：「大格局都有了，细节
    也有了」。**CoffeeScript 写的、owner 自己的系统设计**，没有
    Python/pandas 局限，也不存在「连类型都搞不清楚」（11:10）。
    它**只缺一层**「多个经纪商数据提供者」——当时没有
    binance（owner 带「我印象中」：仅 IB 一个数据源）。缺这一层不是
    结构错误；**seib 不存在「settings 应该是 types」这件事**。
  - **ibOptions 是为了迁就语言凑合的**（Python + pandas）：结构性
    问题被压进配置；正常手工和自动交易的细节需求它都有（**五脏俱全**），
    但 11:10 定稿是**都不对劲**，整体不足取，**只能看有哪些设置**。
    它同样只有一个 broker。**与 seib 完全两码事**（11:10）。
- **settings 是被压扁的 type（仅 ibOptions，与 seib 无关）**：那些设置本应由 type 定义，被迫做成了
  settings 文件。在 glibe 里，现实事物是 type，某事物的一方面是已有
  Type 定义里的一个 field（R32 / R26）；不搬 ibOptions 的配置形状、
  不预先批量造 type、不预设 `Asset` / `Exchange` / `Market` 关系。
- **seib 缺的那一层已存在**（补层，不是修 seib 的结构，也不搬 ibOptions
  的 settings）：`Desk(brokers: Dict(BrokerId, Broker))`
  （`src/glibe/desk.gleam:92-93`），`config.default_config()` 建了
  `binance` / `ib` / `futu` 三个 broker（`src/glibe/config.gleam:87-101`）；
  与 R33「`Desk` 是顶层唯一 Value」及管道头 `api provider / data sources`
  相合。R34 **未新增 provider / data-source 类型**，`Broker ▸ Instrument`
  （R26）不变。
- **R33 的规格不变**：系统本来就活、数据动每个 type 就动、无数据则睡觉
  等待、`monitor.advance` 那层不是本系统 type、glib 与先驱不作依据。
  待做是把各数据源的实时到达接到标准 `SourceBar` 入口；历史批次是同一条
  流的前段，不是重放（R38）。
- **引用限定**：R29 里 `~/gits/hub/ibOptions` 的两处时区实例只是事实
  线索，不是架构依据，IANA / 拒绝固定 offset 的结论不变。
- **10:29 因果补正（R34）**：owner 逐字 *"ibOptions受制于Python+Pandas
  的局限性，才会变成那样"*。**是语言 / 库的局限使结构性关系无法写成
  type，才被迫压进 settings 文件**；不是随意乱做，更**不是 seib 的缺陷**。
  受局限的是 ibOptions，结构对的是 seib，只缺现实层次的是 seib ——
  复述时主语不能串（*"要看仔细"*）。
- **R35（SwiftUI 类比 / 简单验证码）**：相似**只指 View 的定义与实现**
  （纯 functional + value types），不是 Swift 整体；Swift 从 view model
  的 class、model 不限 struct/class/actor 起把简单的事做复杂，数据竞争
  要大量补救 —— 这在 Gleam 里不可能出现。**SwiftUI 的 view 为什么会
  更新 = R33**：type 定义好、函数定义对，系统本身就是活的。并发课题
  遇到再查官网 + 做几个方案 demo 对比解决，即 TDD 落实。
  *「简单是正确的验证码。如果复杂，基本上可以判断type 函数和模块定义
  有错误」* —— 复杂是设计出错信号，回去修定义，不加机制。
- **R36（type 系统与断层核对）**：owner 记忆里的主要 type 系统，glib
  的记录在 `~/gits/hub/tools_ib/glib/docs/SYSTEM_MODEL.md` §2 `:102-119`
  与 `domain-hierarchy-2026-10-22.md`（README 只有 `:907` 一行 Phase 32）；
  **glib 不作依据**（R33）。glibe 现有链逐项对上、**没有缺少**。
  断层判断：**`Market` 与 `Broker` 两个方向都不隶属 → 否决**，
  `Desk` 直接持有 Brokers 合乎事实、**无断层**；`Asset` / `Exchange` /
  `Market` 关系按 R26 开放、`APIProvider` 与 broker 同物（R26）、
  `Account` 已由 Broker 持有（当前 keyless，等消费方）、`Symbol` /
  `Interval` 是 key 不是层。**当前链无断层，不新增 type / field / 关系**。
- **R37（主干判据；owner 10:34 逐字）**：举 Desk/Market/Broker 是
  **教怎么思考 type 架构**，不是只要一个否决结论。构成层次某一层的
  type **必须跟上下级有两个隶属关系**（既隶属上层、又拥有下层）；
  其他 type 不属主干：**依附于某 type 但不是隶属**（不插进上下级、
  不产生层级），**谁也不依附就放 `Desk`**（至少属于我们系统）。
  **身份在持有者的 Dict key**：`interval` 不是 `Timeframe` 的 field、
  `brokerId` 不是 `Broker` 的 field，分别是 `Instrument.timeframes` 与
  `Desk.brokers` 的 key。owner 10:37 逐字比喻：*"你的左手不知道他是左
  还是右，同样，Timeframe不应该知道他是什么interval"* —— 左 / 右是
  持有者给的方位标签，不是手自己的属性；谁持有，谁命名。
  owner 指路的 glib 思路记录在
  `~/gits/hub/tools_ib/glib/docs/NAMING.md:575-589`
  （*"the owner holds what it owns, and the owned never names its owner"*、
  "A collection is not an owner-pointer"）与
  `~/gits/hub/tools_ib/glib/docs/DESIGN.md` §18.2 `:3269-3299`
  （owner 2026-11-04 关于 interval 作 key 的逐字）；glib 文档写
  `Desk → List(Broker)`，glibe 的 `Dict(BrokerId, Broker)` 是 R32 按
  访问方式选的，**不是搬来的**。这是判定法则，不重构 `src/`。
- **本轮范围**：只记裁定、只读核对、同步稳定文档；**不删、不改 `src/`、
  不加依赖、不写 probe、不新增待裁决项**。决策区仍 **0 项**。

## 2026-11-10 (R33 — 系统本来就是活的；现行规格)

- **owner 09:57 / 09:59 / 10:04 / 10:09 四条逐字裁定**在 `docs/RULINGS.md` R33。
  一句话：*`api provider / data sources → history + live data → sourcebar_gate
  → databar_processing → model ↔ view`* 这条管道本来就是活的；**数据动，
  每一个 type 就动，因为定义好了**。`Desk` 是顶层唯一的 Value，逐层嵌套即
  完整系统；在 Gleam 里唯一要做的就是定义 types，基本结构对了什么都有了。
- **数据为什么会动**：订阅了数据源的实时数据；各家推送 / 订阅 / 主动获取
  用各自的方式，属输入边界事实。**没有数据系统就不动了，睡觉，等待**——
  静止是正常状态，不需内部时钟、轮询或心跳补救。
- **撤回三层外来概念**：`monitor.advance` / `TimeframeAddress` /
  `IncomingBar` / `MonitorError` 不是这个系统的 type（*"哪有这些type"*）；
  actor 是结构没设计对才去找的补救；「每一个 Timeframe 活起来」既用错了
  对象（`YinLeaf` / `YangLeaf` 才是「叶子」）也用错了「活」。R31 并发框架、R32
  「每个 Timeframe 活着 / 让结构活起来的运行时」措辞一并作废。
  **R32 花园方法论仍成立**：加 field、倒推隶属、集合对比、R26 不预设层级。
- **glib 不是权威**：可能只记录了设计与计划、未必落实，已落实的也未必对。
  唯一权威是 owner 当前陈述；此前「glib 核实：四类型链已落地」类断言降级
  为「读过 glib，不作依据」，不得作为设计正确或已落实的证据。
- **本轮范围**：只记裁定、撤回错误结论、清理词汇；**不删生产代码、
  不新增 type、不写 probe、不加依赖**。`monitor.gleam` 那层的处置由
  owner 定，在此之前不作为结构依据。决策区仍 0 项。

## 2026-11-10 (R32 — 结构是花园；历史记录，并发框架经 R33 作废)

> **R33 更正**：下面「每一个 Timeframe 都活着」「当前缺口：运行时还没让
> Timeframe 活起来」「glib 核实：已落地」三处均作废 —— 系统本来就活，
> 「叶子」特指 `YinLeaf` / `YangLeaf`，glib 不是权威。原文保留为历史。
> 花园方法论（加 field / 倒推隶属 / 集合对比 / R26）仍然成立。

- owner 09:45 逐字裁定：*"结构复述正确，不过这是一个花园，不断根据需要往里面加新的花盆。实际上就是在Type定义中加新field而已 … 那就倒推他和其他type现实中什么关系呢？隶属于谁呢？如果谁也不隶属，是其他关系，那么可能放在Desk里面就好了，那么用dict还是list还是其他东西放呢？根据需要来对比研究决定。"* 全文在 `docs/RULINGS.md` R32。
- **结构确认**：`Desk` 只有一个；Desk 里若干 Broker（binance、ib）；每个 Broker 有一组 `Instruments` 和一组 `accounts`；每个 `Instrument` 有 `Dict(Interval, Timeframe)`；**每一个 Timeframe 都活着**，各自处理数据、进行交易。glibe `src/glibe/desk.gleam:74-94` 已有这条静态链，`config.gleam:75-101` 建了 3 broker × 3 品种 × 2 周期。
- **glib 核实**：`glib/src/glib/desk.gleam:11-13`、`broker.gleam:29-34`、`domain/instrument.gleam:76-82` 已落地同一四类型链（含 `accounts` 与 `Dict(Interval, Timeframe)`），`55-02-SUMMARY.md` 标 done；`glib/docs/DESIGN.md:3264-3286` 逐字记了 owner 2026-11-04 的 "instrument with a dictionary of timeframes using interval as key"。但 glib 是 `target = "javascript"`，其 `.planning/HANDOFF-2026-11-03.md:297-305` 自承 runtime 是 single-stream walls，「每个 Timeframe 活着」**未做到**。
- **撤回 04-09 的错误结论**：`probes/parallel-bars/` 把一份 `Desk` 复制进 6 个进程、返回 6 份 partial `Desk`；由此写出的「0/6 合并 / 所有权决定」是伪问题。R31 该段、`docs/DESIGN.md` 04-09 节、`04-09-SUMMARY.md` §4、README / ROADMAP / PENDING 的相应结论作废；官方 BEAM 证据与 `gleam_otp` 事实更正保留。probe 留作带 `////` 作废注记的历史实验。
- **当前缺口**：静态链已有，运行时还没有让任何一个 `Timeframe` 活起来（无进程、无行情流、无交易输出）。按 R32 这是往类型里加 field 的正常生长，不是新框架；按 R26 等真实消费方，本轮**不新增生产类型、不改 `src/` 逻辑、不写新 probe**。
- 本轮没有新增待裁决事项。

## 2026-11-10 (phase 04-09 — BEAM 并行实测 / R31，历史记录；结论见 R32 作废)

- 按 `.planning/phases/04-domain-cleanup/04-09-PLAN.md` §4 复工；范围严格
  **Erlang / BEAM**（owner 06:09）。
- 新建 `probes/parallel-bars/`（独立 Erlang-target 包，`glibe` 为 path 依赖）。
  按 R19：骨架 + `////` 点名 04-09 计划 + 类型 + `///` 签名 + `todo` → 4 个
  测试 RED（0 passed / 4 failures / 0 编译错误 / 5 todo warnings）→ 填体
  GREEN（**4 passed**，`build --warnings-as-errors` 0/0）。
- `gleam run -m parallel_bars` 实测输出：6 个带 `TimeframeAddress` 的 bar →
  **6 个不同 BEAM Pid**（`<0.117.0>`…`<0.122.0>`），回复顺序与发出顺序相反；
  **0 actor / 0 supervisor / 0 lock / 0 FFI**；
  `partial Desks equal to the single-owner fold: 0 / 6`。
- **诚实结论（不是同步问题，是所有权问题）**：每份并行 `Desk` 只改了自己一个
  地址，另外五个仍是原值；N 份不可变值不会自己合并。要么单一 owner 按到达
  顺序 fold，要么每个地址自己持有 `Timeframe`（不需要全局 `Desk`）。按 R26
  等真实消费方决定，**不新增生产类型**；生产代码逻辑未改（`monitor.gleam`
  仅同步 `////` 模块文档到 R31 / 04-09），依赖未加。
- **R31 已写入 `docs/RULINGS.md`**：逐字记录 owner 06:01 / 06:09 原话、官方
  证据、actor 的准确位置、值住在各进程自己的堆（不存在的是共享可变内存）、
  04-09 实测与两处事实更正。
- **两处事实错误已纠正**：① `gleam_otp` 早就是根 `gleam.toml` 的直接依赖；
  ② `docs/DESIGN.md` 04-08 段末 "no … `gleam_otp` dependency" 同错。
  `:101` 表格与 04-08 段末「Stage F 的受监督 actor」框架已重写；
  `README.md`、`.planning/ROADMAP.md` 与临时待裁决文档同步。
- **待裁决事项仍为 0 项**；R31 不是待裁决项。
  历史 review / session 文档（含 04-08 PLAN/SUMMARY、10-04 改进计划）按惯例
  保留旧措辞作为记录。
- 全套绿灯、核心镜像 `cmp`、`package-interface.json` 计划链接、反向引用检查
  均已在收尾提交前跑完（全 0）；按逻辑即时提交，**不 push**。

## 2026-11-09 (Gleam 天然并行研究 — DEFERRED，本日只记录状态)

- owner 06:01 指出：Gleam 天然多线程、并行任务非常简单自然，不必把「受监督
  actor / 订阅 / 行情流」当成复杂补救措施；要求查官网与 Wisp / Lustre 等著名代码。
  owner 06:07 追加：**今天浅尝即止，明天免费 token 到手再继续，今天只把任务和
  现有发现记下来**。owner 06:09 再纠正：*"你去看什么javascript target完全不对路，
  我们是erlang 和 BEAM专属项目"* —— 本项研究范围收窄为 **Erlang / BEAM**，
  JavaScript target / promise 的旁证已从记录中删除。
- 本日**只做了查证与记录**：`https://gleam.run/` 首页 "multi-core actor based
  concurrency system … millions of concurrent green threads" 与三行
  `new_subject` / `spawn` / `receive` 示例；官方 v0.12 发布文「no need for an
  `async/await` syntax or callbacks」「no special types such as futures or
  promises」「don't have mutable state so locks and shared mutable state is not
  an option」以及 actor / supervisor 的定位；本机
  `build/packages/gleam_erlang/src/gleam/erlang/process.gleam:36,78,138,194,227`
  与 `gleam_otp/actor.gleam:1-14`；Wisp `wisp.gleam` 0 处 `process.`；
  glisten `:274,397,435,446`；Lustre `runtime/server/runtime.gleam:81-122`。
  完整引文与 URL 在 `.planning/phases/04-domain-cleanup/04-09-PLAN.md` §2。
- **发现我自己的两处错误**：① 上一轮答复说「`gleam_otp` 也没引入」是错的，
  根 `gleam.toml` 早有 `gleam_otp = ">= 1.3.0 and < 2.0.0"` 直接依赖；
  ② `docs/DESIGN.md` 04-08 段末 "no … `gleam_otp` dependency" 同错。
  `:101` 表格与 04-08 段末把并发写成「Stage F 的受监督 actor」的框架也待复核。
- **本日未改动**：`src/`、`gleam.toml`、`docs/DESIGN.md`、`docs/RULINGS.md`、
  无 probe、无编译、无测试、无 R31。工作树只有记录类文件。
- 明天按 `04-09-PLAN.md` §4 继续：编译实测 spawn + Subject → 诚实回答 N 份新
  `Desk` 的合并/所有权 → 重写 Stage F 框架 → 纠正两处事实 → 验证与即时提交。
  不是 owner 待裁决项，临时待裁决文档的决策区仍 0 项。

## 2026-11-09 (phase 04-08 — one addressed bar advances one timeframe)

- Measured answer to "can the type structure monitor many instruments, each
  with many intervals, at the same time?": the STATIC chain was already
  complete (`desk.gleam:74-94`, `config.gleam:75-101`: 3 brokers × 3
  instruments × 2 intervals = six independent `Timeframe` states), but a bar's
  ARRIVAL had no address and sourcebar_gate-path errors were `String`.
- New `src/glibe/monitor.gleam`: `TimeframeAddress(BrokerId, Symbol,
  Interval)`, `IncomingBar(address, bar)`, `MonitorError` (address + typed
  lower-level reason), and the pure
  `advance(desk, incoming) -> Result(Desk, MonitorError)`. One bar advances
  exactly one `Timeframe`; no fan-out to all intervals.
- `SourceBarRejection` closed set replaces five `Error("…")` arms in
  `sourcebar.validate`; `timeframe.sourcebar_gate` propagates it.
  `binance.fetch_klines` now takes `Symbol`, not `String` (R22); its return
  type is unchanged and no provider↔broker relation was invented (R26).
- Six new tests in `test/monitor_test.gleam`: addressed timeframe advances,
  other interval / other brokers untouched, two instruments keep their own
  closes, non-boundary bar only opens a bucket, same bar closes 1h but not 4h,
  and both error paths carry the address.
- RED 58 passed / 6 `todo` failures (0 compile errors, 3 skeleton warnings).
  GREEN `gleam build --warnings-as-errors` 0/0, `gleam test` **64 passed**,
  `gleam format --check src test` 0, `guards.sh --all` 0, `gleam docs build` 0;
  `package-interface.json` carries `04-08-PLAN.md` on all four touched modules.
- Deliberately NOT done: actors / subscriptions / streams / replay CLI /
  `gleam_otp` (Stage F), `Market` / `Asset` / `Exchange` relations (R26), any
  field on `SourceBar` or `Timeframe` (R23 / R27 / R28).
- Owner items waiting for a ruling: **0**. This is R26 work, not a ruling.

## 2026-11-09 (R30 / phase 04-07 — local time in the web view, documentation only)

- Owner ruling R30: the web interface shows date-times in **local** time so
  analysis is readable, which requires time-zone conversion and daylight
  saving; the requested deliverable is documentation in the corresponding
  modules so the implementation can be done later.
- R30 = output side (instant → viewer's local wall clock); R29 = input side
  (market local → instant). Both use IANA rules, never a fixed offset; they
  are separate conversions and are not merged.
- Standard `SourceBar.timestamp` / `DataBar.timestamp` (unix time, R27),
  `interval.bucket_ends` (UTC-aligned unix grid) and CSV UTC RFC3339 are
  unchanged. No `tzif` dependency, no new type, no conversion code, no test.
- `////` module docs in `src/glibe/web/server.gleam` (main specification),
  `webclient/src/webclient.gleam`, `src/glibe/export/csv.gleam` and
  `src/glibe/api/sourcebar.gleam` all link plan 04-07; verified in **both**
  packages' `package-interface.json`.
- Also measured this round: the 04-06 module docs of `databar.gleam` and
  `export/csv.gleam` had been truncated mid-sentence where a `////` block
  broke into `//` lines. `gleam docs build` exposed it; both are whole now.
- Measured: `gleam build --warnings-as-errors` 0/0, `gleam test` **58 passed**,
  `format --check src test` 0 (root and `webclient/`), `guards.sh --all` 0,
  `gleam docs build` 0 in both packages; core mirror `cmp` 0; no document
  references the temporary decisions file.
- Owner items waiting for a ruling: **0**.

## 2026-11-09 (R27–R29 / phase 04-06 — unix time at the ingest boundary)

- Standard `SourceBar.timestamp: gleam_time.Timestamp`; `DataBar.timestamp`
  likewise. `date: String`, `normalize_date`, `date_to_iso`, `epoch_ms_to_iso`,
  `civil_from_days`, `clock_of`, `minute_of`: all deleted.
- `binance/kline.gleam` keeps a native twelve-field `Kline`; `decode_klines`
  returns `List(Kline)`; `to_sourcebar` converts `openTime` to unix time.
  `binance/binance.gleam` is the standardisation exit.
- `bucket_ends` is a unix-second remainder grid. Bare dates and unreadable
  labels are `SourceBarTimeError` rejections; the old `False` fallback is gone.
- Compiler-found bug fixed at the wire edge: `float.parse("100")` is
  `Error(Nil)`, so `get_float` / `get_int` had never read Binance's integer
  strings. `parse_number` widens an `Int` to `Float` at the boundary.
- Measured: `gleam build --warnings-as-errors` 0/0, `gleam test` **58 passed**,
  `format --check` 0, `guards.sh --all` 0, `gleam docs build` 0; core mirror
  `cmp` 0; no document references the temporary decisions file.
- Owner items waiting for a ruling: **0**.

## 2026-11-09 (phase 04-05 — the product web layer, adopted)

| axis | value | how it was taken |
|---|---|---|
| framework | **Mist 6.0.3 + Wisp 2.2.2** in the root `gleam.toml`; no Lustre server components, no npm deps | R24 demo conclusion adopted by `04-05-PLAN.md` |
| new module | `src/glibe/web/server.gleam` — closed `Route` set, `desk_to_json`, `page`, `handle_request`, `main` | `gleam docs build` → `package-interface.json` carries `04-05-PLAN` |
| data served | the REAL `config.default_config().desk`, not a demo fixture | `GET /desk` returned binance/BTCUSDT, futu/SPY_FUTU, ib/SPY, each `["1h","1d"]` |
| HTTP | `GET /` 200 (371 B, `<table` + `BTCUSDT` + `futu`), `GET /desk` 200 (236 B valid JSON), `GET /nope` 404 | `gleam run -m glibe/web/server` on port 8610, real requests; port released afterwards |
| GREEN | `gleam test` **54 passed / 0 failures**, `--warnings-as-errors` 0, `format --check` 0, `guards.sh --all` 0, `docs build` 0 | RED was 50 passed / 4 `todo` failures |
| docs coverage | `glibe/web/server` documented; empty module docs 15 / 25 | `package-interface.json` |
| owner rulings | **0** | adoption is AI work under R24, not a ruling |

## 2026-11-09 (R24 / phase 04-04 web demos)

| axis | value | how it was taken |
|---|---|---|
| demos | **3 runnable Erlang-target projects** in `probes/web-layer/` | `gleam run` + real HTTP GET on ports 8601/8602/8603 |
| Gleam / Hex / JS | A 72 lines / 22 pkgs; B 124 / 23; C 82 / 14; **all 0 hand-written JS, 0 npm** | non-blank source count + `manifest.toml` |
| one settled bar | `GET /` and `GET /bar` 200 with `123.5` in all three; B `GET /poll` returns Lustre `Mount` (`kind:0`) | HTTP response bodies |
| runtime import | `webclient.mjs` → `IMPORT_OK exports=["main"]`, exit 0 | `node --input-type=module -e "import(...)"` |
| GREEN | 3 × `gleam test` 1 passed, `--warnings-as-errors` 0, `docs build` 0, plan link in `package-interface.json` | forced recompile after `touch src/*.gleam` |
| conclusion | **recommend A**, not adopted; recommendation in `docs/DESIGN.md` | R24 boundary kept |
| open owner rulings | **0** | R24 was AI work, not a ruling |

## 2026-11-09 (R26 / catalogue types)

| axis | value | how it was taken |
|---|---|---|
| settled relation | **only `Broker ▸ Instrument`**, from the data-source argument | `glib/docs/reference/domain-hierarchy-2026-10-22.md` §1 + §1.18; `src/glibe/desk.gleam` |
| `assets` | 9 `Asset(id, name, class)` catalogue entries; `get_asset` has **0 callers** | `src/glibe/config.gleam:139-212,583` + repo-wide Grep |
| `exchanges` | 3 connection-parameter records; `get_exchange` has **0 callers** | `src/glibe/config.gleam:101-138,568` + repo-wide Grep |
| `markets` | rule sets; `get_market` has **1 caller**, a test | `src/glibe/config.gleam:213-559,595`; `test/interval_test.gleam:99` |
| open owner rulings | **0** | R26 is a ruling, not a new question |

**Owner's direction:** *"其他type之间的关系，比较难确定，可以按需要逐步增加
type，届时关系可能就比较明晰了"* — no advance identity-typing plan, no
speculative relations. Full text: `docs/RULINGS.md` R26.

## 2026-11-09 (R22–R25 / phase 04-03)

| axis | value | how it was taken |
|---|---|---|
| build | **exit 0, 0 errors, 0 warnings** | `gleam build --warnings-as-errors` |
| tests | **50 pass, 0 fail** | `gleam test` (was 44) |
| format / guards | clean / **exit 0** | `gleam format --check src test`, `sh scripts/guards.sh --all` |
| docs | **exit 0**; 6 touched modules carry the `04-03-PLAN` link; empty module docs **15 of 24** | `gleam docs build` + `package-interface.json` |
| `Symbol` | an opaque **name** with a 2-function codec; no instrument fields | `src/glibe/api/symbol.gleam` (R22) |
| ownership | `Desk ▸ Broker ▸ Instrument ▸ Interval ▸ Timeframe`, **one** dictionary on `Instrument` | `src/glibe/desk.gleam` (R23) |
| `Timeframe` | ~~carries `settings`~~ **R46 整条作废**；**no** `symbol` / `interval` / `market_type`，也没有 settings | `src/glibe/timeframe.gleam` (R23 / R46) |
| config | `AppConfig` holds a typed `Desk`; the two `List(#(String, …))` tables, `"BTCUSDT_H1"` and both `list.find` accessors are **gone** | `src/glibe/config.gleam` (R23) |
| `Timeframe` pipeline | `sourcebar_gate(tf, interval_key, bar) -> Result(Timeframe, SourceBarRejection)`; `databar_processing(tf)` = `tf |> indicator |> leaves |> branches |> strategy |> working_databar_archived` | `src/glibe/timeframe.gleam` (R39/R40/R41/R42) |
| open owner rulings | **0** | `docs/RULINGS.md` R22–R25 closed all four |

**Owner's direction this day:** a name is not the thing; wrong things are
corrected cleanly, never worked around; type problems are solved with types.
`Desk ▸ Broker ▸ Instrument ▸ Timeframe` is the shape, and the web-layer
framework choice is the AI's demo work, not an owner ruling. Full text and
verbatim quotes: `docs/RULINGS.md` R22–R25.

## 2026-11-07 (Round 5)

| axis | value | how it was taken |
|---|---|---|
| toolchain | **gleam 1.19.2, OTP 29** | `gleam --version`, `erlang:system_info(otp_release)` |
| target | **`erlang`, pure** | `gleam.toml:3`; no JS target, no `@external(javascript, …)` |
| build | **exit 0, 0 errors, 0 warnings** | `gleam build` |
| tests | **26 pass, 0 fail** | `gleam test` — 23 prior + 3 Round-5 invariant tests |
| format | clean | `gleam format --check src test` |
| guards | **3 scripts, all green** | `sh scripts/guards.sh --all` (compiles, mixture, no_foreign_source) |
| CI | pins **1.19.2 / OTP 29**, runs guards | `.github/workflows/test.yml` |
| handwritten foreign source under `src/` | **0 compiled** | `ibkr.ex` retired; 2 `.disabled` design records remain |
| `src/glibe` modules | **23 `.gleam`** | `git ls-files src` |
| closed sets as types | `Signal` (3 constructors), `Interval` (7), `SmaForBbm` (5), `SmaSeries` (5, one home) | code read |
| duplicate `SmaSeries` | **0** | dead 4-constructor copy deleted |
| lower-band floor | **one `1e-6·bb_m` floor, before interpolation** | `bollinger.gleam`, owner §1.13/§1.14 |

**Owner's direction this day:** glibe is the future; **it stops waiting on
glib**. See `REVIEW_ROUND5.md` §1 and `DEVELOPER_GUIDE.md`. The two Gleam
references the owner named are recorded in `DEVELOPER_GUIDE.md` and `README.md`.

## 2026-10-04 (historical)

| axis | value | how it was taken |
|---|---|---|
| build | clean, **0 warnings** | `gleam build` (gleam 1.18.1, OTP 29, erl/erlc/escript at `/opt/homebrew/bin`) |
| tests that run | **23 pass, 0 fail** | `gleam test` — 19 original bodies + 4 ingest-boundary tests |
| format | clean | `gleam format --check` |
| guards | **3 scripts, all green** | `sh scripts/guards.sh --all` |
| unwritten `DataBar` fields | **0** | deleted in `databar.gleam`; every remaining field is written by a module |
| module purity | enforced by a script | `scripts/no_timeframe_mixture.sh` |
| interval codec | present | `api/interval.gleam` `to_string` / `from_string` / `all()` |
| ingest boundary | present | `api/sourcebar.gleam` `validate` + `normalize_date` |

**Not taken here (environment):** CI (`.github/workflows/test.yml`) pins
gleam 1.16.0 / OTP 28. The download could not be fetched (no network in the
sandbox), so the pinned-version build is unverified. The guards scripts default
`GLEAM` to `/opt/homebrew/bin/gleam` for the same reason.

**Lagging glib on this day (since withdrawn — see the withdrawn records in `docs/QUESTIONS.md`):**
KDJ window is `w+1` (glib `w`); D uses alpha ½ (glib's is dead); σ excludes the
bar in hand; lower bands still clamped; `kdj_d_period` still a field;
`window_kdj_size` not yet renamed to `kdj_window_size`. These are Stage D, next.

## What "green" means —— 2026-11-12 R44 作废，保留作历史

~~A stage is done only when all three are true: `gleam build` clean, `gleam test`
green, and `sh scripts/guards.sh --all` green. A stage that cannot be verified
is not done — that rule is why the guard scripts exist before the work they
guard.~~

R44：项目层不再有 `guard sh`，这段连同它描述的三件门槛一起作废。空架子阶段
只把 `gleam check` / `build` / `docs build` / `package-interface` 当设计探针
用来暴露缺口。~~`--warnings-as-errors` 是将来填完 body 之后的 GREEN 闸门。~~
**R48 更正**：这句正是「把 warnings 当奖励」的免检牌，已作废；WAE 从
空架子起就是固定门禁。行为层（例如提交是否及时）由纪律约束，脚本探测不到。
