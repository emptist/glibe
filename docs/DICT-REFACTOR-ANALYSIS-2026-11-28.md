# 分析 — `databar_dict` / `sourcebar_list` / 四表 dict 化（owner 2026-11-28）

> 性质：设计裁定落地前的**核定 + 定性 + 歧义清单**。owner 指令逐字（本会话）：
> "databar_list 根据工作性质和需求，改为 databar_dict，采用dict，key int value databar，
> key就用idx……sourcebar_gate() 继续使用 sourcebar_list……而 databar_dict，key idx ==
> databar.idx，根据 working_databar.idx 可以确定所需要引用的所有情况下的 单bar idx 和
> 区间 始idx 和 终idx，从dict获取，log(n)…yinbranch_list yangbranch_list 也可如此处理，
> 改为dict，type加上idx field…signif_yinleaf_list, signif_yangleaf_list 同理类推，也改成dict。"
> 本文**不改生产代码**；只核定事实、定性历史、列歧义、给决断依据。实施见
> `.planning/phases/10-dict-model/`。

## 0. 三次纠错（我在这轮对话中的错，先记，防止重犯）

1. **sourcebar_list 定性**：先误报"从未存在、是缺失"。全历史实测后确认——
   - glib 冻结源有 `sourcebar_buffer: List(SourceBar)`（`glib/timeframe.gleam:149`），
     `sourcebar_gate` 里由 `sourcebar_export.accumulate` 捕获（`:235`）。
   - try_plushie **改名**为 `sourcebar_list`（owner 逐字 *"sourcebar_buffer is illegal,
     should have been sourcebar_list"*，`plushie-architecture.md:2060`）。
   - glibe **两个名字都从未进过 src/**（`git log --all -S` 对两者零命中）。
   - **最终定性：缺失**。glibe 重建 model 时按当时的"不搬离线导出"排除项省掉了，
     不是 AI 改名。本次是**补回**，用正确名 `sourcebar_list`。
2. **导出要不要做**：我曾拿 `RULINGS.md:1649` 的早期"不搬 sourcebar_buffer/export"当
   现行裁定，**错**。现行裁定是 `RULINGS.md:4457` 的 **glibe 导出格式 = ETF，逐根一个
   term**（owner 亲自选定、实测 73B/bar、零 codec）；`:4566-4569` 明确 sourcebar_list
   与 R39 不冲突（输出侧、不进 pipeline）。当年"待裁决"的只是**何时落码**（等消费方），
   **不是要不要导出**。owner 现在给出消费方（离线反复测试 + 退出导出），即落码时机。
3. **权威顺序**：owner 当下指令 > 任何旧 R 条目。以后引用 RULINGS 的"不搬/待裁决"
   前，必须 `grep` 该主题的**最后一条**裁定，不得引用中间态。

## 1. 官方/实测事实（带出处）

- **list 查询是线性**：官方 hexdocs `gleam/list` — `length` "has to traverse the list …
  linear time"（VM 原生优化但仍是 O(n)）；`drop` "runs in linear time"；`take` 同；
  `split` 语义"split before index"。`list.first` 才是 O(1)。
- **`gleam/array` 不存在**：hexdocs 404 + 本地编译器实测 `import gleam/array` →
  `Unknown module`。第三方 `iv`（O(log n)，加依赖）、`glearray`（BEAM 上是 tuple，
  修改整块 O(n) 拷贝）都不选——它们是 list 之外的另一条路，本次设计用 **dict**。
- **dict 在 BEAM = Erlang map**：本地 stdlib 源码 `gleam/dict.gleam` — `get` →
  `@external(erlang, "gleam_stdlib", "map_get")`，`insert` → `maps:put`；
  `size` "constant time"。Int key 查找：小 map 线性、大 map HAMT O(log n)。**owner 的
  log(n) 成立**。
- **`idx` 已连续递增**：`bars_listed(databar_list)` = head.idx + 1，空 = 0
  （`timeframe.gleam:568-573`）；`working_databar.idx` 由 `to_databar(qualified, idx)` 写入
  （`sourcebar.gleam:253`）。所以 `idx` 是 bar 的全局序号，dict 的天然 key。

## 2. 五项改造（按 owner 指令逐条）

### 2.1 `databar_list: List(DataBar)` → `databar_dict: Dict(Int, DataBar)`
- key = `DataBar.idx`，value = 该 bar。**idx 语义不变**（仍连续递增）。
- **写入**：`working_databar_archived` 把 `working_databar` 放进 dict
  （key = `working_databar.idx`），替代 cons 到 head。
- **读取改造**（每一处都要从"读 head"改为"按 idx 取"）：
  - `bars_listed`：`Dict` 无序、没有 head。但 idx **严格连续递增、无跳号**
    （gate 用 head.idx+1，唯一入口），所以下一个 idx = `dict.size(databar_dict)`。
    `dict.size` 是 O(1)（官方："runs in constant time"，底层 `maps:size`）。
    → 采用 `dict.size`，**不新增任何字段**，保持 owner"key 就用 idx"的简洁。
    `working_databar` 是 single source of truth（owner 2026-11-28）：下一根 idx 只由已归档
    `databar` 的数量决定，不引入任何平行计数器。
  - `indicator.compute_bar` / `sma_series` / `sigma_stream` / `kdj_stream` / `leaf_cma`：
    原读取"settled head = 前一根 databar"。改为 `dict.get(dict, working_databar.idx - 1)`（O(log n)）。
  - **递推的"离开窗口 databar"**（I1/I2 的核心）：原 `list.split(settled, size-1)` 拿
    leaving。改为 `dict.get(dict, working_databar.idx - size)`（O(log n)）——直接按 idx 取，
    不再遍历前 size-1 个。**这正是 owner 要的"按 working_databar.idx 取单 databar 和区间始末 idx"。**
  - 区间始 idx = `working_databar.idx - size + 1`（含），终 idx = `working_databar.idx - 1`（含），
    都可从 working_databar.idx 与 size 算出，逐根 dict.get。
- **`sourcebar_gate` 仍用 `bars_listed`**（现为 `dict.size(databar_dict)`），
  idx 来源不变（不引入任何平行计数器）。

### 2.2 补回 `sourcebar_list: List(SourceBar)`
- `Timeframe` 加字段，`instrument.timeframe_at` 初值 `[]`。
- `sourcebar_gate` 在 `Ok(qualified)` 分支、return 前：
  `sourcebar_list: [qualified, ..timeframe.sourcebar_list]`（cons，O(1)，newest-first）。
- **唯一用途**：退出时导出、离线反复测试；不进 pipeline、不参与任何 calculation。
- **导出格式 = ETF**（`RULINGS.md:4457` 已定案）：逐根 `term_to_binary` append，
  两行 `@external`，零 codec。本阶段先补字段与捕获；导出器（file IO / @external）
  等独立阶段实现（R26/R32：字段先落地，消费方随后）。

### 2.3 `yin_branch_list` / `yang_branch_list` → `Dict(Int, DataBranch)`，type 加 idx
- `DataBranch` 两个构造器加 `idx: Int` field（owner："type加上idx field"）。
- idx 语义：分支的**识别 bar idx**（`growing_*_branch` 生成时的 working_databar.idx），
  用于将来策略研究按 idx 自由引用。见 §3 歧义 B。
- 写入：`branches` 里 closed branch 按 idx 入 dict；读取：`strategy` 等按 idx 取。

### 2.4 `signif_yin_leaf_list` / `signif_yang_leaf_list` → `Dict(Int, DataLeaf)`，type 加 idx
- `DataLeaf` 两个构造器加 `idx: Int` field。
- idx 语义：leaf 的 start_bar.idx（叶子的诞生 bar）。见 §3 歧义 B。
- `yin_leaf_list` / `yang_leaf_list`：owner 本轮**未点名**这两表。
  决断：**本阶段一并 dict 化**（同为 research 记录、同构、避免两套）。见 §3 歧义 C。

### 2.5 复杂度对照（为什么这次改造值得）
- 旧：`list.split`/`list.length`/`list.drop` 线性遍历，每根 bar × 5 SMA + σ + KDJ + CMA。
- 新：每根 bar 一次 `maps:put`（O(log n) 量级）+ 每个引用一次 `maps:get`（O(log n)）。
  **从"每步遍历窗口"变成"每步按 idx 直接寻址"**——这是 owner 的设计核心。

## 3. 歧义清单与决断

- **A. `bars_listed` 的下一个 idx 从哪来** — **已定**：`dict.size`（O(1)），
  因 idx 严格连续无空洞。不新增字段。
- **B. branch/leaf 的 idx 取哪个 bar** — 决断：branch = 识别/生成时的
  working_databar.idx（进 dict 的 key）；leaf = start_bar.idx（叶子的诞生 bar）。
  两者都有明确"诞生 bar"，符合"idx 用于自由引用历史 value"的用途。
  **待 owner 过目**：若 owner 另有指定（如 branch 用 enter_bar.idx），据此调整。
- **C. 两表 yin/yang_leaf_list 是否一起改** — 决断：按同构一起 dict 化。
  owner 只点名 signif_*，但四表结构相同、语义同为 research 记录；分两种承载
  反而制造不一致。**待 owner 过目**：若 owner 要保留这两表为 list 全量倒序记录，
  则只改 signif_*。

> B、C 两处已有合理决断，不阻塞实施；实施中如 owner 拍板不同，按 owner 改。

## 4. 边界
- 只改 glibe；分支 `clean-up-model` 不变（本阶段尚未建 new-plushie-app）。
- 所有 `////`/`///` 随 type/签名同步更新（R19 / 编译器 interface 反漂移）。
- 每阶段 GDLTDD：doc → types → /// → todo → tests RED → body GREEN → 六门禁 → 提交。

## 5. 2026-12-05 现行裁定 —— 覆盖本文 §2/§3 的旧决断

> 本节是 owner 在 2026-12-03～05 逐字给出的后续裁定。**与 §2.1 / §2.3 / §2.4 /
> §3-A/B/C 冲突处，一律以本节为准**；旧文保留作历史，不得再据此实施。

### 5.1 `SourceBar` 不加 idx（推翻 §2.1 的 `bars_listed = dict.size` 赋值链）

owner 逐字：

> *"在以下两个条件满足的情况下，SourceBar.idx 可有可无：1. 小的数据合成大的数据，
> 在数据源自定义类型完成，之后已经转化成标准 SourceBar 目标变体，这样数据源特别属性
> 对于后续的系统完全隐藏，后续（内部）工作完全不关心数据源怎么玩；2. sourcebar_gate()
> 因此不必放在 instrument，since it will be very clear which interval data it is treating"*

> *"当我让你改成dict的时候，已经让你考虑可以将sourcebar类型加上idx，如果你觉得idx计算
> 在sourcebar这个层次难以决定的话，就加上。"* — 授权考虑过，但**两条件已满足 ⇒ 不加**。

- 条件 1 已满足：小合成大在 `ib/sourcebar.gleam:559-660` 的 `five_second_to_*` 完成，
  出口是标准 SourceBar 目标变体；`instrument` 旧九臂 dispatch 已删。
- 条件 2 已满足：`sourcebar_gate` 留 `timeframe.gleam`（2026-12-03 裁定），closed
  SourceBar 变体自带 interval，gate 清楚在处理哪个 interval。
- 结论：`SourceBar` **无 idx 字段**；`to_databar` 恢复双参数 `to_databar(sourcebar, idx)`；
  `with_idx` / provider 里的 `idx: 0` 占位全部撤销。
- **附带说明（非条件）**：timeframe 外部需要 idx 的函数，若无需传 working_databar，
  就用 index 参数传进去。`databar_processing` 调用的大量函数都在各自模块
  （R80/R81：`indicator`/`sma`/`bollinger`/`kdj`/`leaf`/`branch`/`trading/signal`），
  它们要么收自带 idx 的 `DataBar`，要么显式收 idx 参数；只有 `to_databar` 在
  DataBar 诞生前需要 idx，用参数传。没有任何函数需要 SourceBar 携带 idx。

### 5.2 下一根 idx 的来源（推翻 §2.1 与 §3-A 的 `dict.size`）

owner 逐字：

> *"dict.size() 那肯定是不如从 working_databar.idx 获得的。idx不在sourcebar_gate 生成，
> 在sourcebar转化为databar并且交给 databar_processing()前完成……如果你直接存储一个field，
> for example next_idx = working_databar_archived(....), 那么这个 next_idx 初始为0即可"*

- `Timeframe` 加 `next_idx: Int`，**构造时初始 0**（不查 dict、不查任何 key）。
- WRITER：`working_databar_archived` 归档成功后写 `next_idx = working_databar.idx + 1`；
  无 working bar 时不变（被 `bar_admitted` 拒绝的 bar 不归档、idx 不推进）。
- READER：`sourcebar_gate` 在把合格 SourceBar 转成 working_databar 时，从
  `timeframe.next_idx` 读值传给 `to_databar(qualified, next_idx)`（R39：gate 是
  SourceBar→DataBar 的唯一门，owner 逐字"idx 在 sourcebar 转化为 databar 前完成"）。
  gate **不计算** idx 值，只传递上一根 archived 已派生的字段——读自己参数里的
  `next_idx` 是读"前面已有的状态"，不是 owner 批评的"篡位读后面才有的 `databar_dict`"。
  `desk_ingest.feed` 完全不碰 idx / dict.size / with_idx。
- 它不是平行计数器：值由归档 bar 的 idx 派生，writer/reader 各只有一个；不读
  `databar_dict` 的 size 或任何 key。旧 `bars_listed` / `dict.size` 赋值链全部删除。

### 5.3 六表 dict 化的 key —— 取结构自带的 databar 自身（推翻 §2.3/§2.4/§3-B 的"加 idx field"）

owner 逐字：

> *"结构中的几个关键databar，都可以做字典的key，我是说databar自身，不仅是他的idx。
> gleam dict key 可以是任何value"*

> *"同一个dict中不会出现不同的databar所以没有必要多虑"*

> *"选择用那么做key，要考虑使用场景，看哪一个方便"*

- **实测**：`dict.gleam:3-6` "*Any type can be used for the keys and values of a dict*"，
  底层 Erlang map；临时测试用 `DataBar` 自身做 key `insert`/`get` 命中，132 passed。
- **不给 `DataLeaf` / `DataBranch` 加 idx field**（推翻 §2.3/§2.4）：key 就是结构里
  已有的那根 databar 整个值，无需重复存 idx。
- key 选择按 owner 原则"读者手上有什么、哪个方便"：

| dict | value | key（结构自带 field） | 读者 / 取法 |
|---|---|---|---|
| `yin_leaf_dict` / `yang_leaf_dict` | `DataLeaf` | `start_bar` | 研究测试，持有整个 `DataLeaf`，`x.start_bar` 直接取 |
| `signif_yin_leaf_dict` / `signif_yang_leaf_dict` | `DataLeaf` | `start_bar` | 同上 |
| `yin_branch_dict` / `yang_branch_dict` | `DataBranch` | `exit_bar` | `strategy` 持有 working bar = 退出时的 `databar`（`branch.gleam:326`），`dict.get(dict, working_databar)` |

- leaf 用 `start_bar` 而非 `end_bar`：`start_bar` 是非 `Option` 的 field，直接 `x.start_bar`；
  `end_bar` 是 `Option(DataBar)` 要拆 `Some`，不方便。（曾误用"事件语义"论证，被 owner 否。）
- **R88 相关**：这些 bar 都是 field，直接 `x.start_bar` / `x.exit_bar` 访问；
  `leaf`/`branch` 的 7 个 accessor 函数已于 2026-12-05 删除（owner：*"那些垃圾是你制造的，
  必须删除。他们不属于gleam语言"*）。

### 5.4 `sourcebar_list` 不变（§2.2 保持有效）
- 保留 `List(SourceBar)`，只用于导出/离线回放，不进 pipeline；S2 补回。
