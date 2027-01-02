# glibe 整体架构设计（先整体架构，后细节实现）

> **权威输入（owner law）**：`docs/RULINGS.md` R116（owner 2027-01-01 11:31 七条逐字原话），
> 特别是第 6 条（UI 采用 Plushie，先遣项目 `try_plushie` 已验证，自制 `bar_stream_chart` 可用）
> 与第 7 条（继续 PDCA 从大到小，整体架构搭好之前不深入细节；已有细节非必要先原样保留）。
>
> **本文边界**：只定义层、边界、模块归属、数据流、进程拓扑与缺失骨架清单。
> **落地状态（2027-01-01 22-15 更新）**：L5 第一批三模块骨架与 body 已按 owner「按照你的规划继续」授权在 22-15 完成 Step B → RED → GREEN（`bddcf63`，225 passed）；L1/L3/L4 细节 body 仍遵守 R116.7 原样保留。下文初版时「本文不改 `gleam.toml`、不新建骨架源码文件」仅指设计文档本身不代写代码，对应落地已在 22-15 单独成批执行并记 `22-15-SUMMARY.md`。
> 既有更细设计参考：`docs/DESIGN-2026-12-07-top-down-app-structure.md`（S1–S12）、
> 总纲 `.planning/phases/22-top-down-rebuild/22-00-MASTER-PLAN.md` §3/§5、
> `docs/BEAM-RUNTIME-AND-RESOURCE-POLICY.md`（BEAM 进程与 CPU/GPU 资源政策）。

---

## 1. 一句话总纲与六层边界图

- **根值（S1/R33）**：`Desk` 是唯一顶层领域值，纯 `Desk` 内部流转；纯领域是 `Desk → Desk`（或 `Result(Desk, E)`）的值变换，无 actor、无 clock 比较、无 IO、不 import provider 类型、不 import UI 库。
- **六层单向边界**（上层只看下层契约，下层绝不反向 import 上层）：

```
L6 组合根与 BEAM 进程拓扑  src/glibe.gleam (main) + BEAM 进程/监督者（域外接线）
        │  读取/驱动，纯值消息或函数调用
        ▼
L5 UI 输出边界（Plushie）   Plushie app Model–update–view + bar_stream_chart + View 纯投影
        │  只读 Desk/Timeframe/DataBar（输出投影，R30）；域不 import Plushie/chart
        │  （与 L5 并列的另一条输出：分析 Action / branch 进出信息 ── 见 L4 交易边界）
        ▼
L4 交易边界（按 broker API） price_filter（手动先拦）+ 各 broker 自己的下单/账户 API 适配
        │  只消费领域事实（Action / branch enter_bar/exit_bar），不产生通用 Order 抽象
        ▼
L3 纯领域 holder 树与管道   Desk → Broker → Instrument → Timeframe（外管 + 内管直管）
        │  Timeframe 内算 indicator → leaf → branch → action
        ▼
L2 标准 SourceBar 门与 Timeframe 入口  sourcebar_gate → sourcebar_ingested（Timeframe 层）；根 Desk 合并 = src/glibe/desk.gleam merge_timeframe（main 循环内串行调用）
        ▲  只收标准 SourceBar（9 变体）；provider 原生类型到 L1 为止
        │
L1 数据源各自边界           Binance（REST klines / WS kline） · IB（5s realTimeBars / 历史 / 21 变体合成）
        │  源侧完结判定（R115.2）+ 必要的源侧合成（IB）+ 转标准 SourceBar
        ▼
L0 外部真实世界             Binance Spot REST/WS ｜ IB TWS socket ｜ ETF 录制文件回放 ｜ Plushie 窗口事件
```

**六层职责要点（每条带出处）**：

1. **L1 provider 边界**：
   - 原生 bar 类型反映源真实形状（R108）：`BinanceKline`（REST 9 变体）、`BinanceRealtimeKline`（WS）、`IbSourceBar`（21 变体，`ib/sourcebar.gleam:173`）。
   - **完结判定先看 provider API**（R115.2，22-14 已落地规则）：Binance WS 用官方 `k.x`（`is_closed`）；Binance REST 按 `close_time` + `serverTime` 过滤；IB 5s 契约每根交付即走完，大周期由源侧 `ib/sourcebar.accumulate` 按桶边界拼装；ETF 回放继承录制时已 gate 的根。**系统时钟比较仅最后办法**。
   - **22-14 硬契约**：IB `keepUpToDate=True` 的 `historicalDataUpdate` partial 快照**严禁直接喂 `sourcebar_ingested(..)`**（已写在 `src/glibe/ib/sourcebar.gleam` `////`）。
   - provider 类型在各自模块内转成标准 `SourceBar`：`binance/kline.to_sourcebar`（`:264`）、`binance/kline.realtime_kline_to_sourcebar`（`:562`）、`ib/sourcebar.to_sourcebar`（`ib/sourcebar.gleam:398`）。
2. **L2 门与 Timeframe 层入口（22-18 归位，R120/R120.2）**：
   - `timeframe.sourcebar_gate`（`timeframe.gleam`）：无状态纯门，拒 `closed == Some(False)`（`SourceBarRejectionNotClosed`）与 OHLCV 不合格（`SourceBarRejectionUnqualified`），放行 `Some(True)` 与 `None`。
   - **R119 定位（owner 2027-01-01 19:38）**：单根 bar 处理主路径直接定位在 **`Timeframe` 层**——先 `timeframe.sourcebar_gate(sourcebar)` 再 `timeframe.sourcebar_ingested(tf, qualified, emit)`（`timeframe.gleam:391`），不每次惊动顶层 `Desk`（owner：*"比如Desk，需要惊动Desk吗？…一个timeframe的变化，相对于instument来说，是他的一组 timeframe_dict 之一变动了"*；本仓该 dict 字段名即 `Instrument.timeframes`）。
   - **22-18 退役旧 `desk_ingest` 薄路由（R120/R120.2）**：22-05 AI 方案乙的 `desk_ingest.ingest_sourcebar(desk, IngestRequest(..., sourcebar, missing_broker), emit)` 把 SourceBar 与 holder 接生硬塞进 `Desk -> Desk` 入口、并用 `expected_idx` 查 `databar_dict` 猜准入，已在 22-18 作为被取代设计删除（`ingest_sourcebar` 登记 `DELETED-SYMBOLS.txt` 防复活）。替代关系：SourceBar 业务在 `Timeframe` 层（`sourcebar_gate` + `sourcebar_ingested`），算完的 `Timeframe` 槽位经 `TimeframeSlotUpdate` 消息送回 `main`，由组合根纯函数 `merge_timeframe(desk, update) -> Result(Desk, MergeError)` 只做 `put_timeframe → put_instrument → put_broker` spine 写回（无 gate、无 `missing_broker`、零 `databar_dict` 查询）。
3. **L3 纯领域 holder 树与管道**：
   - holder 树：`Desk.brokers: Dict(BrokerId, Broker)` → `Broker`（`BinanceBroker`/`IBBroker`，带各 provider 自己的 `accounts`，R85/R86）→ `Instrument.timeframes: Dict(Interval, Timeframe)` → `Timeframe`。
   - 身份在 holder 的 Dict key，不在子 record 字段（R37/R23）；`Timeframe` 无 `interval` 字段。
   - **外管** `sourcebar_ingested(tf, sourcebar, emit)`：`sourcebar_to_databar` → `databar_processing` → `working_databar_archived(emit)`（R95 三步顺序不变）。内管 `databar_processing(tf)` 保持单参数纯函数（R95）；末步 `working_databar_archived(tf, emit)`（`timeframe.gleam:808`）在归档完成时内部 `emit`（R119）。
   - **内管** `databar_processing`（`Timeframe -> Timeframe` 一条直管，无 `indicator` 全包层，22-08 已落地）：
     `5 × calc_sma_series` → `calc_bb` → `calc_kdj` → `bar_admitted`（调 `indicator.single_bar_test`）→ `leaves` → `branches` → `apply_manual_strategy`。
   - 步内只读自己 slice（`SmaWindowSettings`/`BollingerSettings`/`KdjSettings`/`BranchSettings`，R46 `Timeframe` 不存 settings）；上一根指标/极值/action 直读 `archived_databar`（R110/R112）。
   - 指标与结构模块：`sma.gleam`（`sma_mean` O(1) 递推）、`bollinger.gleam`（流式 Welford）、`kdj.gleam`（`KdjHelper` 一次 fold 双极值，写 `rsv`/`k`/`d`/`j`/`m`）、`leaf.gleam`、`branch.gleam`、`move.gleam`、`action.gleam`（`Action { Buy, Hold, Sell, Watch }`，四态闭集，R112）。
   - **手工 strategy 从简**（R116.2）：不花精力，只看 `YangBranch` 的 `enter_bar` / `exit_bar`（或其 `idx`）。现有 `apply_manual_strategy` 细节先原样保留，到 GDLTDD 细节期再按本条去掉整 `DataBar` 作 key 的 `yang_branch_dict` 查找。
4. **L4 交易边界（严格按 broker API，R115.1）**：
   - **已落地**：`trading/price_filter.gleam` `check`（22-10 GREEN）：手工下单前纯价格把关，buy `price <= reference_cma * (1 + tolerance)`、sell `price >= reference_cma * (1 - tolerance)` 静默（`PriceCheckSilent`），否则要语音确认（`PriceCheckVoiceConfirmation`）。播音由调用方/UI 侧负责，纯函数不播音。
   - **输入信息**：自动路径消费分析产出的 `Action`；手动路径用 branch 的进出 bar（owner R11 与 R116.2）。具体下单请求/撤单/回报/账户持仓字段**一律来自 Binance 官方 API 研究（22-13）**，参考 seib 与 ibOptions 的真实交易实现；**禁止预抽象通用 `Order`/`Fill`/`AccountEntry`**（「这不是 OOP」）。
   - 现有 `trading/trading_management.gleam` 的 `AccountEntry` / `account_entry_applied` 按 R115.1 暂停填体（3 条 WAE 挂账），22-13 裁定去留；IB 账户/交易细节同样等各自 provider 接线期，不提前展开。
5. **L5 Plushie UI 输出边界（R116.6，本次正式纳入整体架构）**：见 §2 专节。
6. **L6 组合根与 BEAM 进程拓扑**：见 §3 专节。`src/glibe.gleam` 是 owner 指定的 app `main` 落点（owner 2026-11-27）与唯一根 `Desk` 的持有处（owner R120.1，2027-01-01 19:52）；22-18 落地 `main` 持有根 `Desk` 串行合并；22-20（R120.4，取代 22-19 短暂拆出的 `desk_runtime`）定案：`TimeframeSlotUpdate`/`MergeError`/`merge_timeframe` 归 `src/glibe/desk.gleam`，私有 `desk_loop` 邮箱循环归 `src/glibe.gleam` 紧邻 `main`（同进程尾递归共享 `main` 邮箱）；BEAM `process.spawn` 不禁止（R121，owner 明确禁的是 Node.js `spawn`）。外部 provider 泵 / Timeframe worker spawn 与 Plushie 多实例挂载待后续 L6 进程泵接线。

---

## 2. L5 UI 输出边界设计（Plushie + `bar_stream_chart`）

### 2.1 已核实的先遣与包事实（全部本机查证）

- **先遣项目**：`/Users/jk/gits/hub/tools_ib/try_plushie`（`target` 默认 `erlang`，无 JS）。
  - `gleam.toml` 用 hex 包：`plushie_gleam >= 0.6.0 and < 1.0.0`（`plushie_rust_version = "0.7.1"`）、`bar_stream_chart >= 1.2.0 and < 2.0.0`。
  - `manifest.toml` 实证两者均来自 **`source = "hex"`**：`plushie_gleam 0.6.0`（依赖 `gleam_erlang`/`gleam_json`/`gleam_otp` 等 BEAM 库）与 `bar_stream_chart 1.2.0`（本地仓库 `/Users/jk/gits/hub/tools_ib/bar_stream_chart` 已迭代至 `1.2.1`）。
  - App 形态：`try_plushie/src/try_plushie.gleam:133-153,538-553,773-805` 实证使用 `plushie/app.simple(...) |> app.with_subscribe(...)`、`plushie.start(application, opts)`（其中形参名 `application` 为 try_plushie 源码原名，实参是 Plushie `App` 描述值，**不是** Elixir `Application`）、多窗口 `Instance` 与 `window_switch` 具名进程切换；UI 消息/命令在 BEAM 进程里流转。
- **GPU / CPU 分工已有 owner 原话**（`docs/BEAM-RUNTIME-AND-RESOURCE-POLICY.md` §1 第 2 条，owner 2026-12-08）：*"plushie会用gpu，glibe的分析计算部分，代码没有显式使用gpu计算。"* ⇒ Plushie 渲染走 Rust 侧 GPU；glibe 分析计算纯走 BEAM/CPU，两者进程/边界分离，符合用户 CPU 百分比上限与 GPU 保留政策。
- **`bar_stream_chart` 与 `glibe` 的天然契合点（本次逐字段核对发现）**：
  - `bar_stream_chart` 是纯 Gleam 库（只依赖 `gleam_stdlib`），**不 import 任何 glib/glibe 或 plushie 模块**。
  - 它的输入 `bar_stream_chart.Bar`（`bar_stream_chart.gleam:76-96`）15 个字段中，**14 个与 glibe `DataBar` 字段名与类型完全相同**：`idx: Int`、`open`、`high`、`low`、`close`、`volume: Int`、`sma_medium`、`yin_leaf_cma`、`yang_leaf_cma`、`k`、`d`、`j`、`bb_u3`、`bb_l3`（均已对照 `src/glibe/databar.gleam:79-185` 核实存在）。
  - 唯一差别：chart 的 `Bar` 第 15 字段名是 `signal: bar_stream_chart.Signal`（6 态含 `Call`/`Put`），glibe `DataBar` 字段名是 `action: Action`（4 态，R112 四态替代旧六态信号）。因此边界适配就是**一次浅 record 装配 + 四态穷尽 `case`**：
    - `action.Buy → SignalBuy`、`action.Hold → SignalHold`、`action.Sell → SignalSell`、`action.Watch → SignalWatch`。
  - 增量接口：`bar_stream_chart.empty(geometry, scale) -> Chart`、`push(chart, bar) -> Chart` / `push_generating(chart, bar) -> #(Chart, GeneratedShapes)`（`bar_stream_chart.gleam:289,362,400`），一进一根、生成该根图形，**不拷 bars 列表、无批量回放**；缩放/平移只改 `Viewport` 两个 `Int`，图形本身不动（O(1) 增量契约）。颜色库内已按红涨绿跌。

### 2.2 UI 边界内部三层划分（域边界铁律不破）

纯领域（`src/glibe/**` 除未来明确归属 UI 的文件外）**零 import `plushie` / `bar_stream_chart`**。UI 侧在架构上分三种不同职责（对应 R50「一个文件=一个归属关系」；模块最终命名在骨架 Step B 按 R102/R21 定名并核 `check-dead-code`）：

| 子层 | 职责与纯度 | 输入 → 输出 | 归属建议（候选名，骨架 Step B 定案） |
|---|---|---|---|
| **UI-A 图表增量状态适配**（纯函数层） | 纯函数；把领域 bar 投影成 chart `Bar`；把新归档 bar 增量推进 `bar_stream_chart.Chart`；处理 viewport 缩放/平移事件 | `DataBar` → `bar_stream_chart.Bar`（`databar_to_chart_bar` 按 R90 `x_to_y`）；`(Chart, DataBar) → Chart`（内部调 `push`） | `src/glibe_view/` 或 `src/glibe/plushie/` 之外的独立 UI 命名空间（如 `src/view/chart_adapter.gleam`，**不放进领域子目录**，避免内层误 import）；GL 模块路径在 PLAN 定 |
| **UI-B 领域只读投影**（纯函数层） | 从 `Desk` / `Broker` / `Instrument` / `Timeframe` / `DataBranch` 读出界面要显示的事实（分支列表、当前价格、持仓/账户摘要、`leaf_depth`/`branch_size`/`start_end_move`/`enter_exit_move`/`lower_case_type_name` 等 R105 度量天然在此被消费） | `Desk` → 界面展示 record（自定义纯展示类型，带 `View`/`Summary` 类领域可辨后缀，不用泛词 `Model` 进领域） | 同 UI 命名空间下的投影模块（如 `desk_summary` / `branch_view` 类归属，R50 一文件一关系） |
| **UI-C Plushie 应用壳与渲染翻译**（Elm MVU 壳 + canvas 翻译） | `plushie/app` 的 `Model`/`update`/`view`；`view` 纯函数返回 `plushie/node.Node`；把 `ChartShapes` IR 翻译成 `plushie` canvas shape（参照 `try_plushie/src/fusion_view.gleam`）；本地墙钟显示只在这一层格式化（R30） | 事件 `Msg` + 外部 `Desk` 更新 → `(Model, Command)`；`Model → Node` | 应用壳模块（如 `app_view` / `main` 挂载点）；与 UI-A/UI-B 分层文件 |

> **命名空间定案注记（22-15）**：上表「归属建议」中的候选路径已按 R50/R80/R81 收敛定案为顶层 UI 命名空间 **`src/view/`** 下的三个文件：`chart_projection.gleam`（UI-A）、`branch_projection.gleam`（UI-B）、`chart_app.gleam`（UI-C Plushie MVU 壳）；不放 `src/glibe/` 内层目录，保证纯领域绝不反向 import UI。后续领域只读汇总投影（如 `Desk`/`Timeframe` 摘要）新增时亦归 `src/view/` 下按 R102 专名命名的新模块，不塞进 `chart_app.Model`。

**数据流闭环（R118/R119 对齐；22-17 已将 emit 内聚进归档步）**：
1. 新闭合 `SourceBar` 到达 → **定位在 `Timeframe` 层**处理（R119）：调用方先过 `timeframe.sourcebar_gate(sourcebar)`，合格后经 `timeframe.sourcebar_ingested(timeframe, qualified, emit)` 跑外管 `sourcebar_to_databar |> databar_processing |> working_databar_archived(emit)`。内管 `databar_processing` 纯计算不接回调（R95）；单根处理不经过 `Desk -> Desk` 顶层路由（旧 `desk_ingest` 已在 22-18 退役）。各 `Timeframe` 按各自节奏更新、可在各自并发单元中独立推进（R59），完成后把 `Timeframe` 槽位经 `TimeframeSlotUpdate` 发回 `main` 由 `merge_timeframe` 合并进根 `Desk`（R120.1/R120.2）。
2. **model → view 的 control 触发节点在 `working_databar_archived` 内部 emit（R118 + R119，owner law）**：`working_databar_archived(tf, emit)` 的 `Some` 分支先构造好新 `archived_timeframe`——此刻 `archived_databar == Some(刚归档完整 bar)`、`working_databar == None`、`databar_dict` 已含本根、`Timeframe` 静止且下一根尚未送达——**立即调用 `emit(archived_timeframe)`** 一次再返回；`None` 分支（含被 `bar_admitted` 清空的 bar）**绝不 emit**（无归档 = 不触发，由构造保证，零 `idx` diff、零查 `databar_dict`）。R118 §3 旧设想的「等外管返回 + 三层写回 `Desk` 后由 L6 外部触发」已作废。
3. **接线处闭包 → L5 喂入接缝（闭包在接线处捕获通道，模型层不命名 View）**：接线处给目标窗口构造 `emit` 闭包（R58 §1 `publish: fn(Timeframe) -> Nil` 同型），闭包从入参 `emitted_timeframe.archived_databar` 直取 `Some(bar)`（R110 字段直读），调 `plushie.dispatch_event(instance, databar_feed_event(bar))` 发往绑定的目标窗口 `plushie.Instance(Model)`（每个独立标的/周期视图各自一次 `plushie.start`，R117 多实例而非多个 Elixir `Application`）。`databar_feed_event`（22-16 已实现）构造私有 tag（`"chart_feed"`）的 `Stream(StreamEvent(tag, value: dynamic.bit_array(term_to_binary(bar))))`（R89 同款 ETF 零 JSON codec）→ 进入该 `Instance` 的 `Runtime` actor 邮箱与正常 `update` 循环：私有 tag 校验 → `decode.bit_array` → `platform.try_call` 内 `binary_to_term` → `databar_pushed` 的**连续 `idx` 守护**（仅 `bar.idx == bar_stream_chart.len(model.chart)` 时调 `databar_to_chart_bar` + `bar_stream_chart.push`，重复根与跳空/乱序根原样忽略）→ 新 `Chart`（不遍历 `databar_dict` 全窗重算）。
4. `view` 纯函数从 `Chart`（`shapes`/`candle_shapes`）+ UI-B 的只读投影组装 Plushie `List(Node)`；窗口 zoom/pan 只改 `Viewport` 并复用已生成图形。
5. 手动交易在 UI 触发 → 先过纯函数 `price_filter.check` → `PriceCheckSilent` 才进入 Binance 下单适配（L4）；`PriceCheckVoiceConfirmation` 由 UI/语音边界发起语音确认（R115.1：下单 types 等 22-13 研究，不在本阶段预造）。

**UI 依赖落地状态（22-15 已实测对齐）**：
- **全程无需 Rust 工具链**（R116.6 补充核实，owner 2027-01-01 14:47 更正 AI 早先推断笔误）：renderer 以官方预编译二进制分发，用 `gleam run -m plushie/download` 纯 Gleam 下载器下载并做 SHA256 校验；根级 `plushie_rust_version = "0.7.1"` 只指定预编译包 release 版本，不触发 Rust 编译。仅显式运行 `gleam run -m plushie/build`（自定义原生 widget 源码构建）才用 Rust/cargo。官方出处：<https://plushie-gleam.hexdocs.pm/getting-started.html>。
- `mist` 与 `wisp`（`src/` 与 `test/` 实测 0 import 的 VU 后遗留 web server 依赖）已通过 `gleam remove` 移除（连带清掉只被它们传递引入的包），`gleam_http`/`gleam_httpc` 与 `simplifile` 仍在使用而保留；已添加 hex `plushie_gleam 0.6.0` 与 `bar_stream_chart 1.2.1`，`gleam build` 纯 Gleam 编译通过。

---

## 3. L6 组合根与 BEAM 进程拓扑

1. **并行单位 = BEAM 进程**（`docs/BEAM-RUNTIME-AND-RESOURCE-POLICY.md` §3，owner 既定运行时政策）：
   - 多核并行靠多进程，不是单管道内并行；单根 bar 的管道是纯串行函数调用（O(1) 流式）。
   - 目标拓扑按 **broker × instrument × interval** 的 `Timeframe` 工作单元划分分析进程。**根 `Desk` 归属已由 R120.1 定死（owner 2027-01-01 19:52：「desk 可以放在整个项目的main函数里面」）**：全系统唯一的根 `Desk` 作为局部循环状态放在 `src/glibe.gleam` 的 `main` 所在进程里；各 worker 进程只持有/计算自己的 `Timeframe`，**不持有整棵 `Desk` 副本**（不再有局部 `Desk` 副本漂移问题）。
   - 进程间只传消息（owner 的领域 type 或消息包装 type），**领域模块内部不出现 `actor`/`timer`/系统时钟驱动循环**（R33）；WS/HTTP/socket 阻塞 IO 留在各自 provider 进程壳内，算完合格的 `SourceBar` 后在 Timeframe 层推进（`sourcebar_ingested(tf, bar, emit)`，归档内 `emit` 直接驱动 view，R119/R120），完成的 `Timeframe` 槽位结果发回 `main` 进程合并。
2. **三个外部泵与两个出口**：
   - 三个数据源泵：Binance REST 回补 + WS 实时（L1）、IB TWS 5s 实时 + 历史回补（L1）、ETF 文件回放（L1/出口，`sourcebar_export.read`）。
   - 两个消费出口：分析归档驱动 Plushie View（L5，只读投影 + `bar_stream_chart` 增量）与交易边界（L4，价格把关 + broker API 下单适配）。
3. **组合根 `src/glibe.gleam` `main` 与 `src/glibe/desk.gleam`（根 `Desk` 纯更新归 `desk.gleam`，邮箱循环与持有在 `main` 进程，R120.1 / R120.4）**：
   - **持有根 `Desk`**：`main`（`src/glibe.gleam:38`）内构造 `Desk(brokers: dict.new())` 并调用同模块私有 `desk_loop(desk, updates)`——`desk_loop` 尾递归跑在 `main` 所在 BEAM 进程内，`desk` 作为局部循环状态只活在 `main` 进程栈上，是 R50「系统里只有一个 `Desk`」与 R42「`Desk` 上面不再有东西」的唯一根值所在。
   - **串行合并提交**：`desk_loop`（`src/glibe.gleam:26`）用 `process.receive_forever(from: updates)` 接收 `TimeframeSlotUpdate`（`broker_id`/`symbol`/`interval`/`timeframe` 4 具名字段，`src/glibe/desk.gleam:84`），调 `desk.gleam` 中的纯合并函数 `merge_timeframe(desk, update) -> Result(Desk, MergeError)`（`src/glibe/desk.gleam:107`，只调 `broker.instrument_at` + `instrument.put_timeframe` → `broker.put_instrument` → `desk.put_broker` spine 写回，零 SourceBar/gate/`databar_dict` 逻辑）在最新 `desk` 上写回并递归替换局部 `desk`；未注册 `broker_id` 返回 `MergeErrorBrokerMissing`（`desk_loop` 遇 `Error` 保持当前 `desk`）。单测测 `merge_timeframe` 纯函数与 Timeframe 入口契约，不调无限循环的 `main()`。
   - **归属划分（R120.4，owner 2027-01-02 提问评估后定案）**：`merge_timeframe` 返回 `Result(Desk, ...)`、与 `put_broker` 一样属于 `Desk` 的纯更新（R81 同一归属），故与契约、错误类型同归 `desk.gleam`；内部只组合各层公开 `put_*`、不直接改下层 Dict，故不属 R50 批的「Desk 替 Instrument 干活」（`put_timeframe_under`）。而 `desk_loop` 是 `receive_forever` actor 循环，按 R33 不放进 `desk.gleam`，留 `main` 文件。worker `import glibe/desk` 拿契约，不 import `glibe` 入口模块。
   - **接线职责（后续 L6 接线批次）**：读用户配置（`config.gleam`）、在启动接线时用 `desk.put_broker` 注册各 provider `Broker`、启动 Plushie `Instance` 与数据泵/Timeframe worker 进程、为每个目标窗口构造捕获 `Instance` 的 `emit` 闭包传给 Timeframe 入口（归档内触发 view，不经 `main` 邮箱排队）。`main` 里不写指标/策略算术，纯领域模块不反向 import `glibe` 根模块。

---

## 4. 全仓 31 个源文件在整体架构中的归属总表（22-20 实测）

> 共 27 个 `src/glibe/` 下（含根层领域模块） `.gleam` 文件 + 1 个根入口 `src/glibe.gleam` + 3 个 `src/view/*.gleam` = **31** 个源文件（与 `check-provider-boundary.sh` 实测扫描 31 个源文件一致；`desk_ingest.gleam` 于 22-18 退役删除，22-19 短暂新增的 `desk_runtime.gleam` 已于 22-20 合并回 `desk.gleam`）。按 R116.7，已有细节非必要不改，先归位看清全局。

| 层 | 现有模块文件 | 整体架构定位与当前状态 |
|---|---|---|
| L6 组合根入口 | `src/glibe.gleam` | app `main` 与私有 `desk_loop` 邮箱循环（`main` 进程局部持有根 `Desk`；R120.4） |
| L1 标准原料契约（跨源标准） | `api/sourcebar.gleam`、`api/interval.gleam`、`api/symbol.gleam` | 标准 `SourceBar` 9 变体、`Interval` 9 变体闭集（R13/R21）、`SourceBarRejection`、`Symbol` 与转换构造；纯契约 |
| L1 Binance 边界 | `binance/kline.gleam`、`binance/history.gleam`、`binance/realtime.gleam` | REST `BinanceKline`→`SourceBar`（`to_sourcebar`）、WS `BinanceRealtimeKline`→`SourceBar`（`realtime_kline_to_sourcebar`）、历史 `fetch_klines`/`decode_klines`/`server_time`、WS `BinanceStream` 参数；`history`/`realtime` 暂为外部接线入口（`UNUSED-SYMBOLS.md` §三登记） |
| L1 IB 边界 | `ib/sourcebar.gleam`、`ib/account.gleam` | 21 变体 `IbSourceBar`、源侧 5s→大周期 `accumulate`、`to_sourcebar`、IB 历史/实时骨架（8 条基线 WAE 所在，**整体架构期不填细节**，留待 IB 接线子批）；`ib/account` 按 provider 自身形状保留 |
| L1/L5 出口与回放 | `sourcebar_export.gleam` | ETF 逐 bar 落盘与回放读入（R89，`simplifile` IO 在出口边界，不进内管） |
| L2 SourceBar 门与 Timeframe 入口 | `timeframe.gleam`（`sourcebar_gate` / `sourcebar_ingested`） | 无状态门 + `Timeframe` 层单根外管入口（R95/R119/R120；旧 `desk_ingest` 跨层薄路由已于 22-18 退役） |
| L3 配置与身份 | `config.gleam`、`id.gleam` | 用户可设配置与四 slice + 两方案乙 `case` 默认函数；`BrokerId`/`AccountId` 等身份包装与 `x_to_y` 转换（`to_string`/`string_to_*` 部分在 `UNUSED-SYMBOLS.md` 登记待外部接线） |
| L3 Holder 树 | `desk.gleam`、`broker.gleam`、`instrument.gleam`、`timeframe.gleam`（type 与 holder/pipe 函数） | `Desk` 根值 → `Broker`（两 provider 变体）→ `Instrument`（`Dict(Interval, Timeframe)`）→ `Timeframe`（内外管、指标/叶/枝/`Action` 计算步） |
| L3 领域值与指标 | `databar.gleam`、`sma.gleam`、`bollinger.gleam`、`kdj.gleam`、`indicator.gleam`、`leaf.gleam`、`branch.gleam`、`move.gleam`、`action.gleam` | `DataBar`（含 `rsv`、`action`）、O(1) 指标递推、`single_bar_test` 准入测试、阴阳叶/枝、`Move`、四态 `Action`；未接读者的度量函数已按 R116.3 登记不删 |
| L4 交易边界 | `trading/price_filter.gleam`、`trading/trading_management.gleam`、`broker.gleam`/`binance/account.gleam`/`ib/account.gleam` 中的账户字段 | `price_filter.check` 已填体；`trading_management` 的 `AccountEntry`/`account_entry_applied` 按 R115.1 暂停挂账，待 22-13 Binance API 研究裁定替换/退役 |
| L5 Plushie UI 输出边界 | `src/view/chart_projection.gleam`（UI-A）、`src/view/branch_projection.gleam`（UI-B）、`src/view/chart_app.gleam`（UI-C） | **22-15 / 22-16 已落地（GREEN `bddcf63` / `ee06de4`）**：UI-A 纯转换 `databar_to_chart_bar`；UI-B 纯投影 `BranchSummary`/`branch_summary`（接回 4 个 `branch` 读者）；UI-C Plushie 0.6.0 MVU 壳 `Model`/`update`/`view`/`chart_plushie_app`/`databar_pushed`/`databar_feed_event`/`main`（窗口 + 4 个 zoom/pan 按钮 + 状态文本 + `Stream` ETF 实时喂入接缝与连续 `idx` 守护）。canvas shape 翻译留细节阶段 |

> **总纲旧文纠偏（按 R116.4 授权同步修订）**：总纲 §3.3 与 §5.4 旧行中提到的 `src/glibe/trading/signal.gleam` / `DataBar.signal` 已被 22-06 落地的 `src/glibe/action.gleam`（`Action` 四态）与 `DataBar.action` 取代（实测 `src/glibe/trading/` 现只有 `price_filter.gleam` 与 `trading_management.gleam` 两文件），本次同步总纲相应文字，防旧描述误导后续骨架命名。

---

## 5. 整体架构缺口骨架清单（待 owner 审阅本架构后，按 R19 Step B 立骨架，不填细节 body）

> 原则：只补**整体边界上缺的骨架位置**；不为了凑模块数预建空壳（R46/R47/R114）；每个骨架带 `////` 归属与 `READS`/`WRITES`、types、逐 item `///`、`todo as "..."`（不用 `_` 静音），并配 Step B 形状测试（验证类型存在与函数签名，不验细节数值）。所有新增 `todo`/参数 WAE 逐条写入 PLAN gap list 与 `docs/UNUSED-SYMBOLS.md` 或对应 allowlist（只增有理由的骨架登记，owner 批注纪律照旧）。

第一批整体架构边界模块（在 22-15 批次按 GDLTDD Step B → RED → GREEN 完整落地，模块名已定案）：

1. **UI-A 图表输入转换 `src/view/chart_projection.gleam`**（只依赖 `bar_stream_chart` 与 `glibe/databar`、`glibe/action`，零 Plushie 依赖）：
   - `pub fn databar_to_chart_bar(data_bar: DataBar) -> bar_stream_chart.Bar`：直接收整根 `DataBar`（R107，不拆 15 个散参）；14 个同名字段直搬，`action` → `signal` 由模块内私有 `action_to_signal(Action) -> bar_stream_chart.Signal` 4 臂穷尽映射（`Buy`/`Hold`/`Sell`/`Watch` → `SignalBuy`/`SignalHold`/`SignalSell`/`SignalWatch`；库内 `Signal` 共 6 个构造子，其中 `SignalCall`/`SignalPut` 属期权信号，领域 `Action` 不产生也不伪造映射）。
   - 不为 `bar_stream_chart.push` 单写转发包装函数；增量推进由 `chart_app.databar_pushed` 调用 `push(databar_to_chart_bar(...))`。
2. **UI-B 分支只读展示投影 `src/view/branch_projection.gleam`**（纯 Gleam record，零 Plushie/图表库依赖）：
   - `pub type BranchSummary { BranchSummary(type_name: String, branch_size: Option(Int), start_end_move: Option(Move), enter_exit_move: Option(Move)) }` 与 `pub fn branch_summary(branch: DataBranch) -> BranchSummary`。
   - **真实消费** `branch.lower_case_type_name` / `branch_size` / `start_end_move` / `enter_exit_move` 四个函数（22-09 的 R105 欠账读者由此落地），四者在 GREEN 时退出 `DEAD-CODE-ALLOWED.txt`。`leaf_depth` 因数值形态未裁定不混入本投影。
3. **UI-C Plushie MVU 壳 `src/view/chart_app.gleam`**（同文件内聚 `Model`/`initial_model`/`update`/`view`/`databar_pushed`/`chart_plushie_app`/`main`，符合 R81 同一 MVU 单元不散落）：
   - `Model(chart: bar_stream_chart.Chart, viewport: bar_stream_chart.Viewport, interval: Interval)`（只存 UI 渲染状态与图表增量状态，不复制一棵影子 `Desk`，R33/R116.5）。
   - `update` 用官方 `Event` 处理 `view` 实际渲染的 4 个缩放/平移按钮（调库 `zoom_step`/`pan_step`）；`view` 返回 `List(Node)`（0.6.0 真实签名），最小壳渲染窗口 + 标题 + 4 个按钮 + 状态文本；**K 线 canvas 图形翻译属细节实现，按 R116.7 留到整体架构搭好后的细节批次**（壳阶段不提前铺 canvas 细节）。
   - 依赖对齐与死依赖清理：已完成 `gleam remove mist`、`gleam remove wisp`（实测 `src/`+`test/` 0 import）与 `gleam add plushie_gleam bar_stream_chart`；`gleam run -m plushie/download` 已实测下载预编译二进制成功，**无 Rust 编译**。
4. **交易边界骨架不在本批新建**：L4 的 Binance 下单/账户 types 必须等 22-13 API 研究结果（R115.1），整体架构图已留位（L4），不为「图上有框」提前造通用 trading types。
5. **provider 边界骨架已齐，不重复新建**：Binance（`kline`/`history`/`realtime`）与 IB（`ib/sourcebar`）L1 模块与函数签名都在，按 R116.7 细节原样保留，等整体架构确认后的 GDLTDD 细节批次再填 body 与接 `main` 进程泵。

**整体架构复核说明**：
- 六层边界图与 L5 UI 内部三层（纯转换 / 纯投影 / Plushie MVU 壳）的职责划分按本文执行审阅。
- **多进程拓扑根 `Desk` 归属已由 owner 裁定并经 22-20 复核细化（R120.1/R120.4，2027-01-01 19:52 起）**：唯一根 `Desk` 作为局部循环状态放在 `src/glibe.gleam` `main` 进程栈上（私有 `desk_loop` 同进程尾递归）；worker（BEAM 进程，`process.spawn` 允许，R121）只持/算各自 `Timeframe` 槽位（不持 `Desk` 副本），完成后发 `TimeframeSlotUpdate`（类型住 `src/glibe/desk.gleam`）送回 `main` 串行 `desk.merge_timeframe` 合并；view 由归档步内 `emit` 即时触发。下方 §6 甲/乙对比保留作历史取舍记录，实际执行以 R120.1/R120.4 为准。

---

## 6. 进程状态归属架构对比（历史取舍记录；当前定案见 R120.1/R120.2 与 §3 第 3 条）

- **选项甲（单一顶层 `Desk` 归并值 + 只读投影）**：provider/拼装进程产出标准 `SourceBar` 后，由持有 `Desk` 的协调进程串行处理并更新根 `Desk`（早期设计曾用已退役的 `Desk -> Result(Desk, ...)` 薄路由，22-18 后 SourceBar 业务归 `Timeframe` 层、根 `Desk` 只收合并后的槽位 `Timeframe`），Plushie UI 与其他消费者读取最新 `Desk` 投影。
  - 与既有 law 的关系：直接满足 R33/S1「`Desk` 是唯一顶层 Value、无影子 Desk、无第二 model」与 R23（interval 只在 `Instrument.timeframes` 的 Dict key 上）；跨周期消费读同一棵一致 `Desk`。
  - 并发与成本特征：计算集中在 `ingest_sourcebar` 串行执行（单管道 O(1) 流式；实测管道本身微秒级/bar，出处 `docs/BEAM-RUNTIME-AND-RESOURCE-POLICY.md` §3）；多核并行体现在各 provider 的 IO、解码与源侧 5s→大周期拼装进程上；Plushie UI 与渲染在独立 BEAM/原生进程并行。
- **选项乙（每个分析单元进程持局部计算状态，汇总成 `Desk` 快照）**：每个 instrument×interval 计算进程持有局部 `Timeframe` 状态独立跑内管，向上汇总更新 `Desk` 快照供 UI/策略读取。
  - 与既有 law 的关系：多核分析计算并行度更高；但若进程各持长期存活的 `Timeframe` 副本并各自独立更新，需要额外机制保证与对外 `Desk` 快照不漂移（S1「无影子 Desk、无第二 model」边界）；且 R23 规定 `interval` 在 holder 的 Dict key 而不在 `Timeframe` 字段上，独立进程需由进程注册表/消息键持有 `Interval` 身份，不能把 `interval` 塞回 `Timeframe` 字段。
  - 并发与成本特征：指标计算分散到多核；跨进程回传局部 `Timeframe` 结果存在消息拷贝与多源乱序归并成本（需按 `idx` 等键保序归并）。

> 两项均不改变 L1–L5 模块边界与纯领域管道形状；差别仅在 L6 进程拓扑中「`Timeframe` 计算状态放在几个 BEAM 进程里维护」。裁决后结论记入 `docs/RULINGS.md`，据此定 §5 骨架与 L6 接线形状。
