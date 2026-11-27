# ISSUE — 2026-11-27 — 性能声称与测试真实性审查中的怀疑点

> **性质**：怀疑即报。owner 2026-11-27 10:03 指令逐字：*"任何怀疑有问题的情况，都必须立即报告issue，至于核定和纠正，是后续issue分析和fixing计划阶段的任务，你现在必须不漏报"*。
> 本文**只登记怀疑点与证据，不下"是不是 bug"的核定结论、不改代码**。核定 → fixing 计划 → GDLTDD fixing 是后续阶段。
> 每条带 file:line；宁可多报（标注待核定），不可漏报。

## 怀疑点清单（待核定）

### I1 — `sma_stream` 的 O(1) 声称 vs `list.split` / `list.length`（owner 直接点名）

- **位置**：`src/glibe/sma.gleam:126-154`（函数体），文档声称在 `:30`（"the O(1) recurrence"）、`:120-122`（"the list is read only for the single bar that leaves the span, by `list.split`"）。
- **怀疑**：实现在 `:135` 用 `list.split(settled, size - 1)`、`:140` 用 `list.length(held)`。
  - `list.length` 是 O(列表长度) 遍历；`list.split` 也遍历前 `size-1` 个元素。这与"O(1) recurrence"、"list 只读离开的那一根"的文档陈述可能不符。
  - 若 `settled` 是完整历史列表（长度随数据流增长），则成本随 `size` 变化；若 `size` 是固定窗口常量（config 的 7/70/140/252/504），则相对数据流是 O(1)——**这一区分正是待核定的核心**，本文不下结论。
- **对照线索（供后续阶段核定用，非结论）**：glib 冻结源 `bollinger.gleam:173` 用 `list.drop(databar_list, size - 1) |> list.first`，glibe `bollinger.gleam:49` 用同形 `list.drop`。只有 `sma.gleam` 改用 `list.split` + `list.length`——是否一致、是否有意为之，待核。
- **状态**：待核定。

### I2 — `sigma_stream` 的 `list.drop(settled, size-1)` 同类遍历

- **位置**：`src/glibe/bollinger.gleam:45-52`。
- **怀疑**：与 I1 同类——用 `list.drop(settled, size-1) |> list.first` 找离开的 bar，遍历成本取决于 `settled` 长度与 `size` 关系。文档（`:30-32`）称 "in O(1) without materialising it (UC-63)"。
- **状态**：待核定（与 I1 合并分析，但不单独漏掉）。

### I3 — 14 个纯形状测试（无断言）造成"已测"错觉

- **位置**：`test/glibe_test.gleam` 的 14 个 `*_shape_test`（清单见 `docs/TEST-AUDIT-2026-11-27.md` §1）。
- **怀疑**：这些测试函数体只有 `let _x: fn(...) = ...` 类型标注 + `Nil`，无任何 assert。它们是 GDLTDD 骨架期产物，能钉住签名，但**名字如 `bars_listed_shape_test`、`sourcebar_closed_shape_test` 让人误以为行为被测**；真实行为测试另有同名近似项（`bars_listed_reads_head_idx_test`、`sourcebar_closed_grid_test`）。
- **待核定**：是否重命名/补充断言/保留为签名钉子；不得因"绿"就当行为已覆盖。
- **状态**：待核定。

### I4 — `bar_error_text` 孤儿函数

- **位置**：`src/glibe/indicator.gleam:120-129`。
- **怀疑**：公开导出但 `grep -rw` 显示 src 零生产调用；VU 层删除后失去原消费者。是否为应删的残留，还是保留的 codec API，待核。
- **注**：本轮补测已给它加直接行为测试（`test/indicator_codec_test.gleam`），但这不改变"孤儿"的疑问。
- **状态**：待核定。

### I5 — `glibe.main` 占位与文档措辞

- **位置**：`src/glibe.gleam:1-6`。
- **怀疑**：函数体是 `echo "Hello, world!"`，而 README/DEVELOPER_GUIDE 称其为"app 入口、将来放应用"。当前是占位 hello-world；owner 是否期望此刻已有实质入口，待核（可能是 owner 刻意留白）。
- **状态**：待核定。

### I6 — 唯一无 `///` 的 pub 项 `glibe.main`

- **位置**：`src/glibe.gleam:4`（`pub fn main()` 无紧邻 `///`；模块级 `////` 有）。
- **怀疑**：编译器接口确认 24 模块全部 pub 项中仅此一项无函数级文档。若 owner 要求"每个 pub 项都有 `///`"，这是缺口；若是占位例外，非问题。待核。
- **状态**：待核定。

### I7 — `deprecated/2026-11-12-pre-doc-tdd/` 下大量未跟踪旧构建产物

- **位置**：`deprecated/2026-11-12-pre-doc-tdd/`（实测 6777 文件，git 仅跟踪 113）。
- **怀疑**：其余 6664 个是旧 probe 的 `build/` / `_build/` / `deps/` 产物（已被 `.gitignore` 忽略），
  对后续开发无价值、占空间。是否为应当清理的陈旧产物、还是刻意保留的历史快照，待核。
- **边界**：owner 明令"只清理 glibe"——该目录在 glibe 内，属可核范围；但删除前须核定。
- **状态**：待核定。

## 后续流程（本文不做）

1. **issue 分析**：逐条核定 I1–I6，判定真问题 / 非问题，带证据（file:line + 实测）。
2. **fixing 计划**：对真问题写 `.planning` PLAN。
3. **GDLTDD fixing**：doc → RED → GREEN → 六门禁 → SUMMARY。

## 边界

- 只登记怀疑，不改任何生产代码、不下结论。
- 只改 glibe；分支 `clean-up-model` 不变。
