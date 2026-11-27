# glibe 剩余 model 部分 vs glib — 结构分析（2026-11-27）

基线：`clean-up-vu` @ `5a1ec03`，VU 层已删，23 个 `src/glibe/**/*.gleam`（含空 `glibe.gleam`）。
对照源：glib FROZEN（只读，`git log -1` 05da0d0 未动），逐模块读签名 + 关键 body + import 图。
方法：只报有 `file:line` 证据的项；"缺漏"必须证明有真实消费者，否则是正确省略（skill do_not：不臆造问题）。
每条结论标注 [确实]/[推断]。owner 逐字出处见 `docs/RULINGS.md`。

## 0. 对照前提：glib 有、glibe 没有的模块，多数是"正确省略"而非缺漏

先排除误报。按 import 图与调用者核实，glib 的这些模块在 glibe 没有对应，**不是缺漏**：

| glib 模块 | glibe 状态 | 判定依据 |
|---|---|---|
| `web/branch_view.gleam`、`web/server.gleam` | 删 | VU 层，owner 裁定整层丢弃（ISSUE §3）；`branch_stat`/`recognised_move` 在 glib 只被 `web/branch_view.gleam:94,126` 调用 |
| `trading/ingest.gleam` | → `desk_ingest.gleam` | 纯 `feed` 已归位（`desk_ingest.gleam:32`），glib 版混 web publish（`trading/ingest.gleam:163`） |
| `census.gleam`、`census_import.gleam`、`sourcebar_export.gleam` | 无 | 离线统计/导出工具，glib 里也不被任何 model 调用，只服务命令行报告 |
| `clock.gleam`（`now()`） | → `binance/rest.server_time` | 时钟是输出/边界投影（R30）；glibe 用交易所 server time 对齐取数窗口 |
| `domain/market.gleam` / `asset_class` / `exchange` / `market_rules` | 无 | R36 + RULINGS:810-846：三张目录表关系未定、零调用者（`get_asset`/`get_exchange`），禁止预先发明 Market |
| `execution/*`（market_time/price_checker/risk_manager/trading_state） | 无 | 交易执行/下单层，超出 R33 纯 `Desk→Desk` 值计算；非 model 核心 |
| `ffi_helpers.gleam`、`sourcebar` 的 codec/epoch/`period_end` | 无 | JS/web 边界（R15 无 JS target）；`bar_epoch_ms` 在 glib 自身都零调用者（只有注释 :58） |

结论：**23 个模块是 R33 纯 model 的完整范围**；上面这些不是被遗漏的 model。

## 1. 模块拆分对照（a: 完整性 / b: 与 glib 不同的地方）

### 1.1 glibe 与 glib 的模块对应关系

| glib | glibe | 差异性质 |
|---|---|---|
| `broker.gleam`（含 `BrokerId`） | `broker.gleam` + `id.gleam` | [确实] R50 owner 逐字 *"try put all id types in one file/module"*（`id.gleam:4-8`）— 集中 id，更优 |
| `domain/account.gleam`（含 `AccountId`） | `account.gleam` + `id.gleam` | 同上；`Account` 独立文件已是 owner R50 *"should be in its own file"*（`account.gleam:5-6`） |
| `domain/instrument.gleam`（含 `Symbol`） | `instrument.gleam` + `api/symbol.gleam` | [确实] R22/R28：Symbol 是 NAME、open set、provider native symbol 归 provider 自己；glib 的 6 构造器 provider 方言被 owner 明令删除（`RULINGS.md:521,618,646,4350`）— 更优 |
| `interval.gleam`（wire-code 构造器 MIN1/H1…） | `api/interval.gleam` | [确实] R21 构造器全名 + R24 wire 码只在 codec；glibe `Interval` 9 全名构造器（`api/interval.gleam:49-68`）— 更优 |
| `sourcebar.gleam` | `api/sourcebar.gleam` | [确实] R28 标准层 / provider 分离；glibe `SourceBar` 9 变体（`api/sourcebar.gleam:109-182`），字段名 `timestamp` 从 glib 的 `date` 改（R27）— 更优 |
| `signal.gleam`（顶层） | `trading/signal.gleam` | [推断] 位置不同但归属同为"signal 闭集"；glibe 放 `trading/` 下与 `DataBar` 写入关系一致（R39）。**无 owner 逐字要求改回顶层**，保留 |
| 无独立文件 | `move.gleam` | [确实] R51/R52 owner 逐字要求命名与概念分离（`move.gleam:5-27`）— 更优 |
| 无独立文件 | `desk_ingest.gleam` | [确实] VU 清理后纯领域 ingest 归位（09-01-PLAN Task 1），防止 VU 代码混入 model |
| `binance.gleam`（单文件） | `binance/kline.gleam` + `binance/rest.gleam` | [确实] R28 外部 bar shape（`BinanceKline`）与取数边界（`RestError`/`KlineWire`）两条归属，R80 一文件一归属 — 更优 |
| `ib.gleam` | `ib/sourcebar.gleam` | [确实] 只保留 5s→N 合成（owner 2026-11-13 逐字），glib 的 IB decode/parse 是取数边界、不在纯 model |
| `glibe.gleam`（组合根） | `glibe.gleam`（**空**，owner 指定将来放 app 的 main） | 本轮按 owner 口述补回一行注释（非逐字原文）；当前无代码 |

### 1.2 完整性结论（a）

- **model 核心链完整**：`Desk ▸ Broker ▸ Instrument ▸ Timeframe` 四层各自的 type + 读写对齐全（`desk.gleam:58-84`、`broker.gleam:46-94`、`instrument.gleam:93-172`、`timeframe.gleam:118-163`）。
- **指标集完整**：glibe `DataBar` 字段覆盖 glib `databar.gleam:40-77` 的全部测量字段（`databar.gleam:83-164`），owner 2026-11-23 逐字 *"所有技术指标，glib有的，你不能残缺不全"* 已落实。
- **类型闭集完整**：`Interval` 9 构造器 ↔ `SourceBar` 9 变体 ↔ `Instrument.timeframes` 9 key，一处加构造器其余两处编译报错（R13，`api/interval.gleam:75-87`、`api/sourcebar.gleam:206-218`）。
- **没有任何 model 函数缺 body**（`grep todo/panic src/` 全为文档文字，无实际 `todo` 表达式）。

## 2. 真正需要更正 / 清理的项（c）— 逐条 file:line 证据

以下不是"缺漏"，是现存代码里**确实**的问题。每条都有 file:line 与 handling。

### C1. `<**human: …**>` 残留的 owner review 问句（4 处，2 处同类）

`src/glibe/id.gleam:51`、`:57`、`src/glibe/databar.gleam:169`、`src/glibe/api/sourcebar.gleam:192-196`、`src/glibe/api/interval.gleam:121`。

- 这些是**未决的 owner 提问/建议**混入活动代码 `///` 文档，R83 要求活动文档只正面陈述；而且 `api/symbol.gleam:25` 已明确 *"earlier skeleton 的 `<human:>` notes 是 PSEUDOCODE / examples，不是 decisions"*。
- 处置分两类，不能一刀切删除：
  - **已落实的问句 → 改成正面陈述**：`id.gleam:51/57`（名字已是 `string_to_broker_id`/`string_to_account_id`，owner 建议已采纳）；`databar.gleam:169`（`bars_listed` 已按 head.idx+1 实现，`timeframe.gleam:568-575`，owner 提醒已落实）；`api/sourcebar.gleam:192`（label 已用 `of sourcebar:`）；`api/interval.gleam:121`（名字 `sourcebar_closed` 已经 owner 2026-11-15 命名裁定，RULINGS:2829-2843）。把这些问句改写为其答复的正面陈述。
  - `api/symbol.gleam:25` 那处是**解释历史**的陈述，保留（它说明为何旧 note 不是决策，本身是正面陈述）。

### C2. `config.gleam` 的 `Settings` type 定义在文件末尾（摆放位置错误）

`src/glibe/config.gleam:281-283` 定义 `pub type Settings`，但在 `:118 default_settings()`、`:171 for_interval` 已经把 `Settings` 当参数/返回类型使用。Gleam 允许前向引用（编译通过），但 R19 doc-first 规定顺序是 `//// → types → 带 /// 的签名 → todo → 测试 → body`（`gleam-core.md` §14），且 glib `config.gleam:192` `Settings` 与 `SettingsError` 相邻、在所有函数之前。这是"type 摆放位置"的真实错误：**把 `Settings` 移到 `SettingsError`（:108）之后、`default_settings`（:118）之前**，与 `SettingsError` 相邻。

### C3. `glibe.gleam` 空文件的注释（本轮已处理，非遗留）

上一轮 VU 清理我把 owner 新建的 `src/glibe.gleam`、`src/plushie_view/`、`src/plushie_update/` 误判为"占位垃圾"删除。本轮已恢复：三个路径存在，`glibe.gleam` 补回一行注释并标注"按 owner 口述恢复、非逐字原文"（owner 2026-11-27 09:23 *"glibe.gleam 原本有我注释，一句话，你将来的app的main放在这个文件中"*）。`plushie_view`/`plushie_update` 的 README.md 按 owner 指示**本轮不填**（"将来要分别去填写"）。这是流程错误记录，不是代码缺陷。

## 3. 与 glib 不同、但**有道理/更优**、不得"仿照 glib 纠正"的项（b 的前半）

重申以免误改（每条都有 owner 逐字或 R 编号）：id 集中（R50）、Symbol 单构造器（R22/R28）、构造器全名（R21）、源码字段 `timestamp`（R27）、Move 命名类型（R51/R52）、指标在 `indicator.gleam`（owner 11-23）、`bar_admitted` 作为显式管道步（UC-60，glib 内联在 `databar_processing`）、IB 合成在 provider 模块（R28/R50）。这些**不是**错误。

## 4. "真正多余"判定（c 的后半）— 有证据，不臆造

用户要求区分"备用"与"完全没用"。逐调用者核实：

- **零 src 调用者但被测试/边界需要的 → 保留**（有明确将来消费者）：
  - `id.broker_id_to_string` / `account_id_to_string`：`test/glibe_test.gleam:556-558` 测 codec 两向；owner 2026-11-14 点名补的缺失一半（`id.gleam:15-17`）。保留。
  - `config.describe_error`：`test/config_test.gleam:117`；错误呈现 boundary。保留。
  - `api/symbol.string_to_symbol`：fixture + 测试构造 key（`test/fixture.gleam:84` 等）。保留。
  - `binance/rest.decode_server_time` / `server_time`：`fetch_klines` 用 server time 对齐（`rest.gleam:263,284`）。保留。
  - `compose_ib_realtime_bar` + `ib/sourcebar.five_second_to_*` + `Timeframe.growing_target_sourcebar`：src 内只有定义和注释引用，生产调用者=0，仅 `test/glibe_test.gleam:906` 调用。**这是 owner 逐字明确设计的领域能力**（`ib/sourcebar.gleam:20`、R28），IB 实时源接进来时就是这个入口，属"备用（有明确消费者的设计）"，**不是完全没用**，保留，不删除。
- **glib 有而 glibe 无、且 glib 自身也零调用者的 → 正确省略，不是删除对象**：`bar_epoch_ms`（glib 只有注释 :58）、`branch_stat`/`recognised_move`（只服务已删的 web 视图）、`interval.period_end`/epoch 对（JS/web 边界，R15）。已在 §0 列出，无需"补回再删"。
- **结论：本次没有发现"完全没用、应删除"的 model 函数或模块**。C1/C2 是更正/摆放问题，不是删除问题。不臆造清理项。

## 5. 与本次分析无关但需记录的偏差

- 上一轮我把用户新建的三个路径当垃圾删了（C3），本轮恢复；这是操作错误，已在工作日志如实记。
- `deprecated/glibe_web/` 是用户第 7 步指定要清理的独立项，与 model 分析无关，在清理计划里单独处理。
