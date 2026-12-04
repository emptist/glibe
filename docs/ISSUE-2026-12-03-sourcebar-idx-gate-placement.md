# Issue — SourceBar 加 idx + sourcebar_gate 归属（owner 2026-12-03）

## 1. owner 逐字（本会话）

> *"当我让你改成dict的时候，已经让你考虑可以将sourcebar类型加上idx，如果你觉得idx计算在sourcebar这个层次难以决定的话，就加上。"*
> *"我让你考虑sourcebar_gate 究竟放在instument 还是timeframe，同时就让你考虑，如果需要可以给sourcebar加idx"*
> *"所有这一切设计，都是根据需要来决定的，没有什么其他秘密。如果你没有其他更好的办法，那么就加idx，如果有，就不用。就这么简单。我让你去分析，模拟，测试，不是让你来反问我的。"*
> *"sourcebar_gate 应该继续放在 timeframe里面，小周期合成大周期的工作，是在数据源自定义类型中完成的。所以之前让你考虑是否放在instrument就没有必要了。前提是合成工作，已经有数据源完成了。"*

### 归属裁决（owner 2026-12-03 逐字）

- `sourcebar_gate` **继续留 `timeframe.gleam`**；"是否放 instrument" 这个问题作废，不再讨论。
- 小周期合成大周期的工作**已在数据源自定义类型中完成**（`ib/sourcebar.gleam:559-660` 的
  `five_second_to_*`；`instrument.gleam:39-50` 的旧九臂 dispatch 已删除）——合成前提成立，
  gate 无合成职责。

## 2. 分析（已读完代码，带 file:line）

### 2.1 现状：gate 篡位读下游容器

- `timeframe.sourcebar_gate(timeframe, sourcebar)`（`src/glibe/timeframe.gleam:195-215`）
  在 `Ok(qualified)` 分支调 `sb.to_databar(qualified, bars_listed(timeframe.databar_dict))`。
- `bars_listed(dict) = dict.size(dict)`（`timeframe.gleam:631-633`）。
- gate 在数据流上是**上游**（把外部 `SourceBar` 转成内部 `DataBar`），却要读**下游容器**
  `Timeframe.databar_dict` 才能决定新 bar 的 idx。这是 owner 反复指出的"篡位读后面才有的 timeframe"。

### 2.2 idx 的本质：系统状态，不是 provider 数据

- `SourceBar` 由 provider 转换产出：`binance/kline.to_sourcebar`（`kline.gleam:261`）、
  `ib/sourcebar.to_sourcebar`（`ib/sourcebar.gleam:378`）、
  `binance/kline.realtime_kline_to_sourcebar`（`kline.gleam:557`）。
- Binance 官文 kline 无 glibe 全局序号；IB 官文 bar 也无。idx 是 glibe **内部** per-(broker,symbol,interval)
  连续序号，只由系统已归档 bar 数决定（`DICT-REFACTOR-ANALYSIS:42-44`）。
- 所以 idx 不能在 provider 层算；它必须由持有系统状态的层（`desk_ingest.feed`）在 gate 前附上。

### 2.3 三个 idx 来源的取舍

| 方案 | idx 从哪来 | gate 读 timeframe? | 判定 |
|---|---|---|---|
| S1 现状 | `timeframe.databar_dict.size` | 是 | 篡位，owner 否 |
| 平行计数器 `last_idx` | 额外字段 | 是 | owner 2026-11-28 明确否（`DICT-REFACTOR-ANALYSIS:57-58`） |
| **SourceBar 加 idx** | 进入系统时由 feed 附上 | **否** | **采用** |

### 2.4 gate 归属：owner 裁定留 timeframe

- owner 2026-12-03 逐字裁定：**`sourcebar_gate` 继续放 `timeframe.gleam`**；
  "放 instrument 还是 timeframe" 这个问题作废。
- 理由（owner 同句）：小周期合成大周期的工作已在数据源自定义类型中完成
  （`ib/sourcebar.gleam:559-660` `five_second_to_*`，`instrument.gleam` 旧九臂 dispatch 已删），
  合成前提成立，gate 无合成职责。
- 按 R50，`sourcebar_gate` 读写的是 `Timeframe.working_databar`（`timeframe.gleam:212`），
  owner 是 `Timeframe`，留 timeframe 与归属一致。
- 只把 idx 来源从容器改成 `sourcebar.idx`——gate 只读 sourcebar 自身算 idx，不再读
  `databar_dict`；加 idx 后 `bars_listed` 的唯一消费者消失，`bars_listed` 删除。

## 3. 决定（2026-12-03 原始版，**已被 §5.3 取代**，保留作历史）

> 本节 1/2/3/5/6/7 条的"给 SourceBar 加 idx"已被 owner 2026-12-04 两次改定撤销；
> 现行设计见 **§5.3**（`Timeframe.next_idx` 字段 + `to_databar(sourcebar, idx)` 参数）。

1. `api/sourcebar.SourceBar` 9 个变体各加 `idx: Int`（第一个字段）。
2. `api/sourcebar.to_databar(sourcebar)` 去掉 `idx` 参数，从 `sourcebar.idx` 读。
3. 三个 provider 转换出口构造 `SourceBar` 时 `idx: 0` 占位（provider 无全局序号），
   并 `///` 注明"进入系统时由 `desk_ingest.feed` 覆盖为真实 idx"。
4. `desk_ingest.feed` 在 gate 前：`indexed = sourcebar.with_idx(sourcebar, idx)`，
   再 `sourcebar_gate(timeframe, indexed)`。**idx 的算式见 §5（2026-12-04 owner 改定）；
   本节原写的 `dict.size` 已被该节取代，不再是算式。**
5. `api/sourcebar.with_idx(sourcebar, idx)` 新增：record update，9 变体全覆盖。
6. `sourcebar_gate` 改用 `sourcebar.idx`；`bars_listed` 删除。
7. `sourcebar_list`（S2 待做）导出的每根 bar 自带 idx → 离线重放精确复现序号。

## 4. 状态

- 本文只记录分析与决定；实现按 GDLTDD 逐步：模块文档 → 类型 → `///` → 测试 RED → body GREEN → 六门禁。
- 与 Phase 10 S1 的关系：S1 已把 `databar_list`→`databar_dict`；本轮在 S1 基础上改 idx 来源，
  不回退 dict 化。所有 dict 寻址（`working_databar.idx - size`）不变。

## 5. 2026-12-04 owner 改定：idx 从归档 bar 派生，不用 `dict.size`

### 5.1 owner 逐字

> *"dict.size() 那肯定是不如从 working_databar.idx 获得的。idx不在sourcebar_gate 生成，在sourcebar转化为databar并且交给 databar_processing()前完成，他只需要读 dict key 0 看看有没有东西，没有就是初始的databar，idx=0, 之后都是从working_databar_archived return 值获得，你看这样是否走得通"*
>
> 随后 owner 把"读 dict key 0"也取消：见 §5.3 逐字。

### 5.2 测得的事实（带 file:line）

- `src/glibe/desk_ingest.gleam:58-59` 当前是
  `sourcebar.with_idx(sourcebar, dict.size(timeframe.databar_dict))`；`dict.size` 是
  `gleam/dict.gleam:53` 的函数 `pub fn size(dict: Dict(k, v)) -> Int`，不是字段。
- `src/glibe/timeframe.gleam:597-614` 的 `working_databar_archived(timeframe) -> Timeframe`
  按 `working_databar.idx` 插入 `databar_dict` 并把 `working_databar` 清回 `None`；
  它每根只调用一次，位于 `databar_processing` 管线末尾（`timeframe.gleam:234-240`）。
- 冻结前驱 `glib/src/glib/timeframe.gleam:827-832` 的 `bars_listed(databar_list)` =
  `list.first(list)` 的 `bar.idx + 1`，空则 `0`；新 bar 的 idx 由**归档列表的头**给出
  （`glib/src/glib/timeframe.gleam:295`）。`dict` 没有头，这是本次要补的结构位置。
- `dict.get(dict, 0)` 只回答"有没有第 0 根"，不回答"最后一根是谁"：`Dict` 无序，
  `gleam/dict` 没有 last/max 查询。要按 owner 说的"从归档返回值获得"，必须让归档步骤把
  它产出的那根 bar 留在返回的 `Timeframe` 上——`feed` 是纯 `Desk → Desk`，跨调用只能靠
  `Timeframe` 字段（`desk_ingest.gleam:41-47`）。

### 5.3 owner 两次改定（2026-12-04）：`next_idx: Int` 字段；`SourceBar.idx` 可有可无

> *"你连计划都还没讨论清楚，就已经去写代码了？初始值也不用dict，如果你直接存储一个field，for example next_idx = working_databar_archived(....), 那么这个 next_idx 初始为0即可"*
>
> *"在以下两个条件满足的情况下，SourceBar.idx 可有可无：1. 小的数据合成大的数据，在数据源自定义类型完成，之后已经转化成标准 SourceBar 目标变体，这样数据源特别属性对于后续的系统完全隐藏，后续（内部）工作完全不关心数据源怎么玩；2. sourcebar_gate() 因此不必放在instrument，since it will be very clear which interval data it is treating 3. timeframe 外部的函数，需要idx的，如果没有传递 working_databar 的必要的，就直接通过index参数传递过去，"*
>
> owner 澄清（本会话）：**第 3 点不是两个条件之一，只是附带说明 idx 参数怎么传。**
> 真正的条件只有 1 和 2。

我先前写的"查 dict key 0 + `archived_databar: Option(DataBar)`"和"给 SourceBar 加 idx"
都是我自己推演的形态，owner 两次否定。定案改为：

**（A）`Timeframe` 存 `next_idx: Int`，构造时初始 0**，不读 dict、不查任何 key。
WRITER = `working_databar_archived`（归档成功后写 `working_databar.idx + 1`），
READER = `sourcebar_gate`（在 timeframe 内部，直接读 `timeframe.next_idx`）。

**（B）撤销 `SourceBar.idx`**，两个条件都已满足：

- 条件 1：小合成大已在 `ib/sourcebar.gleam:559-660` 的 `five_second_to_*` 完成，
  出口已是标准 SourceBar 目标变体；`instrument.gleam` 旧九臂 dispatch 已删。
  数据源特性对内部完全隐藏。
- 条件 2：`sourcebar_gate` 留 `timeframe.gleam`（2026-12-03 裁决）；closed SourceBar
  变体自带 interval，gate 很清楚在处理哪个 interval，不必放 instrument。

**附带说明（非条件）——idx 参数怎么传**：

owner 指出：有大量函数**不在 `timeframe` 定义，但被 `databar_processing()` 调用**，
例如各技术指标函数，它们都应在各自模块中定义（R80 / R81 所有权）。核对现状确实如此：

- `indicator.compute_bar`（`indicator.gleam:68`）→ `sma.sma_series`(`:192`) /
  `sma.sma_of`(`:70`) / `sma.size_of`(`:104`)、`bollinger.sigma_stream`(`:44`) /
  `band`(`:100`) / `write_band`(`:130`)、`kdj.kdj_stream`(`:41`)。
- `leaves` step → `leaf.gleam` 的 `born_yin` / `born_yang` / `next_yin_leaf` /
  `next_yang_leaf` / `leaf_cma`(`:185`)。
- `branches` step → `branch.gleam` 的 `next_yang_branch`(`:290`) / `next_yin_branch`(`:342`)。
- `strategy` step → `branch.recognised_this_bar`(`:224`) / `exited_branch`(`:259`)，
  信号值来自 `trading/signal.gleam`。

这些外部函数怎么处理 idx：**绝大多数收到自带 idx 的 `DataBar`**（`sma_series` /
`sigma_stream` / `kdj_stream` / `leaf_cma` / `leaf_size` / `next_*_leaf` 等都把
`working_databar` 作参数），或**显式收一个 index 参数**（`branch.recognised_this_bar(
branch, idx)`、`branch.exited_branch(branch, idx)`、`leaf.leaf_cma(..., start_idx)`）。
唯一在 **`DataBar` 诞生之前**就需要 idx、手里只有 `SourceBar` 的函数，是
`api/sourcebar.gleam:312` 的 `to_databar`——按 owner 指示用 index 参数传它：
`to_databar(sourcebar, idx)`。这就是"没有传递 working_databar 必要时直接传 index"的
那条：**不是只有它在外部，而是只有它在 DataBar 之前就需要 idx**；没有任何函数需要
`SourceBar` 自身携带 idx。

**（C）最终链路（待过目）：**

1. `Timeframe` 加 `next_idx: Int`，所有构造点初始 0。
2. `sourcebar_gate(timeframe, sourcebar)`：`Ok(qualified) ->
   to_databar(qualified, timeframe.next_idx)` → `working_databar`。gate 仍在 timeframe，
   只读自己的字段与输入 bar。
3. `working_databar_archived`：归档成功后写 `next_idx = working_databar.idx + 1`。
4. `to_databar` 恢复双参数 `to_databar(sourcebar: SourceBar, idx: Int) -> DataBar`
   （与冻结 glib `to_databar(sourcebar, bars_listed(...))` 同形，参数来自字段，
   不是容器计数）。
5. 撤销上一轮的 `SourceBar.idx`（9 变体）、`with_idx`、三个 provider 出口的
   `idx: 0`、以及所有测试里的 `idx: 0` 构造参数。
6. `desk_ingest.feed` 删除 `with_idx` 调用与 `dict.size`，直接 gate → processing → archive。
   `bars_listed` 保持删除。
7. 被 `bar_admitted` 拒绝的 bar 不归档、`next_idx` 不变，下一根 idx 不推进。

**状态：本节是待 owner 过目的计划，尚未实现（未改任何 `.gleam`）。**
