# MVU 清理分析 — glib / try_plushie 对照 + glibe 混入代码（2026-11-27）

Owner 指令（2026-11-27）：清理 glibe 的 VU 部分，仅保留干净的 model（含 timeframe 等 module）。
本文件落实其中的分析步骤：① glib / try_plushie 的 MVU 划分"正确与不正确"逐条记录；
② 对比二者，列出 glibe 混入 model 的 VU 代码，全部列入删除/归位清单。

**证据规则**：每条判断给出 `文件:行号` 与该行原文。glib FROZEN，只读。
glib 的 `docs/` 是禁用散文（R38/R42），本分析只引用其**源码**。

---

## 1. 判据：什么是 MVU 的 M / V / U

一手定义（`docs/ISSUE-2026-11-26-gui-rewrite.md:54`，引 Elm 官方）：
- Model — the state of the application
- Update — a way to update your state based on messages
- View — a way to turn your state into HTML

Owner 对本项目的裁决（`ISSUE:57-58`）：**view 是把 state 变成呈现的函数，不是状态容器**；
`Desk` 作为唯一 model 与之同构；把图形状态藏进 widget、再用自造通道送回 view 是错的。

由此得到清理的三条硬判据：
- **M（保留）**：领域状态与纯领域读写/计算（Desk ▸ Broker ▸ Instrument ▸ Timeframe、DataBar、
  SourceBar、指标、leaf/branch/move、identity codec、config）。纯值、无 widget/无 Node/无 stream。
- **V（删除）**：把状态变成呈现的函数——`Node`/`ui.window`/`PropValue`/shape 构造、view-model 投影。
- **U（删除，除纯领域部分归位）**：接收消息改写状态的逻辑——`Event` 分支、`command.stream`、事件路由、
  viewport/mouse/dragging 变更、把领域值喂给图形的 ingest 编排。

---

## 2. glib 的 MVU 划分（正确 / 不正确）

glib 是 CLI + Mist/Wisp web（ISSUE §R24：web 仅 AI demo），不是 plushie App。它的 M/V 边界仍有参考价值。

### 2.1 正确的部分

| # | 做法 | 证据（源码行） |
|---|------|----------------|
| G1 | **领域层不 import view**：`timeframe.gleam` / `desk.gleam` / `databar.gleam` 等纯领域模块不含任何 `web`/JSON/Node 依赖。 | `glib/src/glib/timeframe.gleam`、`desk.gleam` 全文无 `import glib/web`；领域注释只陈述"view projection reads it"（如 `desk.gleam:34`）。 |
| G2 | **view-model 是独立模块且位于 `web/`**：`branch_view.gleam` 把 `DataBranch` 投影成页面要的四根 bar + 两段 move，且明说"The Model is not shaped by what the View wants to draw"。 | `glib/src/glib/web/branch_view.gleam:1-6`；`branch_for:29`、`branch_json:112`、`listed_branches:132`。 |
| G3 | **投影不二次编码模型事实**：删掉过时的 `BranchMark`（四个位置的副本），`branch_json` 直接读 `start_bar/end_bar` 的 `idx`。 | `branch_view.gleam:8-12`、`:121-126`。 |
| G4 | **测量值来自领域自身**：`(P&L, Bars)` 走 `branch.branch_stat` / `branch.recognised_move`，不在 view 里另算百分比。 | `branch_view.gleam:64-85`（`move_pair_json`）、`:91-96`（`start_end_move`）。 |
| G5 | **feed 只做投递，治疗归领域**：`ingest.feed` 把 `SourceBar` 交给 `sourcebar_gate` → `databar_processing` → `working_databar_archived`，不做数据加工。 | `glib/src/glib/trading/ingest.gleam:1-9`、`:57-71`。 |

### 2.2 不正确的部分（对照用，glibe 不得继承）

| # | 问题 | 证据（源码行） |
|---|------|----------------|
| G6 | **`trading/ingest.gleam` 混入了 view**：`import glib/web/branch_view`、`import glib/web/server as web`，且 `run`/`run_offline`/`publish` 直接调 `web.publish_databars` / `web.publish_branches`。领域 feed 模块与 view 发布同处一文件。 | `ingest.gleam:24-25`（import）、`:104-110`、`:138-145`、`:163-175`（`publish` 函数体）。 |
| G7 | **view 的概念渗进领域注释**：领域模块反复以"a view projection reads it"描述字段，模型说明依赖 view 读者。 | `branch.gleam:7,59,169,182,201`；`leaf.gleam:118`；`move.gleam:63`；`databar.gleam:28,183`。 |
| G8 | **composition root 混 `@external` JS 与 CLI 分派**：`glib.gleam` 把六个 JS FFI 与十多个 CLI 分支写在一个文件。 | `glib/src/glib.gleam:19-54`（FFI）、`:73-340`（main 分派）。 |

**对 glibe 的结论**：G1–G5 采纳；G6–G8 明确不继承——领域模块不得 import view，不得在领域 feed 里发 view。

---

## 3. try_plushie 的 MVU 划分（正确 / 不正确）

try_plushie 是 plushie 技术实验室（gl-center 第 5 条规则），只学 plushie 能力/库选型，**不学交易分析**。

### 3.1 正确的部分

| # | 做法 | 证据（源码行） |
|---|------|----------------|
| T1 | **chart 状态在 model**：`ChartModel` 持有 `tf: Timeframe`、`chart`、`viewport`、`mouse`、`dragging`、`menu_open`。 | `try_plushie/src/try_plushie.gleam:95-123`。 |
| T2 | **push 时只翻译这一根**：`push(chart, archived)` 当场生成这一根 shapes，不遍历累积 list；`view_layers` 只包一层 affine。 | `fusion_view.gleam:57-59`（注释）、`:143`（push）、`:166`（view_layers）、`:217-230`（affine group）。 |
| T3 | **carried count**：`chart_len` 从包读取，view 不重算。 | `fusion_view.gleam:128-131`；`try_plushie.gleam:433,459`。 |
| T4 | **一个 App 一个 model**：`app.simple(chart_init, chart_update, chart_view)`；`update` 写 model，`view` 只读。 | `try_plushie.gleam:153-159`（app.simple）、`:268-384`（update 改 ChartModel）、`:430-467`（view 只读）。 |
| T5 | **viewport 数学在图表模块**：`zoom_step`/`pan_step`/`zoom_at`/`pan_by_pixels` 由 `fusion_view` 提供，view 只组装。 | `fusion_view.gleam:254,277,295,317`。 |

### 3.2 不正确的部分（已由 ISSUE 裁定，glibe 不得继承）

| # | 问题 | 证据 |
|---|------|------|
| T6 | **每窗口一个 App**：`main` 起三个 `plushie.start`（BTC/SOXL/Desk），各自 runtime + renderer + model 副本。官方正解是一次 `start` + `view` 返回多个 `ui.window` 共享一个 model。 | `try_plushie.gleam:773-794`（main 三次 start）；`ISSUE:23-28,108-109,177-178`（裁定）。 |
| T7 | **窗口切换靠自造具名邮箱 + 私有 signal**：`switch_name: Name(SwitchMessage)` 进 model，`window_switch.request_switch` 发消息，`Timer` 里判 `is_focus_signal`。 | `try_plushie.gleam:117-121`（model 字段）、`:302-314`（Timer 分支）；`window_switch.gleam`。 |
| T8 | **model 混入 view 产物**：`ChartModel.chart: fusion_view.Chart` 直接持图形模块类型；`feed_status: String`、`error: Option(String)` 是呈现文字。 | `try_plushie.gleam:101-110`。 |
| T9 | **Desk 被降为静态展示 App**：`desk_app` 只显示结构，`desk_view` 里 `render_brokers`/`render_instruments`/`render_timeframes` 把领域 Desk 递归投影成 Node。 | `try_plushie.gleam:531-534`（DeskModel）、`:602-634`（desk_view）、`:701-756`（render_*）。 |

**对 glibe 的结论**：T1–T5 采纳；T6–T9 明确不继承——尤其 T8 提示 glibe 的 `app/model.gleam` 里四类 `*_pv` 缓存、viewport/mouse/dragging 属 VU 状态，须随 VU 删除，不得当作领域 model 保留。

---

## 4. glibe 混入 model 的 VU 代码（步骤 3：全部列入删除/归位）

对比上面 G/T 两栏，逐个文件判定。判定口径：文件是否 import `plushie` / `bar_stream_chart` / `glibe/app`，或是否构造 `Node`/`PropValue`/`ui.window`，或是否处理 `Event`/`command.stream`。

### 4.1 src 层 — 纯 VU（全部删除）

| 文件 | VU 证据（`文件:行号`） | M 成分（须归位，见 §4.3） |
|------|------------------------|---------------------------|
| `src/glibe.gleam` | `plushie.start` + `app.simple(engine.init/update/view)`（`:24-28`）、`main` sleep_forever（`:35-40`） | 无 |
| `src/glibe/app/engine.gleam` | 四个 MVU 回调适配，delegates to mutate/view（`:24-47`） | 无 |
| `src/glibe/app/input.gleam` | `stream_tag` wire（`:20`）、`BarArrived` 输入 wire 值（`:25-27`） | 无（wire 值，非领域） |
| `src/glibe/app/view.gleam` | `ui.window`/`ui.canvas`/`PropValue` 组装（`:35-124`）；`key_of_window` 事件路由（`:56-65`） | 无 |
| `src/glibe/app/chart_view.gleam` | `SpecShape → PropValue` 翻译（`:70-116`）；plushie shape 构造 | 无 |
| `src/glibe/app/mutate.gleam` | `Event` 分支（`:86-125`）、viewport/mouse/dragging 变更（`:93-201`）、`push_bar` 生成并携带 PV（`:274-304`）、`@external identity` + `Dynamic`（`:52-56`） | **`ingest`（`:240-269`）是纯 Desk→Desk 领域逻辑**——须归位到领域层 |
| `src/glibe/app/model.gleam` | `ChartState` 的四个 `*_pv: List(PropValue)`、`viewport`、`mouse`、`dragging`（`:51-63`）；`DashboardModel(charts: Dict(ChartKey, ChartState))`（`:68-70`） | ChartKey 里的 BrokerId/Symbol/Interval 是领域类型，但 ChartKey 本身是图形键，随 VU 删除 |
| `src/glibe/live_feed.gleam` | `command.stream` work、`emit(Dynamic)`（`:45-99`）；import `glibe/app/input`、`glibe/app/model`（`:31-32`） | `newer_than`/`advance_boundary`（`:117-146`）、`describe_live`（`:152-161`）是纯函数，但服务于 VU 输入边界；随 VU 删除（对应测试已删） |

### 4.2 test 层 — 已删（步骤 1，提交 `99ed0e7`）

`engine_shape_test` / `engine_stream_test` / `engine_interaction_test` / `live_feed_test`，均 import plushie 或 VU 模块。

### 4.3 须归位到 model 的 VU 内纯领域代码

**唯一一处**：`mutate.gleam:240-269` 的 `ingest(desk, arrived) -> Result(#(Desk, DataBar), Nil)`：
- 它只调用 `desk.broker_at` / `broker.instrument_at` / `instrument.timeframe_at` /
  `config.for_interval_default` / `timeframe.sourcebar_gate` / `timeframe.databar_processing` /
  `instrument.put_timeframe` / `broker.put_instrument` / `desk.put_broker`——全是领域读写对（R50）。
- 无 `Event`、无 `Node`、无 `PropValue`、无 `Dynamic`、无 `Command`：纯 Desk→Desk（R33）。
- 与 glib 对照：等价于 `trading/ingest.gleam:57-71` 的 `feed`（投递 + `databar_processing`），
  但 glibe 版还做了三层 put 回写，属于领域写入，应留在领域侧。

**归位方案**：把 `ingest` 的纯领域主体提取到一个领域模块（拟 `src/glibe/desk_ingest.gleam`，
命名按 R80/R81 以所有权关系命名，待计划确认），去掉 `BarArrived`（VU wire）参数，
改为领域参数 `#(BrokerId, Symbol, Interval, SourceBar)` 或逐参数，供领域侧测试。
VU 层删除后该函数无调用方，但领域层仍需保留这一能力——"不得误删 model 代码"。

### 4.4 错误的 VU 相关文档描述（删除）

| 位置 | 内容 | 处理 |
|------|------|------|
| `test/glibe_test.gleam:359` | 注释提到 `desk_model_represented_test` shape (`try_plushie`, …) | 该测试本身是领域 model 测试，保留；只删/改写这句引用 VU 实验室的注释 |
| `src/glibe/app/*` 全部 `////` 头注释 | "STRICT MVU LAYERING"、"implements 08-0x"、"READS/WRITES …" | 随文件删除 |
| `src/glibe/live_feed.gleam` 全部 `////` 头注释 | "input side of the ONE App's command.stream"（`:1-18`） | 随文件删除 |
| `docs/ISSUE-2026-11-26-gui-rewrite.md`、`docs/HANDOFF.md`、`.planning/GDLTDD.md`、`ROADMAP.md` | Phase 08 GUI rewrite 的计划/裁定文字 | **保留**（历史裁定与 owner 原话，R38 禁止改写历史；清理报告里说明它们记录的 VU 已被本次删除） |

### 4.5 保留（纯领域 model，不得误删）

`account`、`api/interval`、`api/sourcebar`、`api/symbol`、`binance/kline`、`binance/rest`、
`bollinger`、`branch`、`broker`、`config`、`databar`、`desk`、`ib/sourcebar`、`id`、`indicator`、
`instrument`、`kdj`、`leaf`、`move`、`sma`、`timeframe`、`trading/signal`。
这些模块的 `view` 字样均为 R20/R30 归属陈述（见 §4 扫描结果），不是 VU 代码。

保留测试：`binance_rest_test`、`branch_test`、`config_test`、`domain_steps_test`、`glibe_test`
（改一句注释）、`leaf_test`、`move_test`、`sma_test`、`timeframe_steps_test`、`fixture`。

---

## 5. 清理后的预期状态

- `src/` 只剩纯领域模块 + `desk_ingest`（归位后的纯领域 ingest）；无 plushie / bar_stream_chart / app / live_feed。
- `test/` 只剩领域测试；`gleam test` 全绿。
- `gleam.toml` 的 `plushie_gleam` / `bar_stream_chart` 依赖与 `plushie_rust_version` 是否删除，见清理计划（无 VU 代码后这些依赖应移除，但需确认领域层不引用）。
- 门禁：`gleam format --check`、`gleam check`、`gleam build --warnings-as-errors`、`gleam test`、`gleam docs build`、`gleam export package-interface` 全 0。
