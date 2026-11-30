# ISSUE — 2026-11-29 — provider 原生类型进入 instrument（owner 当面指出）

> ## ⚠️ 本文 §5/§6 已作废（2026-11-30）
> owner 逐字裁定 *"你的问题完全不存在事实"*：本文 §5「是否需裁决」、§6「三选一分叉」
> 是我把 owner 的「转化」篡改成「合成」后制造的假冲突，整块作废。
> **以 `docs/ISSUE-2026-11-30-sourcebar-conversion-audit.md` 为准**（补缺查错 + 设计思路）。
> 本文 §1–§4 的事实定位（错误本体在 `instrument.gleam`）仍成立，保留备查。

> **性质**：owner 在 `src/glibe/instrument.gleam:1-7` 留下 `<**human: …**>` 批注，本轮要求
> 「单独报告 issue，并且先简单评估一下，到底有多少地方出现这样的错误影响哪些地方，
> 是否需要在做下一步类型改换之前完成纠正」。
> 本文**只报告 + 评估，不改代码、不核定设计**。修正方向中的分叉按本文件 §6 单列，
> 等 owner 裁决后再动。

## 1. owner 原话（逐字，来自 `src/glibe/instrument.gleam:1-7`）

> 我在你的 instrument.gleam 发现引用数据源的数据源内部sourcebar类型，说明你没有按照设计做。
> 按照设计，数据源数据类型是不得进入系统内部的，在数据源模块完成向标准SourceBar
> 对应interval变体的转换，进入系统instrument module内部的必须是glibe 标准的
> SourceBar变体，你现在的实现是错误的，混乱的，必然导致严重bug的。
> 这个问题，你需要单独报告 issue，并且先简单评估一下，到底有多少地方出现这样的错误
> 影响哪些地方，是否需要在做下一步类型改换之前完成纠正。

## 2. 设计依据（不是我的推断）

1. **R28**（`docs/RULINGS.md:875-896`）：每个 provider 保留自己的原生类型（IB 侧是
   `IbSourceBar`，Binance 侧是 `BinanceKline`），`to_sourcebar(native)` 是唯一出口；*"标准sourcebar不需要知道五花八门的外部
   sourcebar是什么模样，外来的自己负责标准化"*；provider 差异归属 adapter，标准层只有一份。
2. **冻结 glib 实证**：`glib/src/glib/domain/instrument.gleam` 只 import `Market` /
   `Interval` / `Timeframe`，**没有 import `ib.gleam`**；`IBSourceBar` 留在
   `glib/src/glib/ib.gleam:75-84`，出口是 `to_standard_sourcebar`（`:474-487`）。
   系统内部的 instrument 从不见 provider 原生类型。
3. **glibe 自己的文字**：`src/glibe/api/sourcebar.gleam:22-30` 逐字写
   *"what arrives from a data source is that source's own external bar — … `ib/sourcebar.IbSourceBar` … not this type"*，
   即 provider 原生类型与本模块的标准 `SourceBar` 是两个世界。
4. **标准入口已存在**：`src/glibe/desk_ingest.gleam:34-38` 的 `feed(..., sourcebar: SourceBar)`
   本来就是「标准 SourceBar 进入系统」的门；provider 原生 `IbSourceBar` 不该另开一条进入
   instrument 的路。

## 3. 错误位置（唯一的错误集中在一处，其余是下游）

### 3.1 错误本体：`src/glibe/instrument.gleam`

| 位置 | 事实 |
|---|---|
| `:17` | 模块文档写 `READS: … IbSourceBar` —— 把 provider 原生类型登记为本层读的类型 |
| `:95` | `import glibe/ib/sourcebar as ib_sourcebar` —— 系统内部模块 import provider 模块 |
| `:114-120` | 私有 `dispatch_compose` 的参数 `arriving_ib_sourcebar: ib_sourcebar.IbSourceBar`，compose 回调签名也带 `ib_sourcebar.IbSourceBar` |
| `:211-215` | pub `compose_ib_realtime_bar` 的参数 `arriving_ib_sourcebar: ib_sourcebar.IbSourceBar` |
| `:222-286` | 九个 `case interval` 臂把原生 `IbSourceBar` 交给 `ib_sourcebar.five_second_to_*` |

**这就是 owner 指出的错误**：provider 原生 `IbSourceBar` 在 instrument 层进入系统，且 instrument
的公开 API 上写着 provider 的类型名。此处有第二套「provider 专用入口」，与
`desk_ingest.feed` 的标准入口并存。

### 3.2 不算错误、但被错误牵连的位置

| 位置 | 判断 |
|---|---|
| `src/glibe/ib/sourcebar.gleam:153-337` | `IbSourceBar` 定义与九个 `five_second_to_*` **本就属于 provider 模块**，符合 R28/R50（`to_sourcebar` 的等价物），不是错误 |
| `src/glibe/api/sourcebar.gleam:15,24`、`src/glibe/binance/kline.gleam:34`、`src/glibe/timeframe.gleam:36` | 注释里把 `IbSourceBar` 当作**外部**类型提及，是边界说明，不是错误 |
| `test/glibe_test.gleam:710-734, 746, 793, 804, 833, 844, 877, 888, 920-943` | 测试按现有（错误）API 构造 `IbSourceBarFiveSecond` 并调用 `instrument.compose_ib_realtime_bar`；是错误 API 的下游，随修正一起改，不单独算错误 |
| `docs/RULINGS.md:5494-5500` | 历史记录：`compose_ib_realtime_bar` 的九臂 todo 曾被当作「复合 todo」实证；这是当时的事实记录，不因本 issue 改写 |

### 3.3 数量

- **错误本体 1 个模块**：`instrument.gleam`（1 处 import + 2 个函数签名 + 9 个调用臂 + 1 处文档）。
- **下游 1 个测试文件**：`test/glibe_test.gleam`（约 20 处）。
- **provider 模块 0 处需要改**——`ib/sourcebar.gleam` 本身的位置是对的。

## 4. 影响评估

1. **类型层面**：`Instrument` 的公开 API 依赖 `glibe/ib` 的实现类型。按 R28，换 provider
   或加第二个 provider 时，系统内部会被迫认识又一种 provider 原生 `SourceBar` 类型；这正是 owner 说的
   「混乱的，必然导致严重bug」——第二数据源进来时，instrument 要再开一条专用入口。
2. **语义层面**：`compose_ib_realtime_bar` 按 `interval` 键分派到九个合成函数，而
   `growing_target_sourcebar` 的变体本身已带目标 interval（R37）。两条 interval 来源
   并存于 instrument，正是 R23 禁止的「左手不知道右手是左还是右」。
3. **测试层面**：现有测试钉的是错误 API；修正后测试必须跟着换，否则钉住的是错的形状。

## 5. 是否要在第四步（list→dict）之前修正

**我的评估：需要先裁决，再决定顺序。**

- 从字段看，本错误涉及 `Timeframe.growing_target_sourcebar`，而第四步改的是
  `Timeframe.databar_list → databar_dict`，是两个不同字段，**技术上可各自独立**。
- 但两者都改 `instrument.gleam`、`test/fixture.gleam` 和 `Timeframe` 构造器；若先做第四步
  再修本错误，同一批文件要改两遍，且第四步的「类型检修」会在错误的边界上做一遍。
- owner 说「必然导致严重bug」，且本轮特意指名要在第四步之前看这一处；因此**不应把
  本错误带到第四步之后**。

## 6. 需要 owner 裁决的分叉（已按本轮要求登待裁决文档）

按现有 owner 语录，两条要求直接相撞，我不能自行选一条：

- 2026-11-13 逐字（记在 `src/glibe/ib/sourcebar.gleam:92-99`）：
  *"this field is in timeframe"*，`instrument.gleam` 读它、写它，并 `case interval` 分派到
  九个 `five_second_to_*`。
- 2026-11-29（本批注）：provider 原生类型不得进入 instrument，进入的必须是标准 `SourceBar`。

若 `Timeframe.growing_target_sourcebar` 字段仍由 instrument 读写，合成函数就得被调用方传入
`IbSourceBar` —— provider 原生类型必然经过 instrument；若把合成整体移出 instrument，则
`growing_target_sourcebar` 不再是 `Timeframe` 字段，与 2026-11-13 的裁定冲突。**这是 design 层的取舍，我不代决**，
在 `docs/PENDING_DECISIONS.md` 单独提出后停止，等裁决再进入第四步。
