# ISSUE — 2026-11-30 — `interval.all()` 的 `List(Interval)` 是头上长头（owner 当面指出）

> **性质**：owner 本轮在 `src/glibe/api/interval.gleam:70` 留下 `<**human: …**>` 批注
> （未提交、未 staged）。本文**只报告 + 分析，不改代码、不核定设计**。
> 修正方向存在分叉，另登待裁决文档，等 owner 裁决后再动。

## 1. owner 原话（逐字，来自 `src/glibe/api/interval.gleam:70`）

> 这里的 Interval 明显是一个多变体type呀，也就是其他语言的enum，为什么使用方要用到他的list？这不是头上长头吗？

## 2. 批评指向什么

批注挂在 `pub fn all() -> List(Interval)` 的文档行上，批评对象是 **用 `List(Interval)` 枚举 closed type**：

1. **第一个头**：`Interval` 本身是九个构造子的 closed type（R13）。完整集合已由 type 表达。
2. **第二个头**：`all()` 又用 `List(Interval)` 手工把同样的九个构造子列一遍。
3. owner 的"头上长头" = 同一个集合表达两遍，第二遍是冗余且会漂移。

`all()` 的 list 与 type 的构造子**不共享真理源**：加第十个构造子时，编译器只在 `to_string`
/ `from_string` / `sourcebar_closed` 的 `case` 缺臂处报错（R13），**不会**更新 `all()` 的 list。
`test/config_test.gleam:18` 的 `list.length(interval.all()) == 9` 正是为补这个漂移而加的又一层
防御——一个断言替编译器记住本该它记住的事。这正是核心参考 §0 / §2 禁止的形状：
*"A type is cheaper than a convention… the compiler does the remembering."*

## 3. 设计依据（不是我的推断）

1. **R13 / 核心参考 §0**：closed set = custom type，机制是 `case` 穷尽性检查；加构造子 =
   缺臂编译错误。编译器自带全集清单，不需要 `List` 再列一遍。
2. **核心参考 §2 type-first**：*"Can a wrong-but-well-formed value reach a consumer with no
   function objecting? A yes means the type is wrong. 'We validate it later' is a yes."*
   `config.validate` 的存在本身就是"用运行时检查弥补 type 设计"的信号。
3. **R38**：冻结 glib 不作"设计正确"的证据。glib `interval.gleam:84` 也有同样的 `all()`，
   但 owner 本批注正是在修正这份抄来的设计（R42 glibe = 抄 glib + owner 修正）。

## 4. 范围（file:line 全清单，逐条读过的）

### 4.1 `List(Interval)` 的直接出现

| 位置 | 事实 |
|---|---|
| `src/glibe/api/interval.gleam:70-88` | `all() -> List(Interval)` 本体 + 九个构造子字面量 + owner 批注 |
| `src/glibe/config.gleam:109-110` | `SettingsError.IncompleteTable(String, List(Interval))` / `UnknownInterval(Interval, String, List(Interval))` 两个变体携带 `List(Interval)` |
| `src/glibe/config.gleam:228` | `at_interval` 错误信息：`list.filter(interval.all(), present(table))` |
| `src/glibe/config.gleam:260` | `covers_all`：`list.filter(interval.all(), fn(interval) { … })` |
| `test/config_test.gleam:18-19` | `all_intervals_round_trip_test`：`list.length(interval.all()) == 9` + `list.each(interval.all(), …)` |

### 4.2 依赖 `all()` 的机制（更深层）

| 位置 | 事实 |
|---|---|
| `src/glibe/config.gleam:241-267` | `validate` / `covers_all`：运行时检查 `Dict(Interval, value)` 是否覆盖九个 interval |
| `src/glibe/config.gleam:218-237` | `at_interval` / `present`：查不到 key 时列出已有 interval |
| `src/glibe/config.gleam:270-285` | `describe_error`：把 `List(Interval)` 拼进错误信息 |
| `src/glibe/config.gleam:141-167` | `default_settings` 的两张 `Dict(Interval, value)` 表（`sma_for_bbm`、`branch_exit_leaf_size`） |
| `test/config_test.gleam:99-120, 124-133, 136-156` | validate / describe_error / unknown-key 三组测试 |
| `test/config_test.gleam:42-68, 70-95` | 两张 Dict 表与 `for_interval` 的测试 |
| `docs/STATE.md:404, 1841` | 历史记录里"all() 同步新增"的陈述（历史，不因本 issue 改写） |

### 4.3 数量

- **`List(Interval)` 直接出现**：1 个函数 + 2 个错误变体字段 + 2 处调用 + 1 组测试。
- **依赖机制**：config 的 `validate` 完整性检查一整套 + 6 组测试。
- **`Interval` type 本身（九个构造子）正确，不动**：R13 / R21 合规。

## 5. 影响评估

1. **冗余 / 漂移**：`all()` 的 list 是 type 构造子的第二份手写副本，无编译器同步；靠
   `length == 9` 测试兜底，是防御层叠加。
2. **更深的形状问题**：config 用 `Dict(Interval, value)` 表达"每个 interval 都有一个值"，
   Dict 的完整性编译器看不见，才需要 `validate` + `all()` 在运行时补。按 type-first，
   closed set 的全集映射应是穷尽 `fn(Interval) -> value` 的 `case`，加构造子时编译器强制补臂，
   `validate` / `all()` 整套可消除。**这是设计层判断，我不代决。**
3. **交互**：本错误与第四步（`Timeframe.databar_list → databar_dict`）是不同字段、不同模块，
   技术上可独立；但都涉及 `config`/`test` 区域，先后次序需 owner 一并考虑。

## 6. 需要 owner 裁决的分叉（另登待裁决文档）

两条要求需要对齐，我不自选：

- 本批注（2026-11-30）：使用方不该用 `List(Interval)`，是头上长头。
- 既有设计（`config.gleam` 模块文档 + `docs/STATE.md:404`）：`validate` 检查每张 per-interval
  表"覆盖全部 interval"，靠 `all()` 枚举实现。

**分叉（见待裁决文档的对应条目）**：
1. 只删 `all()` 的对外使用，`validate` 改用别的方式枚举（改动小，list 仍在系统内）。
2. 按 type-first 重构：把两张 `Dict(Interval, value)` 表改成穷尽 `fn(Interval) -> value` 的
   `case`，随之删除 `all()` / `validate` / `covers_all` / `SettingsError` 的 `List(Interval)` 字段
   / `describe_error` / 对应测试（改动大，彻底消除"头上长头"与运行时检查）。
3. 保持现状（违反 2026-11-30 批注）。

在裁决前，不改代码、不开始第四步。
