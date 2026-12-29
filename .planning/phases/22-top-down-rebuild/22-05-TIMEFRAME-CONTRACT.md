# 22-05 TIMEFRAME / 指标 / KDJ / settings 切片契约稿（Checkpoint B 交 owner 过目）

日期：2026-12-30。任务：总纲 22-05。输入：`22-00-MASTER-PLAN.md` §3/§4/§5/§6、R40/R40-A/R41、R50、R95、R103、R107、R110、R112（含 22:27 补正）、`22-04-PLAN.md`。

> **效力声明**：本文是 22-05 契约稿（含总纲 22-05 任务卡要求的签名表）。22-05 代码改动**只有 3 个模块的 `////` 契约指针**（`timeframe.gleam`、`config.gleam`、`desk_ingest.gleam`），不改任何类型/函数签名或 body；旧 body 保留到对应批次 RED→GREEN 落地。
> S12 双骨架实验已在真实 Gleam 1.19.2 编译器下跑过：探针源码归档在本目录 `s12-probe/`（`src/` 之外，主仓不编译它；复现法见 `s12-probe/PROBE-NOTE.md`）。**实测 `gleam check` exit = 0，0 error**；R107 扫描规则复跑确认下文选定的目标函数**全部 ≤2 参数或无 tuple 返回（0 个违规）**。

---

## 1. 归属与分层裁定（先定谁读谁写）

1. **analysis phase vs trading phase**（R112 S1 owner 逐字 *"signal属于 trading phase, this is analysis phase, action is telling what action will the strategy will take"*）：
   - `Action { Buy / Hold / Sell / Watch }` 属分析部门（`src/glibe/action.gleam` 骨架已在 22-04 建好）。
   - 策略步跑在 `Timeframe` 上、结果写在 `working_databar`（L7182 owner 逐字 *"strategy function now is given the subject timeframe which it will process on, in fact the working_databar field in that timeframe being its focus"*）。策略窄义、不含交易管理（L5966 *"strategy here is narrowly used, not including trading management"*）。
   - `trading/` 下的 `price_filter` 与 `trading_management` 只服务 `Broker ▸ Account` 侧（owner L6375 *"the Account managing system must find its place in Broker >>> Account, so Account module"*）。
2. **`branch` 不反向 import `Timeframe`**：`Timeframe` 已持有 `growing_yin_branch`/`growing_yang_branch`/`yin_branch_dict`/`yang_branch_dict`（`branch` 的值），若 `branch` 的函数改收 `Timeframe`，层与层之间形成字段互读缠结。`branch` 继续只收它自己的领域值；内管签名统一由 `timeframe.gleam` 的薄适配步承担。

---

## 2. 问题①：settings 切片 —— 消「大包 vs 裸 Int」中间地带

### 2.1 实测现状（`grep` 证据）

owner `<**human:>` 批注（`timeframe.gleam` `databar_processing` 上方，原样保留）：
*"if more than anyone would use, then why send this big thing to each one?"*

实测 `IndicatorNumbers`（11 字段）发给各步后各步真正读的字段：
- `sma.sma_series`：只读 **1 个**窗口字段（5 个 `sma_*_window_size` 之一，`sma.gleam:72-76`）。
- `bollinger.band`：只读 `sma_for_bbm` + 对应那一个窗口字段 + `bb_multiplier`（共 **3 个值**，`bollinger.gleam:93-105,157-158`）。
- `kdj.kdj_stream`：只读 `kdj_window_size`、`kdj_k_period`、`kdj_m_period`（**3 个字段**，`kdj.gleam:75,77,156`）。
- **死字段发现**：`kdj_d_period` 在 `src/` 内**没有任何计算函数读取**（只在 `config.gleam` 内复制字段和 `config_test.gleam:36` / `fixture.gleam:117` 出现）。原因写在 `kdj.gleam:110` 注释的既有规则里：D 与 K 用**同一个 alpha**（*"K and D: one alpha… idib wins over ibOptions: D is smoothed with the SAME alpha as K"*）。
- `leaves`/`branches` 目前收**裸 `Int branch_exit_leaf_size`**（owner 批注与总纲都不满意的裸参数）。

### 2.2 切片 types（全部放 `config.gleam`，沿用 glib 的 `…Settings` 命名法与字段原名）

> **R114 自裁同步（22-08 落地时执行）**：`SmaSeries` 改名为 **`MovingAverage`**（依 owner R99「Season 式领域实义词」命名法），5 个构造子按 R21 改为 `MovingAverageTiny` / `MovingAverageSmall` / `MovingAverageMedium` / `MovingAverageLarge` / `MovingAverageHuge`；`DataBar` 的五个 `sma_*` 字段名不动。死字段 `kdj_d_period` 按 R114 自裁**从 `IndicatorSettings` 删除**（同步 `config_test.gleam` 与 `fixture.gleam`）。下表 `MovingAverage` 即指该目标类型（仓内现名仍 `SmaSeries`，22-08 统一迁移）。

| type 名 | 字段（名字出处） | 唯一读者（什么步骤读它） | 构造方 |
|---|---|---|---|
| `SmaWindowSettings` | `series: MovingAverage`（目标类型名，现名 `SmaSeries`；字段名沿用 `sma_series` 参数语义）· `window_size: Int`（`series` 对应窗口的解析值） | 内管一步 SMA（`calc_sma_series` → `sma.sma_series`） | `config.settings_for` |
| `BollingerSettings` | `sma_for_bbm: MovingAverage`（目标类型名）、`bb_multiplier: Float`（glib `IndicatorSettings` 同名字段）· `window_size: Int`（已按 `sma_for_bbm` 解析好的窗口） | `calc_bb` → `bollinger.band`（消掉 `band` 内部再次 `case sma_for_bbm` 查窗口） | `config.settings_for` |
| `KdjSettings` | `kdj_window_size: Int`、`kdj_k_period: Int`、`kdj_m_period: Int`（全部 glib `IndicatorSettings` 原字段名；**不收死字段 `kdj_d_period`**） | `calc_kdj` → `kdj.kdj_stream` | `config.settings_for` |
| `BranchSettings` | `branch_exit_leaf_size: Int`（沿用 `StructureSettings` 字段原名；该名有 owner 2026-09-20 命名要求，见 glib `config.gleam:138-140` 引文） | `leaves` 与 `branches`（只读这一个数的步各收自己的小 record，不收裸 Int 也不收大包） | `config.settings_for` |

### 2.3 `IntervalSettings` 与 `IndicatorNumbers` 处置

- **`IntervalSettings`（保留这个 glib 已有的 type 名，字段改为各步切片）**：
  `IntervalSettings(sma_tiny: SmaWindowSettings, sma_small: SmaWindowSettings, sma_medium: SmaWindowSettings, sma_large: SmaWindowSettings, sma_huge: SmaWindowSettings, bollinger: BollingerSettings, kdj: KdjSettings, branch: BranchSettings)`。
  - 5 个 SMA 字段名 `sma_tiny`…`sma_huge` 与 `DataBar` 上既有字段名一致；`bollinger`/`kdj`/`branch` 用模块/归属词。
  - 它只由 `databar_processing` 在内部 `let settings = config.settings_for(...)` 得到并**拆开取字段**分给各步；**`IntervalSettings` 整体从不传给任何叶子步骤**。
  - `settings_for(interval: Interval) -> IntervalSettings`：**函数名与签名保持不变**（本来就是 total、无 `Result`）。
- **`IndicatorNumbers` 处置 = 测试绿后删除**（22-08）：它的 11 个字段已被上面切片完整取代。受影响测试文件（`grep -l IndicatorNumbers` 实测 7 个）：`test/kdj_step_test.gleam`、`test/fixture.gleam`、`test/glibe_test.gleam`、`test/timeframe_steps_test.gleam`、`test/glibe/bollinger_step_test.gleam`、`test/glibe/sma_step_test.gleam`、`test/glibe/settings_ownership_test.gleam` —— 改走对应小切片构造器或 `config.settings_for(interval)` 派生，**手算数值期望一个不改**。

---

## 3. 问题②：内管管道统一形状、`apply_manual_strategy` 归位与四态规则

### 3.1 R95 owner 伪代码依据（`docs/RULINGS.md` R95）

```
timeframe
  |> calc_sma_tiny(...)
  |> ...
  |> apply_manual_strategy
  |> ...
```

- 伪代码里 `calc_sma_*` 等步骤**直接画在 `databar_processing` 管道里**，中间没有 `indicator` 包装层。现状 `indicator` 子管道包装层（`timeframe.gleam:425`）只是 AI 分组装壳 ⇒ **处置：`indicator` 包装函数测试绿后删除**，它的 7 个计算步直接展开进 `databar_processing` 的唯一管道（`bar_admitted` 保留在 KDJ 之后、`leaves` 之前，与现状一致；R95 `|> ...` 位置留白属结构必然，Checkpoint B 请 owner 确认这一点）。
- R40 / R40-A / R41：管道每一步在部分应用后都是 `fn(Timeframe) -> Timeframe`；带参数步骤签名统一为 `fn(Timeframe, 该步Settings切片) -> Timeframe`（2 参数，`R107` 0 违规），bar 只在 `working_databar` 字段里流动，**不作为参数在步与步之间传**。

### 3.2 `timeframe.gleam` 目标签名表（22-06 / 22-08 落地）

| 函数 | 目标签名 | 处置与出处 |
|---|---|---|
| `databar_processing` | `fn(Timeframe) -> Timeframe` | `采纳`（签名不变）；body 改为一条直管：`5×calc_sma_series` → `calc_bb` → `calc_kdj` → `bar_admitted` → `leaves` → `branches` → `apply_manual_strategy` |
| `calc_sma_series` | `fn(Timeframe, SmaWindowSettings) -> Timeframe` | `局部替换`：参数由 `(IndicatorNumbers, SmaSeries)` 两参并一 record 切片，2 参 ⇒ 可删 `SPLIT-TYPE-ALLOWED` 中 `timeframe.gleam:calc_sma_series` 行 |
| `calc_bb` | `fn(Timeframe, BollingerSettings) -> Timeframe` | `局部替换`：`IndicatorNumbers` 换成 `BollingerSettings` 切片（内部仍调 `bollinger.band` 更新 `working_databar`） |
| `calc_kdj` | `fn(Timeframe, KdjSettings) -> Timeframe` | `局部替换`：`IndicatorNumbers` 换成 `KdjSettings` 切片 |
| `indicator` | **删除** | `测试绿后删除`（展开进 `databar_processing` 直管，R95 伪代码无此包装层；清单见 §7） |
| `leaves` | `fn(Timeframe, BranchSettings) -> Timeframe` | `局部替换`：裸 `Int` 参数换 `BranchSettings` 小 record；body 里 `settings.branch_exit_leaf_size` 取值，算术不动 |
| `branches` | `fn(Timeframe, BranchSettings) -> Timeframe` | `局部替换`：同上（内部调 `branch.next_*` 时仍取 `settings.branch_exit_leaf_size`） |
| `apply_manual_strategy` | `fn(Timeframe) -> Timeframe` | 名字 = **owner R95 伪代码逐字**（`apply_manual_strategy`）。取代现 `strategy` 与私有 `manual_signal`（两者测试绿后删除，`manual_signal` 逻辑直接写在本函数 `case` 里，不另设拆参私有 helper） |

### 3.3 `apply_manual_strategy` body 规则（22-06 RED 钉死）

1. `working_databar == None` ⇒ 原样返回 `timeframe`（与现状一致）。
2. `recognised_yang` = `branch.recognised_this_bar(timeframe.growing_yang_branch, working_databar.idx)`；`exited_yang` = `dict.get(timeframe.yang_branch_dict, working_databar)` 为 `Ok(_)`（O(1) 查 `yang_branch_dict`，现有实现已如此，**不查 `databar_dict`**）。
3. `case recognised_yang, exited_yang`：
   - `True, _ -> Buy`；
   - `_, True -> Sell`；
   - `_, _`（既不 Buy 也不 Sell）⇒ **按 R112 补正读 `timeframe.archived_databar`**：
     - `Some(prev)` 且 `prev.action` 为 `Buy` 或 `Hold` ⇒ **`Hold`**；
     - 其余（`prev.action` 为 `Sell`/`Watch`，或 `archived_databar == None` 第一根）⇒ **`Watch`**。
4. 写回 `DataBar(..working_databar, action: action)` 到 `working_databar` 字段（22-06 同时把 `DataBar.signal: Signal` 改为 `action: Action`；若 owner 在 Checkpoint B 选择保留字段名 `signal` 则从 owner）。
5. **不加 `Timeframe.last_action` 字段**（S2 原话条件句「if you need to look up dict…」未触发：`archived_databar` 在策略步执行时已是上一根已归档 bar——`working_databar_archived` 在外管最后一步才跑，见 `timeframe.gleam` `sourcebar_ingested` 顺序；且 owner R93 给 `archived_databar` 的逐字原话就含 *"也能方便某些技术指标计算以及策略分析"*）。

---

## 4. 问题③：`desk_ingest` 归属裁定（S12 双骨架实验 + ADR 式结论）

### 4.1 S12 实验记录（真实编译，非口头比较）

探针：`s12-probe/src/probe_ingest_a.gleam`（方案甲：收进 `desk` 命名空间，跨三层读写）与 `s12-probe/src/probe_ingest_b.gleam`（方案乙：薄路由模块），并在 `s12-probe/src/probe_call_sites.gleam` 写了真实调用点。实测：

- **两者都能通过 `gleam check`（0 error）** ⇒ **编译器证明两种形状在 Gleam 类型上都合法，所以决定权在归属 law（R50/R38/R107）而不是编译器过不过**。这正是 R43 强调的「绿编译器不替你判归属」。
- **方案甲被 R50 否决（owner 逐字，非推断）**：owner 在 `put_timeframe_under` 上的原话（R50，`docs/RULINGS.md:2618`）是 *"what? you ask a desk to do the things that should be done by the instrument? are you mad?"*，并裁定「一个模块只读写它自己那一层持有的 Dict…每层调用自己的 read / write pair」。把从 `Desk` 一路走到 `Timeframe` 的函数塞进 `desk.gleam` 正是 R50 点名的错误；且 `desk.sourcebar_ingested` 与 `timeframe.sourcebar_ingested` 同名撞概念（R102）。`desk.gleam` 现有 `////` 也明确写着已删 `timeframe_under`/`put_timeframe_under` 后本文件不再向下走层。
- **方案乙采纳（保留独立薄路由模块，但把 `feed` 改成只做「门 → 路由到 owning Timeframe → 用各层自己的 pair 写回」一件事）**：
  - owner 在 `<**human:>` 批注里问「why should you insert so many different things into one function, and why should this function be a separate module?」——答案分两半：
    ① **删掉它多混的事**：不再返回 `#(Desk, DataBar)` tuple、不再单独抽 `archived_databar` 假装它刚归档（见 §4.3 真缺陷）、不再传重复 `interval` 参数、不再调 `broker_at` 那个 miss `todo`；指标/算术一概不在本模块（本模块只调 `timeframe.sourcebar_gate` 与 `timeframe.sourcebar_ingested` 两个外管入口，内管算术零涉及）。
    ② **为什么跨三层路由不能塞进 `desk`/`broker`/`instrument` 任何一个模块**：一个 bar 按身份钥匙 `(broker_id, symbol, interval)` 穿过三层 Dict，**写回动作跨三个归属层**；放进任何一层都违反 R50「本层模块只读写本层 Dict」（甲已因此否决）。独立薄路由模块的唯一职责就是这条跨层写回路径，路由之外什么都不做。

### 4.2 目标签名与 error/请求 types（22-08 落地）

- 函数名 **`ingest_sourcebar`**（取代 `feed`；`R38` 明确「不补 `feed` 之类包装函数」，名字直接说「ingest 一根 SourceBar」，`desk_ingest.ingest_sourcebar` 模块与动词呼应不混 `timeframe.sourcebar_ingested` 步名）：
  `pub fn ingest_sourcebar(desk: Desk, request: IngestRequest) -> Result(Desk, IngestError)` —— **2 参数、无 tuple 返回** ⇒ 22-08 可删 `SPLIT-TYPE-ALLOWED.txt` 的 `src/glibe/desk_ingest.gleam:feed` 行与 `SPLIT-TYPE-ALLOWED` 中 `desk_ingest` 登记。
- `pub type IngestRequest { IngestRequest(broker_id: BrokerId, symbol: Symbol, missing_broker: Broker, sourcebar: SourceBar) }`
  - `broker_id` / `symbol`：既有类型（`id.BrokerId`、`api/symbol.Symbol`）；**`interval` 不重复传**，由 `sourcebar.interval(of: request.sourcebar)` 取得（落实 owner 2026-11-21 二选一「pass the sourcebar type OR the interval type, never both」，原文记在 `timeframe.gleam:252` 上方 `///`）。
  - `missing_broker: Broker`：仅在 `desk.get_broker(desk, request.broker_id)` 返回 `Error(Nil)` 时用作本层新 `Broker` 构造值（owner R86 `Broker` 变体由 provider 决定、`R64` 构造函数即诞生；调用方在 provider 边界知道该造 `BinanceBroker` 还是 `IBBroker`）。字段名 `missing_broker` 直述「仅在缺失时用的那个 Broker」（推断命名，不用 `new`/`make`）。
- `pub type IngestError { IngestErrorGateRejected(SourceBarRejection) IngestErrorBarNotAdmitted }` —— 业务失败闭集（core §6：domain error type、构造子带类型名前缀 R21；取代裸 `Nil` 错误）。
- **body 顺序（22-08 RED 钉）**：
  1. 先过 `timeframe.sourcebar_gate(request.sourcebar)`，被拒 ⇒ 立即 `Error(IngestErrorGateRejected(rejection))`，**尚未创建或写回任何 holder**（现 `feed` 在 gate 之前就先做了三层 `*_at` 懒诞生，虽不可变值在 `Error` 时丢弃，但顺序上先门后诞生更干净、也符合 R95「gate 在外管最前」）。
  2. `desk.get_broker` → miss 用 `request.missing_broker`；随后 `broker.instrument_at`、`instrument.timeframe_at`（本层自己的诞生函数）。
  3. `timeframe.sourcebar_ingested(tf, qualified)` 跑外管三步（内部含 `databar_processing` 与 `working_databar_archived`）。
  4. **准入检查（修 §4.3 缺陷）**：本根若被内管 `bar_admitted` 拒掉，`processed_timeframe.databar_dict` 里**不会有本根 `idx` 的键**（或 `working_databar` 已清空且归档字段未更新）⇒ 返回 `Error(IngestErrorBarNotAdmitted)`，**不把陈旧 `archived_databar` 当新归档根返回、也不把无效写回塞进 `Desk`**。用 `dict.get(processed_timeframe.databar_dict, expected_idx)`（O(1)，`expected_idx = qualified` 转出的工作根 `idx`）判定，不查上一根。
  5. 用各层自己的 `put_timeframe` → `put_instrument` → `put_broker` 写回，返回 `Ok(updated_desk)`。调用方若要新归档根，从 `Ok(desk)` 里该 `Timeframe.archived_databar` 直读（O(1) 字段，无重复 tuple 搬运）。

### 4.3 审查中定位的真缺陷（必须记录，22-08 RED 钉死）

- **缺陷 D1 —— `feed` 在 bar 被 `bar_admitted` 拒绝时返回上一根旧 bar 冒充新归档根**：
  - 证据链（`file:line` 已核）：`timeframe.gleam` `bar_admitted`（约 `:404-414`）在 `indicator.single_bar_test` 失败时把 `working_databar` 置为 `None`；`working_databar_archived`（`:806` 起）遇 `working_databar == None` 直接返回原 `timeframe`，因此 `archived_databar` 仍是**上一根**；而 `desk_ingest.gleam` `feed` 在 `sourcebar_ingested` 之后无条件读 `processed_timeframe.archived_databar` 的 `Some(bar)` 并 `Ok(#(updated_desk, archived_databar))`。
  - 后果：调用方拿到 `Ok` 和一个旧 bar（其 `idx` 不是本根），违反「返回值说的是系统里真实发生的事」。本契约改为返回 `Result(Desk, IngestError)` 并在无新归档根时返回 `Error(IngestErrorBarNotAdmitted)`，从类型上消灭这个谎。
- **`broker_at` 连带处置**：`desk.broker_at` 实测 **test 0 调用、生产唯一调用方是 `desk_ingest.gleam:51`**。`ingest_sourcebar` 改用 `desk.get_broker` + `missing_broker` 后，`broker_at` **全仓 0 调用方**，连同它那条 miss `todo` 一起删除（22-08）⇒ **基线 WAE 的 `desk.gleam` 那 1 条 Todo 随之清零**，基线从 9 降为 **8**（全在 IB 文件）！（若 owner 另有地方想保留懒诞生 `broker_at`，请在 Checkpoint B 说明；按 R88/R47 0 读者 + `todo` 原则应删。）

---

## 5. 问题④：KDJ `KdjHelper`、SMA 7 参表、`config.per_interval` tuple 与 `interval.all()`

### 5.1 KDJ 四元 tuple → `KdjHelper` record（22-07 正式 RED→GREEN）

- **type 名与字段**：`pub type KdjHelper { KdjHelper(kdj_h: Float, kdj_h_idx: Int, kdj_l: Float, kdj_l_idx: Int) }`（四个字段名全部沿用现有 `DataBar`/`kdj.gleam` 原名；构造子名 = 类型名前缀 `KdjHelper` 符合 R21）。
  - 命名出处（R114 AI 自裁）：按 R103 owner law 的命名公式 `OriginalTypeNameHelper` 与明文例子 `Kdj ⇒ KdjHelper`（`RULINGS.md:9163-9165`）定名 `KdjHelper`。仓内无 `pub type Kdj`（K/D 为 `DataBar` 字段），此 record 挂在 `kdj` 指标模块域；不另造 `KdjExtrema` 这类自造名。
- **配套 type `KdjWindow`**：`KdjWindow(databar_dict: Dict(Int, DataBar), start_idx: Int, end_idx: Int)` —— 窗口扫描范围三要素一个 record 装（R107），`fold_window` 与 `batch_window` 共用这一个 type，不再各传 `databar_dict` / 起止下标一串裸参数。
- **目标签名表**（全部经 S12 探针 `probe_kdj_extrema.gleam` 同形编译验证，且核对过现有函数体）：现有 `batch_window` 用 `working_databar` 的 high/low/idx 作种子、只折 `idx - size + 1 .. idx - 1` 的已归档 dict 根（`kdj.gleam:229-248`）；`fold_window` 只在 `idx..end_idx` 范围里从 `databar_dict` 取根折入累加器（`:251-270`），因此下表精确覆盖其全部输入：

| 函数 / type | 目标签名 | R107 / allowlist 效果 |
|---|---|---|
| `KdjHelper` | `KdjHelper(kdj_h: Float, kdj_h_idx: Int, kdj_l: Float, kdj_l_idx: Int)` | record 取代四元 tuple；字段原名 |
| `KdjWindow` | `KdjWindow(databar_dict: Dict(Int, DataBar), start_idx: Int, end_idx: Int)` | record 收窗口 dict 与范围 |
| `fold_extrema` | `fn(KdjHelper, DataBar) -> KdjHelper` | 2 参、返回 record ⇒ **从 `SPLIT-TYPE-ALLOWED.txt` 删行**；内部 `.0/.1/.2/.3` 全改 `.kdj_h` 等具名字段（消位置索引） |
| `fold_window` | `fn(KdjWindow, KdjHelper) -> KdjHelper` | 2 参、返回 record ⇒ **删 allowlist 行**；递归步用 `KdjWindow(..window, start_idx: window.start_idx + 1)` 重建范围 record（BEAM 尾递归） |
| `batch_window` | `fn(DataBar, KdjWindow) -> KdjHelper` | 2 参（工作根 + `KdjWindow` 范围 record）、返回 record ⇒ **删 allowlist 行**；`start_idx`/`end_idx` 由 `rsv_extrema` 组装 `KdjWindow` 时算好（`idx - size + 1` 与 `idx - 1`，算术不变） |
| `rsv_extrema` | `fn(DataBar, Option(DataBar), Dict(Int, DataBar), KdjSettings) -> KdjHelper` | 4 参全有用（工作根 / 上一根缓存 / dict / `KdjSettings`）；内部按 `settings.kdj_window_size` 组装 `KdjWindow` 后调 `batch_window(working_databar, window)`；返回 record 消掉 tuple 违规，allowlist 保留一行注明非拆骨理由 |
| `kdj_stream` | `fn(DataBar, Option(DataBar), Dict(Int, DataBar), KdjSettings) -> DataBar` | 4 参（工作根、上一根、离场根 class B dict、`KdjSettings` 切片）；allowlist 保留一行并注明 class B/C 理由；**全模块 `#(Float, Int, Float, Int)` 出现次数 = 0** |

  按此最小方案，KDJ 净删 allowlist 行 **3 行**（`fold_window`、`fold_extrema`、`batch_window`），保留 2 行（`rsv_extrema`、`kdj_stream`）均去掉 tuple 返回并注明非拆骨理由；22-07 用变异测试证明允许清单机制对删行后的违规真会红。

### 5.2 SMA `sma` 7 参表 —— S12 双方案实验结论

- **方案甲（探针 `probe_sma_a.gleam`）**：把 `window` + `raw_of`/`mean_of`/`set_mean` 三个函数收进 `SmaRule` record，`sma(timeframe, rule)` 2 参 ⇒ 编译能过，但**只是把 3 个闭包藏进 record 传递**：5 条 SMA 与 KDJ 的 M 仍各写一遍 3 个闭包，跨模块 setter 闭包替别的模块写字段，正是 owner 2026-12-12 批评的「各种 imports 绕一圈得到鼻子底下数值」的变体。**否决方案甲**。
- **方案乙（探针 `probe_sma_b.gleam`，采纳）**：拆成「**纯 Float 递推算术 1 个函数**」+「**各模块自己读写自己的字段**」：
  - `pub type SmaMeanInput { SmaMeanInput(window_size: Int, held: Int, previous_mean: Option(Float), arriving: Float, leaving: Option(Float)) }`
    （5 个字段名全部来自现有 `sma.gleam:119-135` body 里已有的局部变量名 `window_size/window`、`held`、`previous_mean`、`arriving`、`leaving`，R102 用词一致。）
  - `pub fn sma_mean(input: SmaMeanInput) -> Float`：**1 参数、纯 Float 算术、零函数参数**；body 逐行转写现有 `sma.gleam:136-159` 三分支公式（`None` 上一根 ⇒ `arriving`；`held < window_size` 热身 ⇒ `(held*prev + arriving)/(held+1)`；满窗 ⇒ `(window*prev + arriving - leaving)/window`），**数学公式一个符号不改**。
  - `sma.sma_series` 目标签名：`fn(working_databar: DataBar, archived_databar: Option(DataBar), databar_dict: Dict(Int, DataBar), settings: SmaWindowSettings) -> DataBar`（4 参；保留 allowlist 行并注明 class B 离场根用途），body 算出 `arriving = working_databar.close`、`previous_mean`（按 `settings.series` 读上一根对应字段）与 `leaving`（`dict.get` 离场根的 `close`），调一次 `sma_mean(input)` 后直接在 `case settings.series` 五臂里写 `DataBar(..working_databar, sma_tiny: mean)` 等具名字段 —— **删掉 `mean_of`/`set_mean` 闭包对**。
  - KDJ 的 M（`kdj.gleam` 内）：KDJ **自己**用 `settings.kdj_m_period` 构造 `SmaMeanInput`（`arriving: k`、`previous_mean` 取 `archived_databar.m`、`leaving` 取离场根 `k`），调 `sma.sma_mean(input)` 后由 KDJ 自己写 `DataBar(..computed_databar, m: mean)` —— 不再把 `fn(b) { b.k }` / `fn(databar, value) { DataBar(..databar, m: value) }` 两个 setter/getter 闭包跨模块塞进 `sma.sma`。
  - **allowlist 效果**：`src/glibe/sma.gleam:sma` 一行随 `sma` 旧函数删除而**删掉**（`sma_series` 一行保留并更新理由说明）。调用点参数从 7 个降到 `sma_mean` 1 个 record。

### 5.3 `config.per_interval` tuple 与 `interval.all()` 处置（R114 已自裁采用方案乙）

- `config.per_interval` 返回 `#(SmaSeries, Int)`（`config.gleam:184`），把 `sma_for_bbm`（指标中心线归属）与 `branch_exit_leaf_size`（branch 结构归属）塞进一个无名二元组 ⇒ **R103 严禁无名数字/参数 tuple 的同类病**，允许清单里 `src/glibe/config.gleam:per_interval` 应删。按 R114 自裁方案乙，拆成两个各自穷尽 `case` 的总函数并彻底取代 Dict 表，`per_interval` 与 tuple 一并归零。
- owner `<**human:>`（`interval.gleam` `all()` 上方，原样保留）：*"这里的 Interval 明显是一个多变体type呀，也就是其他语言的enum，为什么使用方要用到他的list？这不是头上长头吗？"*
- 实测 `interval.all()` 在 `src/` 的全部读者（4 处调用、2 个目的）：
  - `config.default_settings` 两处 `list.map(interval.all(), ...)`：用列表去拼 `Dict(Interval, SmaSeries)` 和 `Dict(Interval, Int)`；
  - `config.at_interval`（:281）和 `config.covers_all`（:313）两处 `list.filter(interval.all(), ...)`：给 `Dict(Interval, X)` 表查缺键/列已有键（运行时校验 `Settings` 的两张 Dict 表齐不齐，配 `SettingsError`/`validate`/`Result`）。
  - 测试读者：`test/config_test.gleam:18-19`（断言 `list.length(interval.all()) == 9` 并遍历）。

**R114 自裁已选定方案乙**（原方案甲「保留 Dict 表仅拆 tuple」落选，仅留作背景；22-08 直接按乙执行）：
- **方案乙（采用 —— 总 `case` 函数，让编译器穷尽代替运行时查表校验；R114 AI 自裁）**：
  把两个随周期变化的值各写成一个总函数（Gleam 源码即配置，用户改配置就是改 `config.gleam` 字面值，`config.gleam:1` 自述 *"Gleam IS the config: no external data file, no parser"*）：
  - `pub fn default_sma_for_bbm(interval: Interval) -> MovingAverage`（穷尽 9 臂：现 `SmaMedium` ×7 ⇒ `MovingAverageMedium` ×7、`SmaSmall` 周 ⇒ `MovingAverageSmall` 周、`SmaTiny` 月 ⇒ `MovingAverageTiny` 月 —— 窗口选择规则照抄现 `per_interval` 一字不改）；
  - `pub fn default_branch_exit_leaf_size(interval: Interval) -> Int`（穷尽 9 臂：日级及以下 `40`、周 `8`、月 `2` —— 照抄现值）。
  - 两个函数都是穷尽 `case`：**第 10 个周期或漏写一个周期 = 编译错误**，`Dict(Interval, …)` 表、`interval.all()` 生产读者、`at_interval`/`present`/`covers_all`/`validate`、`SettingsError` 缺表/缺键错误**全部失去存在必要**。
  - `interval.all()` 生产读者归零 ⇒ 可删除 `all()`（或仅保留在测试辅助中列 9 个值做 codec 往返 —— 测试里直接写字面列表即可，不必占 `src/` 公共 API）。owner `<**human:>` 批注原文按纪律移存进 `interval.gleam` `////` 注明闭环，不丢失。
  - 连带简化（22-08 落地）：`Settings` 若只剩 `IndicatorSettings` 常量字段（去掉两张 Dict 表），`StructureSettings`（只包那一张 Dict）与 `for_interval`/`for_interval_default`/`default_settings`/`SettingsError` 等一并按编译器报错面收敛；**受影响旧测试**：`test/config_test.gleam` 与 `test/glibe/settings_ownership_test.gleam` 中钉 `Settings` Dict 表、`validate` 缺表 `IncompleteTable`/`UnknownInterval` 错误的断言整段替换为新契约测试（钉 `default_sma_for_bbm`/`default_branch_exit_leaf_size` 在 9 个周期上的原数值 —— **9 组数值一个不改**，删的是「表可能缺 key」这一伪前提测试）。allowlist 再删 `config.gleam:at_interval`、`config.gleam:covers_all` 两行。
- **方案甲（落选背景记录，R114 已不采用）**：保留 `Settings` 的 `Dict(Interval, …)` 用户表与 `validate` 完整性校验、仅拆 `per_interval` tuple 的保守路线；因 config 本就是 Gleam 源码字面值、穷尽 `case` 可在编译期保证 9 周期齐全，运行时 `validate` 属多余机制，故按「正确、清洁、严密、高效」四原则未选。

---

## 6. `interval.all()` 之外其它允许清单联动汇总

按本契约目标签名，22-06～22-08 完成后 `docs/SPLIT-TYPE-ALLOWED.txt` 预计变化：

| 变动 | 条目 | 触发批次 |
|---|---|---|
| **删除** | `src/glibe/config.gleam:per_interval` | 22-08（方案乙必删） |
| **删除** | `src/glibe/timeframe.gleam:calc_sma_series` | 22-08（2 参切片签名） |
| **删除** | `src/glibe/sma.gleam:sma` | 22-07/22-08（旧 7 参函数被 1 参 `sma_mean` 取代；`sma_series` 行保留并注明 class B 理由） |
| **删除** | `src/glibe/kdj.gleam:fold_window`、`fold_extrema`、`batch_window`（3 行） | 22-07（record 参数/返回后全部 ≤2 参且无 tuple） |
| **删除** | `src/glibe/desk_ingest.gleam:feed` | 22-08（改名 `ingest_sourcebar` 2 参无 tuple） |
| **删除（R114 已定方案乙）** | `src/glibe/config.gleam:at_interval`、`src/glibe/config.gleam:covers_all`（2 行） | 22-08 |
| 保留但更新理由说明 | `bollinger.gleam:band`、`sma.gleam:sma_series`、`kdj.gleam:kdj_stream`、`kdj.gleam:rsv_extrema` | 参数来自不同来源（工作根 / 上一根 Option / class B 离场根 Dict / KdjSettings 切片），不是把一个 record 拆开再拼回；在注释里写明 |

合计：确定删 **7 行**（29 → 22 或 20），KDJ 中 `#(Float, Int, Float, Int)` 归零；`branch.gleam:next_yang_branch` / `next_yin_branch` 两行的 6 参 + `#(Option, Option)` 返回值在 22-08 顺手审查（方向：参数收成 `branch` 自己的小上下文 record、返回值改带名字段的 record 并遵守 §1 `branch` 不反向 import `Timeframe`），若一并做掉 allowlist 再减 2 行（以 22-08 实测为准，不在本文预先报死）。

---

## 7. 被取代旧函数 / 旧类型 / 旧测试总清单（按批次执行，22-05 不动）

### 批次 22-06（`Action` 四态 + `DataBar.action` + 策略步）
- **取代/删除函数与类型**：`src/glibe/trading/signal.gleam` 整模块（`Signal`、`SignalBuy`/`SignalSell`/`SignalNoSignal`、旧 `to_string`/`from_string`）在迁移完全部引用后**删除文件**；`timeframe.gleam` 的 `strategy` 改名为 `apply_manual_strategy`（R95），私有 `manual_signal` 删除内联。
- **修改字段**：`DataBar.signal: Signal` → `action: Action`（若 Checkpoint B 批准字段改名；否则保留字段名 `signal` 改类型为 `Action`）；`api/sourcebar.gleam` 出生默认 `Watch`。
- **新 RED 测试**（test commit 在前）：
  - `action` codec 四态 `"buy"/"hold"/"sell"/"watch"` 往返、非法词 `"no_signal"`/`""`/`"call"` 全部 `Error(Nil)`（替换 `glibe_test.gleam:527-533` 旧断言）；
  - `apply_manual_strategy` 行为矩阵（手算钉死，无 `Hold` 猜测）：
    1. 识别 yang ⇒ `Buy`（无论上一根 action 是什么）；
    2. yang 退出 ⇒ `Sell`（无论上一根 action 是什么）；
    3. 非识别非退出 + 上一根 action = `Buy` ⇒ `Hold`；
    4. 非识别非退出 + 上一根 action = `Hold` ⇒ `Hold`（**连续两根 Hold 保持 Hold**）；
    5. 非识别非退出 + 上一根 action = `Sell` ⇒ `Watch`；
    6. 非识别非退出 + 上一根 action = `Watch` ⇒ `Watch`；
    7. 第一根（`archived_databar == None`）+ 非识别非退出 ⇒ `Watch`；
    8. **不查 `databar_dict` 证明**：构造一个 `databar_dict` 为空但 `archived_databar` 有值（或 `archived_databar` 的 `idx` 与 dict 键不一致）的 `Timeframe` fixture，断言结果跟着 `archived_databar.action` 走 —— 变异测试（把实现换成查 `databar_dict`）必红。
- **需同步构造字段的旧测试**（只改字段名/默认值，不改手算期望）：`22-04-PLAN.md` §2 已列全（`glibe_test`、`domain_steps_test`、`move_test`、`timeframe_steps_test`、`archived_databar_test`、`settings_ownership_test`、`leaf_test`、`branch_test`）；`domain_steps_test.gleam:415` 的 `quiet_bar == SignalNoSignal` 按 R112 补正改为 `Watch`（第一根/无 Buy-Hold 前提）；`sourcebar` 出生断言由 `SignalNoSignal` 改为 `Watch`。
- 同时 `DEAD-CODE-ALLOWED.txt` 中 `action` 的 `to_string` 在 22-06 GREEN 后被生产代码使用即可从清单移除（`check-dead-code.sh` 只查未登记的新候选、不报多余旧条目 —— 顺手删行保持清单干净）。

### 批次 22-07（KDJ `KdjHelper` + SMA 参数表契约落地）
- **取代函数签名**：`fold_window`/`fold_extrema`/`batch_window`/`rsv_extrema` 返回 `KdjHelper`；`sma.sma`（7 参）由 `sma_mean(SmaMeanInput)` + `sma.sma_series` 切片参数取代；`bollinger.band` 的 `settings` 参数类型由 `IndicatorNumbers` 改为 `BollingerSettings`（或保持 `BollingerSettings` 由 22-08 内管一起切 —— 为避免 22-07 与 22-08 互相卡编译，**统一切片参数替换放在 22-08 一次做，22-07 只做 KDJ `KdjHelper` record 化**，手算测试期望值一个数字不改）。
  - 修正任务切分依赖（防半截编译）：22-07 范围 = **KDJ `KdjHelper` record 替换 4 元 tuple**（KDJ 内部函数 + `kdj_step_test.gleam` 输入构造方式同步、期望不变）；SMA `sma_mean`/`sma_series` 与 BB `BollingerSettings` 切片随 22-08 内管统一替换落地，避免两个批次同时改 `IndicatorNumbers` 类型签名造成中间态编译撕裂。此调整写进 SUMMARY 并报备 Checkpoint B。
- 机制验收：跑 `check-split-types.sh`；把 `fold_extrema` 改回 3 参或返回 tuple 做变异测试，`rm -rf build/dev` 后证明机制/测试红（注意主项目禁 `rm -rf build` 是禁删整个 `build` 目录 —— 按 MEMORY 铁律**永不 `rm -rf build`**，改用 `rm -rf build/dev` 仅限 dev 子目录且确有必要时；GDLTDD 文档写的是 `build/dev`，遵守 MEMORY 全局约定不做 `build` 整删，变异测试用直接 `gleam test`/`bash scripts/check-split-types.sh` 不依赖删 build）。

### 批次 22-08（内管切片 + `databar_processing` 直管 + `desk_ingest` 薄路由）
- **新 RED 测试（test commit 在前）**：
  - `databar_processing` 直管端到端：同一串 fixture bar 在新旧直管下手算指标结果一致（沿用现有 `domain_steps_test`/`timeframe_steps_test` 手算期望）；
  - `databar_processing` 步骤类型形状测试：`List(fn(Timeframe, BranchSettings) -> Timeframe)` 等显式类型绑定；
  - `ingest_sourcebar` 路由测试：① gate 拒绝 ⇒ `Error(IngestErrorGateRejected(_))` 且 Desk 原样未变、无空 holder 残留；② `bar_admitted` 拒绝（七带乱序 bar）⇒ `Error(IngestErrorBarNotAdmitted)`，**不返回旧 `archived_databar` 冒充新根**（修 D1 的 RED）；③ 正常连续 3 根 ⇒ 三层 Dict 用各自身份钥匙读回、`idx` 连续、`Desk -> Desk` 纯值更新；④ `missing_broker` 只在 key 缺失时使用（已有 `Broker` 时原 `accounts`/`instruments` 不被种子值覆盖）。
- **删除清单**：`desk_ingest.feed`（被 `ingest_sourcebar` 取代）、`desk.broker_at`（0 调用方 + miss `todo`，连带删 `desk.gleam` `////` 与 `broker.gleam`/`instrument.gleam` `////` 里提 `broker_at` 的活叙述 —— 只改说明注释）、`timeframe.indicator` 包装函数、`IndicatorNumbers` type、`config.per_interval`、`interval.all()` 与 Dict 完整性校验一族函数（R114 已定乙）。
- 更新 `docs/SPLIT-TYPE-ALLOWED.txt`（删已合规行）与 `docs/DEAD-CODE-ALLOWED.txt`（清已接通条目），更新 `.planning/GDLTDD.md` 的 WAE 基线数字（`broker_at` 消除后基线 9 → **8**，全在 IB 文件，待 22-11c 归零）。

---

## 8. Checkpoint B 各设计取舍的技术依据（背景说明，非提问清单）

> 按 R113（owner 2026-12-30 03:44）：待裁决事项只写进专属 git 管理文档，不在对话中提，选项平列不预设推荐。
> 本节只保留各方案的技术利弊与证据，供审阅时对照；裁决不在这里收集。

1. **`interval.all()` 与 settings 表**：
   - 甲：保留 `Dict(Interval, …)` 表与 `all()`，只拆 `per_interval` tuple。与现有用户 settings Dict 形状一致；仍需运行时校验表覆盖所有周期。
   - 乙：`default_sma_for_bbm` / `default_branch_exit_leaf_size` 两个穷尽 `case` 函数取代 `Dict` 表与 `validate`，删 `all()` 在 `src` 的存在。config 是 Gleam 源码字面值，漏周期可在编译期报错，消掉 `at_interval`/`covers_all` 与 `SettingsError` 校验族（AI 分析依据，非 owner 原话）。
2. **`DataBar` 策略动作字段名**：甲 = 改 `action`（与 R112 analysis/trading 分层和 R102 字段名一致）；乙 = 保留字段名 `signal` 只改类型为 `Action`。
3. **last action 存放**：直读 `Timeframe.archived_databar.action`（AI 实测管道顺序下它是上一根已归档 bar、O(1) 字段直读、不触发 S2「需查 dict 才加字段」条件句）与在 `Timeframe` 上另加 last action 字段两案。
4. **KDJ 极值 record 名**：已由 R114 AI 自裁定名 **`KdjHelper`**（依据 R103 明文公式与 `Kdj ⇒ KdjHelper` 例子）。
5. **`kdj_d_period` 字段范围**：已从 `KdjSettings` 排除（`src/` 计算零读取）；是否连同 `IndicatorSettings` 字段及 `config_test.gleam:36`、测试 fixture 一并删除。
6. **交易部门账户字段缺口（事实记录）**：`BinanceAccount`/`IBAccount` 当前 0 字段，owner 数量规则（`glib/docs/RULINGS.md:2718`「现价购买 spy 半仓」）需要余额/持仓字段与比例参数。字段给出前，22-10 的手动价格过滤 `price_filter.check` RED→GREEN 不依赖账户字段可先做；`Buy`/`Sell` 改账户持仓的 body 待字段确定后填，不编数字假绿。
7. **骨架归属与命名背景**：`Action` 裸构造子 `Buy/Hold/Sell/Watch` 为 R112 已定；`desk_ingest` 薄路由与并入 `desk` 两案的归属依据见 §4（AI 分析引用 R50）；`ingest_sourcebar` / `IngestRequest` / `IngestError` / `AccountEntry` / `PriceCheckRequest` / `PriceCheckResult` 均非 owner 英文逐字（R47 读者/写者已写在各 `///`/`////`）。
