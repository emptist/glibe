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
