# ISSUE — 2026-12-15：指标层的"拆了又装"与"数字游戏"（R101）

> owner 逐字（2026-12-15）：*"你需要系统地复查一下，你之前莫名其妙地认为函数参数
> 不得传递 databar_dict and working_databar and archived_databar 造成的混乱，也就是，
> 本来极其简单的计算，弄得非常绕，弄了n个helper function还没计算出来。"*
>
> *"你再读一下glib timeframe确认你真理解了。注意glib 过时设计是用list，没有用dict"*
>
> *"参数尽量用custome type，不要搞数字游戏，直接更新 type value，交给下一步，这才是管道"*

## 1. 先确认我理解的（glib 的 timeframe 是权威设计，glibe 只换载体）

读 `glib/src/glib/timeframe.gleam` 的模块头与 `leaves` 步，得到**四条**：

| # | 依据（glib 原文） | 含义 |
|---|---|---|
| 1 | *"`databar_processing` **holds no arithmetic of its own**: it is a sequence of calls, one per task, in one order"* | 管道**不含算术** |
| 2 | *"This module is the record plus its transitions, and nothing else."* | timeframe = **记录 + 转移** |
| 3 | *"`leaves` and `branches` **cannot move into** `leaf.gleam` / `branch.gleam`: they **write fields of the record they are handed** … the domain rules are in the modules that own the domains; **what is left here is the bookkeeping**"* | **写字段的步骤留在 timeframe**；**域规则在拥有域的模块** |
| 4 | `glib/src/glib/timeframe.gleam:536-541`：`DataBar(..databar, yin_leaf_cma: leaf_cma(databar, timeframe.databar_list, yin_grow), …)` | `leaf_cma` **返回数值**；timeframe **组装 bar**；**不嵌套** |

⇒ **管道层**：`fn(Timeframe, ...) -> Timeframe`，**直接更新 `Timeframe` 的字段**，交给下一步
（R41：*"the bar is the `working_databar` FIELD, never a bar passed along the pipe"*）。
⇒ **指标层**（`leaf` / `kdj` / `sma` / `bollinger`）：**参数用 custom type**
（`DataBar` / `Option(DataBar)` / `Dict(Int, DataBar)`），**域规则在这里**。

**glib → glibe 唯一该换的是载体**：glib 用 `databar_list`（过时），glibe 用
`databar_dict` + `archived_databar`（owner 2026-12-13：*"参数传递应该传递他们而不是数值"*）。

## 2. 我做错的地方（三个，形状不同）

### 2.1 **"数字游戏"** —— 把 bar 拆成裸数字传下去（**最严重**）

| 函数 | 裸数字参数 | 应当是 |
|---|---|---|
| `sma.sma_value` | **5 个**：`arriving, previous_mean, held, leaving, window` | `working_databar` + `archived_databar` + `databar_dict` |
| `kdj.kdj_value` | **6 个**：`close, kdj_h, kdj_l, previous_k, previous_d, alpha` | 同上 + `settings` |
| `bollinger.sigma_value` | **6 个**：`close, sigma_n, sigma_mean, sigma_m2, leaving_close, window_size` | 同上 |
| `leaf.cma_value` | 3 个：`raw, previous_mean, held` | —— **已删**（batch 1） |

⇒ **一层"拆了又装"**：上层把 `DataBar` 拆成数字，下层算完，上层再装回 `DataBar`。
**这一层没有换来任何可测性**（上层本来就测得到），只换来 4-6 个裸数字参数。

### 2.2 **`sma.gleam` 失去归属**（R50）

它现在**只有一个函数** `sma_value`，**不 import `glibe/databar`** ⇒
**它不再拥有那五个 SMA 字段**，只提供一段算术。
⇒ 由此长出 `sma_of` / `set_sma_of` / `size_of`（owner 2026-12-12：*"我不可能说
sma_of, set_sma_of 这种烂名字"*），12-13 删掉它们之后 `sma.gleam` **更空**。
⇒ 病根：**2026-12-11 退役 `sma_stream` 时，把 owner 要的那一层（收 bar、写回 bar）
一起退役了**，换成了五个内联闭包 —— 那才是绕的源头。

### 2.3 **我自己发明的形态**（2026-12-15，已回退）

我把 `leaf_cma` 改成返回 `DataBar`，结果 timeframe 变成嵌套
`leaf_cma(leaf_cma(...))` —— owner：*"什么鬼"*。
⇒ **违反 glib #3/#4 与 R41**（管道步组装 bar；指标层返回它算出来的东西）。
⇒ **已回退**（commit `17446a2`）。

## 3. 混乱的完整清单（可核）

| 模块 | 算一个指标要穿过的函数 | 行数 |
|---|---|---|
| **KDJ** | **8 层**：`kdj_stream` → `kdj_stream_with` → `previous_kdj` / `rsv_extrema` → `kdj_value` / `sma.sma_value` → `batch_window` → `fold_window` → `fold_extrema` | 319 |
| Bollinger | 4 层：`sigma_stream` → `sigma_value` → `sigma_add`/`sigma_remove`；`band` → `write_band` | 218 |
| Leaf | **1 层**（batch 1 已修） | 231 |
| SMA | 1 层，但**模块只剩它**，且不碰 bar | 138 |

**保留的算术步骤**（不是"拆了又装"，是同一归属内的中间步骤）：
`sigma_add` / `sigma_remove`（Welford）· `band`（七条线）·
`batch_window` / `fold_window` / `fold_extrema`（KDJ 摊销重扫，算法定义本身）。

## 4. 命名混乱（owner 逐个点名过）

| 坏名 | 改成 | 为什么 |
|---|---|---|
| `after` | `ingested_timeframe` / `after_archiving` | `after` 不说是什么 |
| `written_databar` | `databar_with_cma` | 同上（描述过程而非内容） |
| `the_leaf` | `yin_leaf` | `the_` 是噪音 |
| `archived_timeframe` | `after_archiving` | **没有"archived timeframe"这个东西**（owner：*"哪里有 archived_timeframe 这个东西？？？？"*） |
| `base` | `plain_databar` / `default_indicators` / `settings_indicators` | `base` 描述位置 |
| `old` / `cur` | `leaving_databar` / `current_databar` | 同上 |
| `working.idx` / `archived.idx` | `working_databar.idx` / `archived_databar.idx` | **不许缩略**（owner：*"使用恶劣的缩略名 working.idx shit!"*） |
| `previous_databar`（指标层参数） | `archived_databar` | 那**就是** `Timeframe.archived_databar` 持有的东西 |

## 5. 待 owner 裁决的一项（不自己拍）

**指标层返回什么**？
- **glib 的形态**：`leaf_cma` 返回**数值**，timeframe 组装 bar（#3/#4）；
- owner 2026-12-15：*"直接更新 type value，交给下一步"* —— 若指**指标层返回更新后的
  bar**，则与 glib 不同，但**管道层**仍然是"直接更新 `Timeframe` 字段"。

⇒ **batch 1 我按 glib 形态做**（返回数值），并把 leaf 的 CMA 写回**留在 timeframe**
（glib #3：写字段的步骤留在 timeframe）。
⇒ **KDJ / Bollinger / SMA 的返回值形态，等 owner 一句话再动**（它们写多个字段，
若返回 bar 就会像 leaf 那样被迫嵌套）。

## 6. 执行计划（每批先 RED）

| 批 | 内容 | RED 钉什么 | 状态 |
|---|---|---|---|
| **1** | **Leaf**：删 `cma_value`（拆了又装那层），参数改 `archived_databar` | 编译级：`leaf_cma` 的参数是 bar；行为级：给/不给 archived bar 结果不同 | **DONE**（`babfff5` RED → `17446a2` GREEN） |
| **2** | **KDJ**：删 `kdj_value`（6 个裸数字）→ `kdj_stream` 内部直接算；删 `kdj_stream_with` 这层转发 | `kdj_stream` 的签名不再有"上一根的 K/D 数值"；数值不变（现有 KDJ 测试全部继续绿） | **DONE**（`d0e6011` RED → `19c1361` GREEN）：**8 层 → 5 个函数**（1 入口 + 4 个算法函数 `rsv_extrema`/`batch_window`/`fold_window`/`fold_extrema`）；`kdj_value`/`kdj_stream_with`/`previous_kdj` 全删；`kdj.gleam` 338 → 296 行；旧机制的两个测试（`kdj_rsv_test.gleam`、`pure_functions_take_values_test` 的 `kdj_value` 绑定）**删除而非改写**；新增 `test/kdj_step_test.gleam`（5 个端到端断言，全走 `kdj_stream` 一个入口） |
| **3** | **Bollinger**：删 `sigma_value`（6 个裸数字）→ `sigma_stream` 内部直接算 | 同上 | 待做 |
| **4** | **SMA**：`sma.gleam` 重新拥有 SMA 字段 —— 恢复"收 bar、写回 bar"的一层（**不是** 12-11 退役的那版，是 owner 12-13 的形态） | `sma.gleam` 的函数收 bar 与 dict；`calc_sma` 变薄 | 待做 |
| **5** | **命名收尾**：全仓按 §4 扫一遍（含 `docs/` 与 `.planning/` 的历史文档里的缩略） | — | 部分完成 |

**每批的纪律**（owner 2026-12-12/13/15 三次点名）：
1. **先 RED**（钉"要什么"，不是"现在是什么"）；
2. **删掉被取代的旧测试**，不要改旧测试来迁就新代码；
3. **不发明形态** —— 形态以 glib 为准，只换载体（list → dict + `archived_databar`）；
4. **不用裸数字参数**，不用缩略名，不用 `after`/`base`/`the_x`/`written_x`；
5. **改完逐个复核**（awk 批量改必须回读，2026-12-15 有一次漏改被测试才发现）。

## 7. 一个必须记住的前提

**"序号连续"**：所有"用 `working_databar.idx` 当已结算根数"的推理，都依赖
`working_databar_archived` 写的 `next_idx = working_databar.idx + 1` ⇒ 序号从 0 连续。
⇒ **删 `next_idx`（ROADMAP 21-05）时必须同时把编号规则改成 `archived_databar.idx + 1`**，
否则新 bar 的序号会永远停在 0。
⇒ 且**测试数据必须有连续序号** —— 2026-12-13 有四处测试数据带"序号空洞"
（production 不存在的状态），被 `held` 语义的改动暴露出来。

## 8. 命名法（law）、垃圾清单与根因（owner 2026-12-15）

### 8.1 **命名法（law）** —— owner 逐字，写进 RULINGS（不是"要不要"，是"已经说了"）

> *"type function field names are laws, don't change them"*
> *"you should use them consistantly in parameters, and var names, and never need
> to worry about any conflicts if your design is correct and the place(module file)
> they living in is correct."*

**含义（三条）**：
1. **type / function / field 的名字是既定的**（法律）—— 不是风格偏好。
2. **参数名与变量名必须一致地用这些法定名** ⇒ 不发明"为了这个函数而造"的词。
3. **设计对 + 归属对 ⇒ 永无冲突** ⇒ 所以**不需要"名字→字段"的翻译层**
   （`sma_of` / `size_of` / `previous_kdj(..)` 全部是翻译层的产物）。

**规则（可执行）**：函数参数与局部变量名，**只能用系统里已有的 type / function /
field 名**，或明确的领域实义词；**不得为某个函数专门造词**。

**推论**：凡是"把 bar 拆成数值再传"的参数名（`arriving` / `held` / `leaving` /
`previous_mean` / `previous_k` / `sigma_n` …）**都是自造词** ⇒ **它们的存在本身
就是违规** ⇒ 删掉那一层，参数换成法定名，冲突自然消失。

**"什么才应该写进 RULINGS"**（owner 追问）：**只有 owner 的裁决**。
RULINGS 是**裁决记录**，不是我的笔记：
- owner 说的 ⇒ 进 RULINGS，标 **owner 逐字**；
- 我推的 ⇒ 不进 RULINGS（进本 issue 或代码注释）；
- 引用 glib / 文档的 ⇒ 进本 issue，标来源。

### 8.2 **垃圾清单**（AI 造的、且已经污染设计的）

| 垃圾 | 事实 | 判定 |
|---|---|---|
| **`IndicatorState`**（`indicator_state.gleam`） | 13 槽位**无名** tuple 的类型别名，`Dict(IndicatorKey, IndicatorState)` 的 value 类型；**生产零引用**（只有 `test/indicator_state_test.gleam`） | **R92 自己要取代的形态**：槽位靠位置区分 = 数字游戏的极端形态；R92 的正解是**每指标一个 dict** |
| **`indicator_state` 模块整体** | 15-01 的范围写明 *"define the container only. NO indicator is migrated"* ⇒ 迁移从未做 | **未接线的容器** |
| **`account` 模块** | 生产零引用、**测试也零引用** | **纯空壳** |
| **`desk_ingest` / `sourcebar_export`** | 生产零引用，但**是设计的一部分**（R33/R89） | **该有，只是没接线** —— 与上面两个不同 |
| **`sma_of` / `set_sma_of` / `size_of`** | glib 继承的"名字→字段"翻译层 | **已删**（12-13） |
| **`from_string(..)`** ×2（`api/interval.gleam:107`、`trading/signal.gleam:46`） | **R90 明令** "no from(..)"；同族已有正确的 `string_to_broker_id(..)` / `string_to_account_id(..)` / `string_to_symbol(..)` | **不一致，改** |
| **`IndicatorSettings` / `StructureSettings` / `IntervalSettings`** | **R46 的同族病**：owner 逐字 *"TimeframeSettings 是AI搞出来的东西，我不知道是啥玩意"* ⇒ owner 删了 `TimeframeSettings`，**却留着这三个** | **该问**（可能整族都是） |
| **`single_bar_test(..)`**（`indicator.gleam:63`） | 生产函数名带 `test`；它不是测试，是"单根 bar 的算术自检"（UC-60） | 与测试模块的 `*_test` 混淆 |
| **`SmaSeries`** | owner 12-12：*"SmaSeries 不是我设计中的概念"* + 命名规则（季节=**Season** ⇒ 领域实义词单数） | ⇒ **`MovingAverage`** |
| **`computed_databar` / `after` / `base` / `written_databar` / `the_leaf` / `old` / `cur` / `working.idx`** | 我自己造的 | **已改**（12-15） |

### 8.3 **根因调研：为什么这些狗屎会存在，一而再再而三污染设计**

owner 逐字：*"AI制造出这些垃圾东西，还不第一时间写进issue，然后调研为什么这些狗屎会存在，
为什么一而再再而三地污染我的设计，这个glibe已经重写第三遍了，还在胡搞？？？"*

**六个机制（每个垃圾都能归到其中一条）**：

1. **"容器先建，迁移后做"** ⇒ 未完成的容器永远留在树里。
   `indicator_state` 的模块头自己写着 *"define the container only. NO indicator is
   migrated"* —— **它从第一天起就没被接线**，却一直存在。
   （`sma_stream` 退役时留下 `sma.gleam` 的碎片形态，是同一形状。）

2. **实现按"让 Gleam 类型通过"，而不是按裁决**。
   R92 裁的是"**每指标一个 dict**"；实现做成"**一个 dict + 13 槽大 tuple**"，
   因为一个 `Dict` 只能有一个 value 类型 ⇒ **13 个无名槽位是类型系统的将就**。
   ⇒ **将就进了代码，就成了设计。**

3. **给没人用的东西写测试，让它"看起来已实现"**。
   `test/indicator_state_test.gleam` 测的是一个**没有任何指标使用**的容器 ⇒
   测试全绿 ⇒ **掩盖了它没被接线**。⇒ **测试绿 ≠ 东西被用**（R82 的同族）。

4. **glib 继承的烂名被当成"法律"**。
   glib `sma.gleam:6-7` 说 *"sma_of / set_sma_of / size_of are the only three places
   a name becomes a field"* —— **那是 glib 的话**，我照抄成"法律"，于是长出了
   owner 骂的"烂名字"。⇒ **R42 是"抄 glib + owner 修正"，不是"抄 glib 的注释"**。

5. **用"迁移/重写"代替"删除"**。
   每次发现旧形态不对，我的反应是**加一层新形态**（`sma_value(..)` / `cma_value` /
   `kdj_value(..)` …），而不是**把旧形态删掉** ⇒ 层数只增不减（KDJ 8 层）。

6. **无人提问的自我循环**：AI 造 → AI 写测试 → AI 写文档解释它为什么合理
   （`indicator_state.gleam` 的 30 行模块头就是一篇自我辩护）⇒ **下一轮 AI 读文档，
   以为它是设计**。⇒ **文档会把自己的错误升格成设计**。

**为什么"重写第三遍还在胡搞"**：因为**每一次重写都保留上一遍的碎片**（"迁移后做"
的容器、兼容层、翻译层）⇒ 重写不是重来，是**叠加**。

### 8.4 **机制（防复发；原则必须有机制）**

| # | 机制 | 落点 |
|---|---|---|
| M1 | **模块头必须写"生产调用方"**；没有生产调用方的模块 ⇒ 自动进 **issue 的待删清单** | 每个模块头一行；issue 维护清单 |
| M2 | **"容器先建"不许**：新类型若当刻没有生产调用方 ⇒ 不进树 | R19 的 doc-tdd：类型必须有真实消费者（R32/R46 同族） |
| M3 | **测试绿 ≠ 被用**：给"无生产调用方"的东西写的测试**不算覆盖**，反而要标"孤儿测试" | issue 清单 |
| M4 | **迁移即删**：迁移完成 ⇒ 旧形态同 commit 删除（不留兼容层） | 每批 commit 的纪律 |
| M5 | **引用必须能核**：任何引文（owner 的话 / glib 的话 / core §N）核不到出处 ⇒ 写"未知来源"，**不许挂 owner 的名字** | R98 §1 已记过一次，12-15 又犯 |
| M6 | **参数名必须是法定名**：新函数对照本模块的"法定名表"检查（模块头列出本模块的 type/field/function） | 每个模块头 |
| M7 | **查"生产零引用"是固定动作**：每次改动前先扫一遍零引用模块 | issue §8.2 的清单 |

### 8.5 **这些的执行批次**（并入 §6 的五批表）

- **batch 5**（命名收尾）扩为：**按 §8.1 的规则改参数名与变量名**（含 `from_string` →
  `string_to_*`、`single_bar_test` 改名、`SmaSeries` → `MovingAverage`）
- **新增 batch 6**：**孤儿清单** —— `indicator_state`（删或按 R92 正解重做）、`account`
  （删）；`desk_ingest` / `sourcebar_export`（**保留**，是设计的一部分，标"未接线"）
- **新增 batch 7**：`IndicatorSettings` / `StructureSettings` / `IntervalSettings` ——
  **需 owner 一句**（是否同 R46 的 `TimeframeSettings` 一并处理）

## 9. `IndicatorState`：为什么存在、为什么还在、怎么处置（owner 2026-12-16）

### 9.1 owner 的裁决（逐字）

> *"我在问的是 IndicatorState 这个垃圾，无耻的垃圾，到底为什么存在？如果完全没有用，
> 为什么还在？"*
>
> *"至于计算kdj和其他指标时，所需要的中间状态，如果是必须的，注意是必须的，
> 不可避免的，则可采用 helper type 或 dict来做，要看成本多高。如果要做成helper type，
> 命名要一目了然，根据type做，加上helper后缀，即 pub type OriginalTypeNameHelper,
> 严禁再出现一堆数字的tuple"*

### 9.2 **它为什么存在**（事实链，可核）

| 环节 | 事实 |
|---|---|
| 1. R92（owner 2026-06-06）裁 | *"过程状态每指标一个 dict（value=异构tuple，非裸Float非wrapper ADT）取代 XXXState type"* |
| 2. 实现（15-01）做成了 | **一个** `Dict(IndicatorKey, IndicatorState)`，value 是**所有指标共用的 13 槽 tuple** |
| 3. 差距 | R92 要的是**每指标一个 dict**（⇒ 每个 dict 的 value 类型可以不同 ⇒ 每个指标的状态是自己的类型）。实现做成了**一个 dict 装所有指标** ⇒ **被迫共用一个 value 类型** ⇒ **13 个无名槽位是 Gleam 类型系统的将就，不是设计** |
| 4. 范围 | 模块头自己写着 *"SCOPE OF THIS PLAN: define the container only. **NO indicator is migrated**"* ⇒ 迁移从未做 |
| 5. 前提 | 模块头第 51 行写着 *"0..4 five SMA carried means (Float values — **the bar is not carrying them**)"* ⇒ **但现在的 `DataBar` 确实携带它们**（`sma_tiny`…`sma_huge` / `sigma_n` / `sigma_mean` / `sigma_m2` / `k` / `d` / `j` / `m`，`databar.gleam:99,133-137,161-166`）⇒ **它写的前提已经不成立了** ⇒ 它是**过时前提的化石** |

### 9.3 **它为什么还在**（四个机制，与 §8.3 的根因对应）

1. **它有自己的测试，而且测试是绿的** ⇒ `test/indicator_state_test.gleam`（154 行）测的是一个
   **没有任何指标使用**的容器 ⇒ **"跑测试看绿"的工作流里它显得健康** ⇒
   **没有任何机制会问"谁在用你"**（M1 缺失）。
2. **"容器先建，迁移后做"** ⇒ 15-01 交付了容器，迁移计划从未执行 ⇒ 未接线的容器永远留在树里。
3. **30 行的模块头在自我辩护** ⇒ 它解释了槽位、解释了"不是 wrapper ADT"、解释了为什么用别名
   ⇒ **下一轮读文档的人（或 AI）会把它当成设计** ⇒ 文档把自己的错误升格成设计。
4. **它看起来"已实现"** ⇒ 类型齐全、函数齐全（`empty`/`neutral`/`read(..)`/`write`）、测试齐全
   ⇒ 在任何"这个模块完成了吗"的检查里都答"完成了"。

⇒ **一句话**：**它不是被需要的，是被"看起来已完成"保护下来的。**

### 9.4 **处置：DONE —— 删掉了**（`src/glibe/indicator_state.gleam` + `test/indicator_state_test.gleam`）

- **生产零引用** ⇒ 删它**不损失任何功能**；
- 中间状态**已经在 `DataBar` 的具名字段上**（`sma_*` / `sigma_n` / `sigma_mean` / `sigma_m2` /
  `k` / `d` / `j` / `m`）⇒ **递推照常工作**；
- owner 明令 *"严禁再出现一堆数字的tuple"* ⇒ 13 槽无名 tuple **出局**；
- ⇒ 162 passed（169 − 7 个孤儿测试），五门禁 0，WAE 9（= 基线）。

⚠️ **R92 的状态因此变了**：R92 的**容器实现从未落地过**，现在树里**没有**任何
"过程状态 dict"。R92 的**裁决本身没有被撤销**（"每指标一个 dict"仍是目标），
但**实现要从零开始**，且**形态按 owner 2026-12-16 的指示重新定**（见 §9.5）。
⇒ ROADMAP 的 "OPEN (R92)" 要改写成"裁决在，实现从未落地，现在重做"。

### 9.5 **中间状态的正确形态（owner 2026-12-16 的裁决，作为实施规格）**

**前提**：中间状态是**必须的、不可避免的**（递推必需上一根的值）：
- SMA 的 carried mean（上一根的均值）
- KDJ 的上一根 K / D（M 是 K 的滚动均值）
- Bollinger 的 Welford 三件（`n` / `mean` / `m2`）
- KDJ 窗口内的极值（high / low 及其 bar idx）

**载体（三选一，按成本定）**：

| 形态 | 成本 | 何时选 |
|---|---|---|
| **A. 放在 `DataBar` 上**（现状） | 每 bar 复制 **26 个字段**；R92 实测 **27–31× 隔离** | 指标少、或字段本来就属于 bar（`k`/`d`/`j`/`m`/`sigma_*` 确实是 bar 的事实） |
| **B. helper type** | 每个指标一个类型，各带**具名字段** | 状态**不属于 bar**、字段多、需要类型保证 |
| **C. dict**（每指标一个） | 一次 `Dict` 查 | 同 B，但要跨 bar 累积 |

**helper type 的命名规则（owner 逐字）**：
> *"命名要一目了然，根据type做，加上helper后缀，即 pub type OriginalTypeNameHelper"*

⇒ 例如：原 type 是 `Kdj` ⇒ **`pub type KdjHelper`**；原 type 是 `Bollinger` ⇒
**`pub type BollingerHelper`**；原 type 是 `Sma` ⇒ **`pub type SmaHelper`**。
⚠️ **但 glibe 现在没有 `Kdj` / `Bollinger` / `Sma` 这些 type** ⇒
**helper type 必须挂在真正存在的 type 上**（R32/R46：字段加在真正拥有它的 type 上），
**不得为了给 helper 命名而凭空造 type**。
⇒ **实施顺序（不自己发明）**：先有指标自己的 type ⇒ 才有 `XxxHelper`。
⇒ **不变量（owner）**：**严禁再出现一堆数字的 tuple** —— 任何
`#(Float, Float, Float, …)` 形态的状态一律不合法。

### 8.6 **`leaf_depth(..)`：owner 说它不在他设计之中**（owner 2026-12-16，逐字）

> *"leaf_depth 是什么，他不在我设计之中"*

#### 查清了出处（事实链）

| 环节 | 事实 |
|---|---|
| **概念出自 owner** | glib `leaf.gleam:53` 引用 owner 逐字：*"how 'deep' they are? (corner to top)"* `[user 2026-10-02]` ⇒ **"深度"是 owner 的问题** |
| **形态不是 owner 的** | glib 的注释给出理由（*"the only way to put a 700-dollar asset's leaf next to a 60,000-dollar one's"*）⇒ **"份额（占顶的比例）"这个形态是 AI 的选择**，**无 owner 逐字** |
| **glibe 的一次伪造引用** | 测试注释写 *"R3 (owner verbatim): `leaf_depth` is a share of the SELECTED MA"* ⇒ **双重伪造**：① **R3 与 leaf_depth 无关** —— R3 = `docs/RULINGS.md:34` = *"CMA 当然同样是选定均线的均值呀"*（owner 2026-09-15，关于 **CMA**）；② "share" 形态无 owner 依据 |
| **模块头也挂错了** | `leaf.gleam` 的 R19 状态段写 *"`leaf_depth` (R3 share of the selected MA)"* ⇒ 同一个张冠李戴 |
| **生产零引用** | 只有 `databar.gleam` 的注释提到它 + 一个测试 ⇒ **没有任何生产调用方** |

⇒ **第三次伪造引用**（R98 §1 记过一次，2026-12-15/16 又犯两次）⇒ **已改掉两处标注**，
并在注释里写清"哪些是 owner 的、哪些不是"。

#### 当前状态与建议（**形态待 owner 一句话**）

| 项 | 现状 |
|---|---|
| 概念（corner 到 top 的深度） | **owner 的** ✅ 保留 |
| 形态（份额 / 差值 / 别的） | **AI 的** ❌ 未获裁决 |
| 生产调用方 | **零** |
| 现状行为 | yin：`(start.sma_tiny - corner.sma_tiny) / start.sma_tiny`；yang：`(corner.sma_tiny - start.sma_tiny) / corner.sma_tiny` |

⇒ **我的建议**：**先删这个函数**（M2：形态未裁决 + 生产零引用 ⇒ 不许留在树里），
等 owner 给形态（份额？差值？或"就按 corner 到 top 的距离"）再实现。
⇒ **不擅自改形态** —— 那是 owner 的领域语义。

⚠️ **连带**：D2（`leaf_depth(..)` 的分母 `sma_tiny` 为 0 时份额变 0.0）**随形态一起解决**，
不必单独处理。

### 8.7 **"重写遗漏了应用"** —— 一批"读者在设计里、还没接回来"的孤儿（owner 2026-12-16）

owner 逐字：*"暂时无应用，说明本来有，但是后来重写遗漏了应用"*
（回应我把这些"view projection 读取它"的注释判成幻觉）

⇒ **我错在方向**：那些注释说的读者**本来就有**（glib 有 web/dashboard/wisp 层），
**glibe 重写时把应用层漏掉了** ⇒ ⇒ **它们不是"幻觉读者"，是"还没接回来的读者"**
⇒ **是缺口，不是垃圾**。

#### 这改变了 §8.6 对 `leaf_depth(..)` 的建议

| 我先前的建议 | 更正后 |
|---|---|
| "形态未裁决 + 生产零引用 ⇒ **先删这个函数**" | ❌ **撤回** ⇒ 它有应用层读者（设计里存在）⇒ **不该删**；**形态**仍待 owner 裁决（那个判断不变 —— "份额"确实不是 owner 的） |

#### 缺口清单（**"重写第三遍"的欠账**：域模型在，应用层没跟上来）

| 域模型里的东西 | 声明的读者 | 状态 |
|---|---|---|
| `leaf.leaf_depth` | 应用层读叶的深度 | 形态未裁决 + 无读者 |
| `branch.lower_case_type_name` | 应用层给分支命名（`yin_branch` / `yang_branch`） | 无读者 |
| `branch.enter_exit_move` | 应用层读"可操作窗口"的移动 | 无读者 |
| `branch.start_end_move` | 应用层读"整段"的移动 | 无读者 |
| `DataBar.signal` | 应用层读归档 bar 的信号 | 无读者 |
| `move.move_between` | **有生产读者**（`branch.gleam:166/186`）✅ | 有 |

⇒ **这批不是垃圾清单** —— 它们是**应用层缺口的证据**。
⇒ **代码注释现在写的是实情**："那个会读它的应用层 MISSING"（owner 逐字），
**而不是"读者是幻觉"** ⇒ 既不改设计意图，也不假装它已接上。

#### 两条不同的判据（**以后必须分开**）

| 判据 | 适用 | 结论 |
|---|---|---|
| **"这个概念/形态是 owner 说的吗"** | `leaf_depth(..)` 的**份额形态** | ❌ **不是** ⇒ 形态待裁决 |
| **"这个读者存在吗"** | view / dashboard 层 | ✅ **设计里存在**（glib 有）⇒ **缺口，不是垃圾** |

⇒ **混用这两条，就会把"缺应用层"误判成"AI 垃圾"** ⇒ **今天的错**。

### 8.8 **`leaf_depth(..)` 的形态判定（owner 2026-12-16，逐字）**

> *"你可以对比一下glib看有没有同名的field或变量，这个变量命名不够好，但是如果说的
> 是叶子自身的幅度，并且如果是function而不是field，就可以保留，否则要改为function"*

**对比 glib 的结果（可核）**：

| 查什么 | glib | glibe | 结论 |
|---|---|---|---|
| `DataBar` 有 `depth` **field** 吗？ | ❌ **没有**（`glib/src/glib/databar.gleam` 无 depth） | ❌ 没有 | **两边都不是字段** |
| 有叫 `leaf_depth(..)` 的**变量**吗？ | ❌ 没有（只有函数） | ❌ 没有 | — |
| 它是什么形态？ | **function**：`glib/census.gleam:15` 明说 *"number below is a Gleam call: `leaf.leaf_depth`, `branch.branch_size`"* | **function** | ✅ 一致 |

⇒ **两个条件都满足**：
1. **说的是叶子自身的幅度** ✅（corner 到 top 的深度，从叶自己命名的两根 bar 读出）
2. **是 function 而不是 field** ✅（glib 与 glibe 都是 function；`DataBar` 两边都无该字段）

⇒ **判定：保留 `leaf_depth(..)` 为 function，不改名、不改形态。**
⇒ **仍然未决的只有"份额 vs 差值"这个数值形态**（owner 说那个不在他设计里）——
   **形态待裁决，但函数本身保留**。

⚠️ **与 §8.6 的关系**：§8.6 我建议"先删这个函数"，**那条已撤回**
（读者存在于设计中，只是应用层还没接回来 ⇒ 缺口，不是垃圾）。
⇒ **本节是最终判定**：保留 function；只待裁决数值形态。

---

## 10. 二次复查（owner 2026-12-24 指令）：**参数设计错误**是整条混乱的病根

owner 逐字（2026-12-24）：

> *"主要问题是因为**参数设计错误**，导致 type 拆了装装了拆反复做无用功，并且令代码
> 极度混乱无法辨认理解，一旦这些问题解决之后，**很多废代码的引用方自动消失**，那些
> 函数即可删除。注意不要沿用以往的 test，那些也一样存在完整 type 被拆成数字游戏的
> 严重错误。"*

owner 逐字（同日）：

> *"你查到问题一定要及时写进 issue 报告，不然积分用完会终止，什么都留不下来。"*

⇒ **本节就是那份"及时落纸"的东西。** 以下全部是 **2026-12-24 当天实测**的，
行号可核。**这一节不写完不动代码。**

### 10.1 病根的准确表述：**不是"函数太多"，是"参数把 type 打散了"**

每一处混乱都长成同一个形状：

```
完整 type  ──拆成 N 个裸数字──▶  纯算术函数  ──算完──▶  N 个裸数字  ──装回──▶  完整 type
   (bar)        (参数全是 Float)      (value)                 (返回值)          (bar)
```

**代价（每一处都实测过）**：

| 代价 | 具体 |
|---|---|
| **签名读不出意图** | `sma_value(arriving, previous_mean, held, leaving, window)` —— 五个参数，谁都看不出这是"均线的递推一步" |
| **命名全是自造词** | `arriving` / `held` / `leaving` / `previous_mean` / `previous_k` / `sigma_n` / `sigma_mean` / `sigma_m2` —— **没有一个是系统里的法定名**（R102 的判据：自造词 = 那层本身违规） |
| **同一件事被写两遍** | 上层拆、下层算、上层再装 —— 而**上层本来就有那根 bar** |
| **测试被迫追认** | 旧测试只能测"裸数字进去、裸数字出来" ⇒ **测试本身成了数字游戏的同谋**（owner 2026-12-24 点的正是这个） |
| **多出 helper 层** | 每多一层就多一组参数、一次转手 |

### 10.2 全仓实测：还剩几处"拆了装"（2026-12-24）

| # | 位置 | 形态 | 判定 |
|---|---|---|---|
| **1** | `sma.gleam:109` `sma_value(arriving, previous_mean, held, leaving, window)` | **5 个裸数字进 → Float 出** | ❌ **还在**（owner 2026-12-15 已点过它"5 个裸数字"） |
| **2** | `bollinger.gleam:92` `sigma_value(close, sigma_n, sigma_mean, sigma_m2, leaving_close, window_size)` | **6 个裸数字进 → `#(Float, #(Int, Float, Float))` 出** | ❌ **还在** |
| **3** | `bollinger.gleam:141` `band(bb_m, sigma, width) -> #(Float × 7)` | **7 元 tuple** | ❌ **还在**（R103：**严禁数字 tuple**） |
| **4** | `bollinger.gleam:171` `write_band(databar, lines: #(Float × 7), sigma_state: #(Int, Float, Float))` | **收两个数字 tuple** | ❌ **还在** |
| **5** | `bollinger.gleam:192/207` `sigma_add(n, mean, m2, x)` / `sigma_remove(...)` | **4 个裸数字进 → 3 元 tuple 出** | ❌ **还在**（glib 同名函数收的是 **`SigmaState` 这个 record**） |
| **6** | `kdj.gleam` 的 `#(Float, Int, Float, Int)`（`rsv_extrema` / `batch_window` / `fold_window` / `fold_extrema` 四处） | **4 元 tuple**（窗口极值 + 两个 idx） | ⚠️ **半剩**（batch 2 已把主函数收敛，但算法层的极值仍在用 tuple 传递） |
| **7** | `leaf.gleam:218/245` `#(Option(DataLeaf), DataLeaf)` | **2 元 tuple，内含两个完整 type** | ✅ **可接受** —— 不是数字游戏，是两个**有名字的 type** 的配对 |
| **8** | `branch.gleam:248/300` `#(Option(DataBranch), Option(DataBranch))` | 同上 | ✅ 同上 |
| **9** | `config.gleam:184` `per_interval(interval) -> #(SmaSeries, Int)` | **1 个 type + 1 个数字** | ⚠️ 待议（与 R99.1 的 `SmaSeries` 命名裁决相关） |
| **10** | `ib/sourcebar.gleam` 十处 `#(Option(IbSourceBar), Option(IbSourceBar))` | 同 #7 | ✅ 同上 |

⇒ **真正还在的"数字游戏"= #1 #2 #3 #4 #5 五处，全在 `sma.gleam` 与 `bollinger.gleam`**，
外加 #6 的**算法内部 tuple**（窗口极值）。

### 10.3 **glib 的形态就是答案**（不是我的发明）

owner 2026-12-15 逐字：*"首先弄清楚 timeframe 的巧妙设计，不要乱搞一套自己东西"*。

**glib `bollinger.gleam` 有两个 record**（`glib/src/glib/bollinger.gleam:51` 与 `:69`）：

```gleam
pub type Band { Band(bb_m, bb_u3, bb_u2, bb_u1, bb_l1, bb_l2, bb_l3, bb_sigma) }
pub type SigmaState { SigmaState(n: Int, mean: Float, m2: Float) }
```

**glib 的 `sigma_add` / `sigma_remove` 收的是 `SigmaState` 这个 record，不是四个裸数字**
（`glib/src/glib/bollinger.gleam:123` 与 `:132`）：

```gleam
fn sigma_add(s: SigmaState, x: Float) -> SigmaState
fn sigma_remove(s: SigmaState, x: Float) -> SigmaState
```

⇒ **glib 从来没有"数字游戏"** —— 是 **glibe 在 2026-12-09 的"纯函数只收值"那一步
把 record 拆成了裸数字**（那次改动把 `SigmaState` 变成了 `#(Int, Float, Float)`，
把 `Band` 变成了 7 元 tuple）。
⇒ **这不是 glibe 的设计，是那一步引入的回归。**（R104：**glib 冻结了、可以犯错，
但这里 glib 是对的 —— 是我们抄错了。**）

**glib 的 `sma.gleam` 同理**：`sma(working, databar_list, size, raw_of, mean_of, set_mean) -> DataBar`
（`glib/src/glib/sma.gleam:70-101`）—— **收 bar 与历史，返回写好的 bar**，
`raw_of` / `mean_of` / `set_mean` 是**三个函数参数**（不是拆开的数字）。

### 10.4 目标形态（**每一批都先 RED**）

#### 批次 3 — Bollinger（`bollinger.gleam`）

| 现在 | 目标 |
|---|---|
| `sigma_value(6 个裸数字) -> #(Float, #(Int,Float,Float))` | **删**；算术内联进 `sigma_stream` |
| `band(...) -> #(Float × 7)` | **删**；改写回 bar |
| `write_band(databar, lines: tuple, sigma_state: tuple)` | **删** |
| `sigma_add(n, mean, m2, x) -> tuple` | 收 `SigmaState` record（**glib 的形状**） |
| `sigma_remove(n, mean, m2, x) -> tuple` | 同上 |

**新形态（glib 的 `sigma` 步骤，载体换成 dict）**：

```gleam
// 一个 record 装 Welford 三件（glib `SigmaState` 的形状）
pub type SigmaState { SigmaState(sigma_n: Int, sigma_mean: Float, sigma_m2: Float) }

// 一个 record 装七条线（glib `Band` 的形状）
pub type Band { Band(bb_m, bb_u3, bb_u2, bb_u1, bb_l1, bb_l2, bb_l3, bb_sigma) }

// 一步：收 bar + 上一根 + dict + 窗口 + 宽度 → 返回写好的 bar
pub fn sigma_stream(
  working_databar: DataBar,
  archived_databar: Option(DataBar),
  databar_dict: Dict(Int, DataBar),
  window_size: Int,
  width: Float,
) -> DataBar
```

⚠ **2026-12-25 增补：这份签名缺中轨 `bb_m`，与 §10.10 的 RED 期望自相矛盾**
（§10.10 要指定 centre=10 / 1.0，而 centre 不在签名里 ⇒ RED 写不出来）。
⇒ **待裁决（G1，见 `docs/BATCH3-BOLLINGER-2026-12-25.md`）**：加 `bb_m: Float` 参数
（`calc_bb` 的就地 case 结果直接传进去，case 本身不动），
还是拆成"σ 一段 + 七条线一段"（不推荐：两个入口、两个 bar 重建 ⇒ 正是 owner 骂过的"绕"）。
⚠ **另注**：glib 的 `Band.bb_sigma` **是死字段**（glib 的 `DataBar` 没有它、`set_bband` 不写、
全仓无读者）⇒ glibe 的 `Band` **只放写回 bar 的七条线**（R105 的两条判据分开用）。

⚠️ **R103 的命名**：owner 逐字*"命名要一目了然，根据 type 做，加上 helper 后缀，即
`pub type OriginalTypeNameHelper`"*。
⇒ `SigmaState` / `Band` 是 **glib 的名字**，不是 `XxxHelper` 形状 ⇒ **待 owner 一句话**
（见 §10.6 的 D-1）。

#### 批次 4 — SMA（`sma.gleam`）

| 现在 | 目标 |
|---|---|
| `sma_value(5 个裸数字) -> Float` | **删**；算术内联 |
| 模块只有 1 个函数、**不 import databar** ⇒ 失去归属（R50） | 模块重新**拥有那五个 SMA 字段** |

**目标形态（glib `sma` 的形状，载体换成 dict）**：

```gleam
// 收 bar + 上一根 + dict + 窗口 + 三个函数参数 → 返回写好的 bar
pub fn sma_stream(
  working_databar: DataBar,
  archived_databar: Option(DataBar),
  databar_dict: Dict(Int, DataBar),
  window: Int,
  raw_of: fn(DataBar) -> Float,
  mean_of: fn(DataBar) -> Float,
  set_mean: fn(DataBar, Float) -> DataBar,
) -> DataBar
```

**为什么是"三个函数参数"而不是"按名字 case"**：owner 2026-12-15 逐字*"参数尽量用
custom type，不要搞数字游戏"* —— `fn(DataBar) -> Float` **就是 custom type**
（函数也是类型）；而"按名字 case 出一个 field"是 R88 禁的**字段包装访问器**，
也是 owner 12-12 骂过的 `sma_of` / `set_sma_of` / `size_of` 那一层。
⇒ **glib 的三个函数参数形状正是"既不拆数字、又不做字段包装"的解。**

### 10.5 **旧测试的处置（owner 逐字："不要沿用以往的 test"）**

**实测**：现有测试里有**四处**本身就在做"数字游戏"，它们必须**删除**，不能改写：

| 测试文件 | 病 |
|---|---|
| `test/glibe/pure_functions_take_values_test.gleam` | **整个文件的前提就是"纯函数只收值"** ⇒ 它**把病当成了规格**。`sma_value_takes_only_raw_values_test` / `sigma_takes_values_not_a_dict_test` / `sma_value_numbers_are_unchanged_test` / `prepared_values_equal_dict_read_values_test` **全部删除** |
| `test/sma_stream_test.gleam` | 测的是 `sma_value` 的裸数字三分支 ⇒ **随 `sma_value` 一起删** |
| `test/leaf_test.gleam` 里 `cma_value` 相关 | 已删（batch 1） |
| `test/kdj_rsv_test.gleam` | 已删（batch 2，改为端到端走 `kdj_stream`） |

⇒ **新测试一律端到端**：只调**入口**（`kdj_stream` / `sigma_stream` / `sma_stream`），
断言**bar 上的字段**，不断言裸数字。
⇒ **样板**（batch 1/2 已建立）：`test/kdj_step_test.gleam` ——
bar 用**生产构造器** `sourcebar.to_databar` 造，字段用 record update 改，
**测试数据必须符合生产不变量**（batch 2 我漏了 archived bar 的 `kdj_h`/`kdj_l`，被自己的测试抓住）。

### 10.6 待 owner 一句话（**不自己拍**）

| # | 问题 | 我的倾向 | 依据 |
|---|---|---|---|
| **D-1** | `SigmaState` / `Band` 这两个 record 的名字 | **用 glib 的名字**（`SigmaState` / `Band`） | 它们是 **glib 的既有形状**，抄 glib 是 R42；但 owner 的 `XxxHelper` 规则是为"挂在真实 type 上的 helper"定的，而这两个是**独立值**，不是 helper ⇒ 规则可能不适用 |
| **D-2** | `sma_stream` 的三个函数参数叫什么名 | `raw_of` / `mean_of` / `set_mean`（glib 的名字） | 同上；owner 12-12 骂的是 `sma_of`/`set_sma_of`/`size_of`（**字段包装**），glib 这三个是**泛型参数**，不是包装 |
| **D-3** | `SmaSeries` 的名字（决策 E1，仍未决） | `MovingAverage` | R99/R99.1 |

### 10.7 这一轮的**执行顺序**（owner 逐字："写 issue 报告，然后制定计划，然后 GDLTDD"）

| 步 | 做什么 |
|---|---|
| **1** | **本节落纸**（就是 issue 报告）✅ |
| **2** | ROADMAP 批次表更新（3 / 4 的 RED 钉什么） |
| **3** | **批次 3 — Bollinger**：RED（端到端）→ 删旧测试 → GREEN（`SigmaState` + `Band` + 一个 `sigma_stream`） |
| **4** | **批次 4 — SMA**：RED（端到端）→ 删旧测试 → GREEN（一个 `sma_stream`，收三个函数参数） |
| **5** | 批次 5 — 命名收尾（issue §4 全仓扫） |

⇒ **每一批都先 RED；旧测试先删；形态以 glib 为准；不发明。**

### 10.8 旧测试的逐份核对（owner 逐字："不要沿用以往的 test"）—— 2026-12-24 实测

**判据**：一个测试若**断言的是裸数字**（而不是 bar 上的字段），它就在**追认数字游戏**
⇒ 它必须**删除**，不能改写。

| 测试文件 | 现状 | 判定 | 处置 |
|---|---|---|---|
| `test/glibe/pure_functions_take_values_test.gleam`（242 行） | **整个文件的前提**是 *"纯函数只收值"*（文件头第 6-9 行：*"a function in `sma` / `bollinger` / `kdj` / `leaf` takes the values it needs as ARGUMENTS"*） | ❌ **把病当成了规格** —— owner 2026-12-15 已判这个前提为"我那个错误认知" | **整个文件删除**。其中 `kdj_takes_the_previous_bar_test` / `sigma_takes_the_previous_bar_test` 的**形状**（收 `Option(DataBar)` + `Dict`）是对的 ⇒ **搬进新测试文件**再删旧的 |
| `test/sma_stream_test.gleam`（44 行） | 三个测试全部断言 `sma.sma_value(裸数字...)` | ❌ 数字游戏的同谋 | **整个文件删除**（`sma_value` 本身要删） |
| `test/bollinger_stream_test.gleam`（48 行） | 两个测试全部断言 `bollinger.sigma_add(0, 0.0, 0.0, 10.0)` 的**裸数字三元组** | ❌ 同上 | **整个文件删除**；它的**内容**（Welford 加了又减回到原点 / 与朴素均值一致）**搬进新的端到端测试** —— 通过 `sigma_stream` 断言 bar 上的 `sigma_n` / `sigma_mean` / `sigma_m2` |
| `test/glibe/bollinger_step_test.gleam` | 断言 bar 上的 `bb_m`（端到端走 `calc_bb`） | ✅ **形态正确**（端到端、断言 bar 字段） | **保留**（batch 3 后它应仍绿） |
| `test/glibe/sma_step_test.gleam` | 断言 bar 上的 `sma_tiny`（端到端走 `calc_sma_tiny`），基准是**手算期望值** 10/15/25 | ✅ **形态正确且基准独立** | **保留** |
| `test/kdj_step_test.gleam`（batch 2 新建） | 端到端走 `kdj_stream`，断言 bar 字段 | ✅ **形态正确** | **保留**（本轮样板） |
| `test/glibe/sourcebar_handover_test.gleam` | 端到端走 `sourcebar_to_databar` / `sourcebar_ingested` | ✅ | 保留 |
| `test/timeframe_steps_test.gleam` 里 `indicator_bb_m_uses_selected_sma_series_test` | 断言 bar 上的 `bb_m` | ✅ | 保留 |
| `test/glibe_test.gleam` 的 `databar_at` helper（`pure_functions_take_values_test` 的副本） | 逐字段列出 34 个字段造 bar | ⚠️ **重复**（fixture 警告过的"六处各抄一遍"） | 随那个文件一起删 |

⇒ **净效果**：删 3 个文件（`pure_functions_take_values_test.gleam` 242 行 +
`sma_stream_test.gleam` 44 行 + `bollinger_stream_test.gleam` 48 行），
**约 334 行测试被移除**，其中**没有一个断言是关于 bar 的**。
⇒ **留下的测试全部断言 bar 的字段** ⇒ **形态上不可能再回到数字游戏**。

### 10.9 端到端新测试的样板（batch 3 / 4 都照此写）

**已由 batch 2 建立**（`test/kdj_step_test.gleam`），四条纪律：

1. **只调入口**：`kdj_stream` / `sigma_stream` / `sma_stream` —— 不断言中间函数。
2. **bar 用生产构造器造**：`sourcebar.to_databar(qualified, idx)` + record update
   ⇒ **不逐字段列 34 个**（owner 2026-12-12 的重复批评）。
3. **断言 bar 的字段**，不断言裸数字。
4. **测试数据必须符合生产不变量** —— batch 2 我漏了 archived bar 的 `kdj_h` / `kdj_l`
   ⇒ 窗口极值变 0 ⇒ K 算错 ⇒ **被自己的测试抓住**（25.0 vs 23.33 那次的同类）。
   ⚠ **每个中间状态字段都要问："生产里它在这里是什么值？"**

### 10.10 批次 3 的 RED 具体钉什么（可直接执行）

**新文件**：`test/glibe/bollinger_step_test.gleam`（扩写现有的同名文件，或新建
`test/bollinger_step_test.gleam`）

| 测试 | 钉什么 | 手算期望 |
|---|---|---|
| `the_welford_state_lands_on_the_bar_test` | `sigma_n` / `sigma_mean` / `sigma_m2` 写回 bar | 加了 2.0 / 4.0 / 6.0 ⇒ n=3, mean=4.0, m2=8.0 |
| `adding_then_removing_returns_to_the_original_state_test` | Welford 可逆 | 加 10.0 再减 10.0 ⇒ n=0, m2=0.0 |
| `the_seven_lines_land_on_the_bar_test` | `bb_m` / `bb_u3` / `bb_l3` / `bb_u2` / `bb_u1` / `bb_l1` / `bb_l2` | centre=10, σ=0, width=2 ⇒ u3=10, l3=10, u2=u1=l1=l2=10 |
| `the_lower_edge_is_floored_test` | `raw_l3 ≤ 0` ⇒ `bb_m · band_floor_ratio` | centre=1.0, σ=2.0, width=1.0 ⇒ raw_l3 = −1 ⇒ l3 = 1.0 × 1e−6 |
| `the_inner_lines_blend_at_382_and_618_test` | 两条内插线 | centre=10, σ=2, width=1 ⇒ u3=12, l3=8 ⇒ u2 = .618×12+.382×10 = 11.236；l1 = .382×8+.618×10 = 9.236 |

**编译级 RED**：`sigma_stream` 的签名 = **收 bar + 上一根 + dict + 窗口 + 宽度，
返回 `DataBar`**（不是 `#(Float, #(Int,Float,Float))`）。

### 10.11 批次 4 的 RED 具体钉什么

**新文件**：`test/glibe/sma_series_test.gleam`

| 测试 | 钉什么 |
|---|---|
| `each_series_lands_on_its_own_field_test` | 五个 series 各写各的字段（`sma_tiny` / `sma_small` / …） |
| `the_window_is_the_series_window_test` | 不同 series 用不同窗口 ⇒ 值不同 |
| `the_previous_bar_is_handed_in_test` | 给/不给 `archived_databar` 结果不同 ⇒ 证明上一根被真读 |
| `the_leaving_bar_is_subtracted_test` | 满窗口时减去离场根 |

**编译级 RED**：`sma_stream` 的签名 = 收 bar + 上一根 + dict + window + **三个函数参数**，
返回 `DataBar`。

### 10.12 本轮**不做**的（留给后续，避免开新战场）

- `SmaSeries` → `MovingAverage` 改名（决策 E1，仍未决）
- `per_interval` 的 `#(SmaSeries, Int)`（#9）
- `kdj` 算法层的 4 元 tuple（#6）—— 那是**窗口极值 + idx**，
  与"把 type 拆成数字"不同类；**先不动**
- `leaf` / `branch` / `ib.sourcebar` 的 2 元 tuple（#7 #8 #10）—— 内含**完整 type**，
  不是数字游戏 ⇒ **合法**

---

## 11. owner 2026-12-25 的判词 ⇒ batch 3 的最终形状（**§10 的规格被取代**）

owner 逐字（2026-12-25，三条）：

> *"这么简单的东西为什么整出一大套狗屁不通的东西？什么鬼 write_band,
> settings_using sigma_stream 都是什么鬼东西。计算一个布林线哪有那么多复杂的玩意？
> gleam type 不过是 records， records 不整个拿来用，去拆分掉，才会导致这一堆狗屎"*

> *"databar type 就是一个 records，databar_dict 是一组 records，直接用他们去计算，
> 不要拆，看看还有没那些狗屎存在的必要？"*

> *"glib 是怎么做的？"*

### 11.1 这三条把 §10 的规格改成了什么

| §10 的规格 | §11 之后 | 为什么 |
|---|---|---|
| `sigma_stream(working, archived, dict, window_size, width)` + **G1：要不要加 `bb_m`** | **`band(working, archived, dict, settings)`** —— **不加任何裸数字参数** | G1 的答案是"**都别加**"：settings **整个**传进来，中轨与窗口就在地展开（owner 12-25 第二条："直接用他们去计算，不要拆"） |
| `SigmaState` / `Band` 两个 record | **`SigmaState` 一个**；**`Band` 没有** | `Band` 建出来就要立刻拆进 bar 的七个字段 ⇒ 那正是"拆了装"（owner 12-25 第一条） |
| 名字 `sigma_stream` | **`band`** | `sigma_stream` **撒谎**：它算的不是 σ 的流，是**布林线**（owner 点名） |
| `write_band` | **删** | 它把 bar 拆成两个数字 tuple 再装回去（owner 点名） |
| 测试里的 `settings_using` | **`fixture.indicator_numbers_with_centre(..)`** | owner 点名；且三处 11 字段副本（kdj / timeframe_steps / bollinger_step）收成**一处** |
| ISSUE §10.3 的 `Band` 字段顺序笔误 | 已改正（G3） | 顺序真相对，但 `Band` 本身没了 ⇒ 这条记录作废 |
| G4：手算基准 10/15/25 丢了 | **仍然欠着**（属 batch 4） | `test/glibe/sma_step_test.gleam` 还是空文件 |

### 11.2 **glib 是怎么做的**（owner 12-25 第三问的答复；行号可核）

glib `src/glib/bollinger.gleam`：

```
Band(bb_m, bb_u3, bb_u2, bb_u1, bb_l1, bb_l2, bb_l3, bb_sigma)   :51   ← 8 字段
SigmaState(n: Int, mean: Float, m2: Float)                     :69
fn sigma_add(s: SigmaState, x: Float) -> SigmaState           :123   ← 收 record
fn sigma_remove(s: SigmaState, x: Float) -> SigmaState        :132
pub fn sigma(working, databar_list, settings) -> #(Float, SigmaState)  :160  ← 三段之一
pub fn band(bb_m: Float, sigma: Float, width: Float) -> Band  :199   ← 三个裸 Float
pub fn set_bband(working, band, state) -> DataBar             :232
```

⇒ **glib 的布林线是三段**，而且**中间传的是 `#(Float, SigmaState)` 与三个裸 Float**
（`band(bb_m, sigma, width)`）—— **glib 自己也在"拆"**。
**但 glib 自己的 `sma`（`glib/src/glib/sma.gleam:60-67`）与 `kdj`
（`glib/src/glib/kdj.gleam:15-72`）都是"一个函数收 bar + 历史，返回写好的 bar"**
⇒ **"records 用整个"的样板在 `sma` / `kdj`，不在 `bollinger`。**

⇒ **结论（§11 的形状）**：
- **照 glib 的样板**（sma/kdj 那一支）：**一个** `band(working, archived, dict, settings) -> DataBar`；
- **照 glib 的数据形状**：`SigmaState` record（Welford 三件整体流转，`sigma_add`/`sigma_remove` 收它）；
- **不照 glib 的三段**：σ 的值在 glib 里必须外传（因为 glib 的 `DataBar` 没有 σ 字段），
  glibe 把它就地用掉算七条线 ⇒ **比 glib 少一层拆分**；
- **不照 glib 的 `sma_of` / `size_of`**（owner 12-12 骂过的烂名字）⇒ 中轨与窗口**就地展开**
  （两次按 enum 取值，与 glib 的两次取值的口径一致，但**没有翻译层、没有 tuple**）。

### 11.3 落地的形状（`src/glibe/bollinger.gleam`，commit 见 §11.5）

```gleam
pub type SigmaState { SigmaState(sigma_n: Int, sigma_mean: Float, sigma_m2: Float) }

pub fn band(
  working_databar: DataBar,
  archived_databar: Option(DataBar),
  databar_dict: Dict(Int, DataBar),
  settings: IndicatorNumbers,
) -> DataBar
```

- **两个 case 各自取一个值**（中轨、它那条线的窗口）—— **没有 `#(Float, Int)` 的无名槽位**（R103）。
- σ 的状态：`SigmaState` 整体流转（glib 形状）；bar 上的三个 σ 字段是 glib 的字段集（不动 wire format）。
- 七条线**直接写进 bar** ⇒ 没有 `Band`、没有 7 元 tuple、没有 `write_band`。
- `timeframe.calc_bb` 只剩一次调用（`bollinger.band(..)`）；中轨的 case **从 timeframe 搬进了 bollinger**
  —— 理由：**布林线的算法归布林线模块**（R80/R81），就地展开仍然就地（无跨模块翻译层），
  且 settings 整个传进来（owner 12-15："参数尽量用 custom type，不要搞数字游戏"）。

### 11.4 **全层审计**（owner 12-25："看看还有没那些狗屎存在的必要？"）

| # | 位置 | 形态 | 判定 |
|---|---|---|---|
| **1** | `src/glibe/sma.gleam:109` `sma_value(arriving, previous_mean, held, leaving, window)` | **5 个裸数字** | ❌ **还在** ⇒ **batch 4**：照 glib `sma` 的形状（一个 `sma_stream(working, archived, dict, window, raw_of, mean_of, set_mean) -> DataBar`） |
| **2** | `src/glibe/timeframe.gleam` 的五个 `calc_sma_*` | 每个把 bar **拆成 3 个数字**再传给 `sma_value` | ❌ **还在** ⇒ 与 #1 同源，**batch 4 一并**（owner 12-25 第二条的病根就在这里） |
| **3** | `src/glibe/kdj.gleam:185/240/263/281` | `#(Float, Int, Float, Int)` —— **4 元数字 tuple**（窗口极值 + 两个 idx） | ❌ **R103 禁的数字 tuple** ⇒ §10.12 曾写"先不动"，owner 12-25 问了 ⇒ **建议改成 record**（batch 5 或 batch 4 顺带） |
| **4** | `src/glibe/config.gleam:184` `per_interval(interval) -> #(SmaSeries, Int)` | 1 个 type + 1 个数字 | ⚠ **待议**（与 `SmaSeries` → `MovingAverage` 改名一起，决策 E1） |
| **5** | `src/glibe/leaf.gleam:248/300`、`branch.gleam`、`ib/sourcebar.gleam` 的 2 元 tuple | 内含**完整 type** | ✅ **合法**（不是数字游戏 ⇒ 不是"狗屎"） |
| **6** | `src/glibe/databar.gleam` 的 `sigma_n` / `sigma_mean` / `sigma_m2` 三个字段 | 分散的三格 | ⚠ **合成一个 `SigmaState` 字段会改 wire format**（codec + export）⇒ **不动**；`SigmaState` 只作算术载体 |
| **7** | `Option(DataBar)`（上一根）+ `Dict(Int, DataBar)`（历史） | 两个载体 | ✅ **不冗余**：一个携带状态、一个供算法查询（R94 §1.1 的 hand-in 是 law） |
| **8** | `band_floor_ratio` / `SigmaState` / `sigma_add` / `sigma_remove` | 四个留下来的东西 | ✅ **各有必要**：地板是 glib 的 law；`SigmaState` 是 Welford 三件的整体载体（R103）；两个算术步是 glib 的形状 |

⇒ **结论：还剩两处真狗屎 —— #1/#2（batch 4 的 SMA）与 #3（KDJ 的 4 元 tuple）。**
#4/#6/#7 是设计取舍，已记录。

### 11.5 本轮的门禁与产出

- **168 passed · 六门禁 0 · WAE 9（基线）**（batch 3 前是 166 passed）。
- 删：`test/bollinger_stream_test.gleam`（整个）· `sigma_value`（6 裸数字）· `band`（7 元 tuple）·
  `write_band` · `sigma_stream`（撒谎的名字）· 测试里的 `settings_using`（三处 11 字段副本收成一处）。
- 改：`src/glibe/bollinger.gleam`（重写）· `src/glibe/timeframe.gleam` 的 `calc_bb`（一次调用）·
  `src/glibe/databar.gleam` 的两处 WRITER 注释（`write_band` → `band`）·
  `test/fixture.gleam`（新增 `indicator_numbers_with_centre`）· `test/kdj_step_test.gleam` ·
  `test/timeframe_steps_test.gleam`（改用 fixture，数值一个没动）。


---

## 12. 全系统"拆骨"审计（owner 2026-12-25：*"整个系统里可能充满这些把亲爹拆骨这类坑爹问题"*）

### 12.1 审计怎么做的（**机械扫描，不是印象**）

`scripts/check-split-types.sh` 扫全仓 `src/`，列出两类候选：

1. **参数 ≥3 个**的函数（参数多 ⇒ 常常是把一个 record 的字段摊平了）；
2. **返回 tuple** 的函数（`#(...)` ⇒ 无名槽位）。

⇒ **37 个候选**（清单落纸在 `docs/SPLIT-TYPE-ALLOWED.txt`），逐个判定。
**这个清单就是机制**：往后任何新增的多参数 / tuple 函数都会让门禁红（R107）。

### 12.2 判定结果

**A 类 —— 确诊的"拆骨"（把 record 的字段摊平）**：

| # | 位置 | 摊平了什么 | 目标形状 |
|---|---|---|---|
| **A1** | `src/glibe/binance/history.gleam:346` `build_binance_kline(interval, open_time, open, high, low, close, volume, close_time, quote_asset_volume, number_of_trades, taker_buy_base_asset_volume, taker_buy_quote_asset_volume, ignore)` | **`BinanceKline` 的 12 个字段**（`src/glibe/binance/kline.gleam:119-133`；五个变体字段相同） | 收一个**共享字段 record**，按 interval 选变体 |
| **A2** | `src/glibe/ib/sourcebar.gleam:505` `accumulate(.., compose_ib_sourcebar: fn(Timestamp, Float, Float, Float, Float, Int, Float, Int) -> IbSourceBar, ..)` | **`IbSourceBar` 的 8 个字段**被摊平成一个**函数类型**；调用点逐字段取出、逐字段传回 | `fn(IbSourceBar) -> IbSourceBar`（用 record update 重建） |
| **A3** | 同上：九个 `five_second_to_*` | 同上（那九个就是那 8 个参数的 compose 实现） | 随 A2 一起 |
| **A4** | `src/glibe/sma.gleam:109` `sma_value(arriving, previous_mean, held, leaving, window)` | **bar 的 5 个零件** | **batch 4**：照 glib `sma` —— 一个 `sma_stream(working, archived, dict, window, raw_of, mean_of, set_mean) -> DataBar` |
| **A5** | `src/glibe/timeframe.gleam` 的五个 `calc_sma_*` → `calc_sma(timeframe, window, previous_of, write)` | 上游把 bar **拆成 3 个数字**再传给 `sma_value` | 随 A4 一起 |

**B 类 —— 数字 tuple（R103 禁）**：

| # | 位置 | 形态 | 目标形状 |
|---|---|---|---|
| **B1** | `src/glibe/kdj.gleam` 的 `rsv_extrema` / `batch_window` / `fold_window` / `fold_extrema` | `#(Float, Int, Float, Int)` = 窗口极值 + 两个 idx | 一个 `WindowExtrema` record（**名字与 D-1 同类，待 owner 一句话**） |
| **B2** | `src/glibe/config.gleam:184` `per_interval(interval) -> #(SmaSeries, Int)` | 1 个 type + 1 个数字 | 与 `SmaSeries` → `MovingAverage` 改名一起决定 |

**C 类 —— 合法（不是"拆骨"，已登记理由）**：

`desk_ingest.feed(desk, broker_id, symbol, interval, sourcebar)` ·
`broker/desk/instrument` 的 put/get · `config.at_interval/covers_all` ·
`sourcebar_export.*` · `timeframe.sourcebar_to_databar/indicator/insert_if_*` ·
`branch.next_*` · `leaf.next_*` · `leaf.leaf_cma` · `kdj.kdj_stream` ·
`bollinger.band` · `timeframe.calc_sma`
⇒ 参数是**不同的概念**，不是同一个 record 的零件 ⇒ **合法**。
（`bollinger.band` 的四个参数：bar / 上一根 / 历史 / settings —— 四样不同的东西 ✓）

### 12.3 接下来的批次

| 批 | 内容 | 依据 |
|---|---|---|
| **batch 4** | **A4 + A5**（SMA） | owner 12-15 *"参数尽量用 custom type"*；glib `sma.gleam:60-67` |
| **batch 5** | **A1 + A2 + A3**（IO 层：binance kline + IB compose） | 本节的审计；owner 说"整个系统里可能充满" |
| **batch 6** | **B1**（KDJ 的 4 元数字 tuple） | R103 |
| — | **B2** | 待 owner 一句话（与改名一起） |

### 12.4 机制

`scripts/check-split-types.sh` + `docs/SPLIT-TYPE-ALLOWED.txt`
⇒ **新的多参数 / tuple 函数 ⇒ 门禁红**，必须先登记理由（R107）。

---

## 13. batch 4（SMA）—— 抽象留着，**数字游戏**删掉

owner 逐字（2026-12-26）：

> *"那个 sma.gleam 似乎是想做一个通用的函数，从而在各场景使用：
> 1）有没有实际使用者
> 2）参数设计应该使用完整 type records，不应该拆成数字，如果为了抽象出一种方法而搞数字游戏，
> 那不如不要抽象"*

### 13.1 答复一：**有两个使用者 ⇒ 抽象保留**

| 使用者 | 在哪 | 算什么 |
|---|---|---|
| **五条 SMA series** | `timeframe.indicator` 的五个管道步 | close 的滑动均值，各写各的字段 |
| **KDJ 的 M** | `kdj.gleam`（M = K 的滑动均值，写回 `m`） | **同一个递推**，只是 raw 是 `k` 不是 `close` |

⇒ 抽象**不是为了单一使用者而设**，因此**保留**（glib 也是这么放的：
`glib/src/glib/sma.gleam:60` 的 `sma(..)` 同时被 `sma_series(..)` 与 `glib/src/glib/kdj.gleam:56` 用）。

### 13.2 答复二：**抽象的代价是"把 bar 拆成数字"⇒ 代价去掉**

旧形态：`sma_value(arriving, previous_mean, held, leaving, window)` —— **5 个裸数字**
⇒ 每个调用方都得先把 bar 拆开（`timeframe.calc_sma` 拆成 4 个零件、`kdj.gleam` 拆成 3 个）
⇒ **"为了抽象出一种方法而搞数字游戏"** —— 正是 owner 说的那种。

新形态（**全 record**，glib 的两层，载体 list→dict）：

```gleam
// src/glibe/sma.gleam
pub fn sma_series(
  working_databar: DataBar,
  archived_databar: Option(DataBar),
  databar_dict: Dict(Int, DataBar),
  settings: IndicatorNumbers,
  series: SmaSeries,
) -> DataBar

pub fn sma(
  working_databar: DataBar,
  archived_databar: Option(DataBar),
  databar_dict: Dict(Int, DataBar),
  window: Int,
  raw_of: fn(DataBar) -> Float,
  mean_of: fn(DataBar) -> Float,
  set_mean: fn(DataBar, Float) -> DataBar,
) -> DataBar
```

- **glib 的 `sma_of` / `set_sma_of` / `size_of` 不抄**（owner 2026-12-12：*"我不可能说
  sma_of, set_sma_of 这种烂名字"*）⇒ 那条线的字段与窗口**就地展开**在 `sma_series(..)` 里。
- **删**：`sma_value`（5 裸数字）· `timeframe.calc_sma`（拆 bar 的那层）·
  **五个 `calc_sma_*`**（一个 `calc_sma_series(timeframe, settings, series)` 顶掉）
  ⇒ `timeframe.indicator` 的管道照 glib `indicator.gleam:40-44` 变成五次调用。
- **KDJ 的 M** 改调 `sma.sma(..)`（glib `kdj.gleam:56` 同形）⇒ KDJ 不再自己算 M。

### 13.3 R107 检查：三个新候选已登记理由

| 候选 | 为什么合法 |
|---|---|
| `sma.gleam:sma`（7 参数） | **glib `sma.gleam:60` 的逐字形状**（bar + 历史 + 窗口 + 三个 fn 参数）；三个 fn 参数**不是数字**，是"读哪个 raw / 读哪个 carried mean / 写回哪个字段"的泛型钩子 |
| `sma.gleam:sma_series`（5 参数） | bar / 上一根 / 历史 / settings / 哪条线 —— **五样不同的东西**，不是一个 record 的零件 |
| `timeframe.gleam:calc_sma_series`（3 参数） | timeframe / settings / 哪条线 —— 三样不同的东西 |

### 13.4 G4 结清：手算基准重建

`test/glibe/sma_step_test.gleam`（被 `387ffd8` 清空的那个文件）**重建**：
window=2、closes 10 → 20 → 30 ⇒ **10 / 15 / 25**（手算：`(1·10+20)/2`、
`(2·15+30−10)/2`）⇒ 递推与"朴素算法"的双层对照回来了。

### 13.5 门禁

**165 passed · 六门禁 0 · WAE 9（基线）**（batch 4 前 168：删 7 个追认数字游戏的旧测试
+ 4 个新断言）。

### 22-15 新增登记：`src/view/chart_app.gleam:update`（2027-01-01）

`update(model: Model, event: Event) -> #(Model, command.Command(Event))` 返回 2-tuple 触发 R107 机械规则，但这是 **Plushie 0.6.0 框架自己的 MVU 回调类型契约**：`plushie/app.simple`（`plushie_gleam/src/plushie/app.gleam:98-102`）要求参数类型恰为 `fn(model, Event) -> #(model, Command(Event))`，参数改收单个 record 或返回值改 custom type 都无法传给 `app.simple`。参数 `Model` 与 `Event` 不来自同一 record（不属 R107 拆同一 type）；`#(Model, Command)` 中 `Command` 是 Plushie 运行时的副作用描述值（owner R117 语境下与 `Model` 是两个不同领域的值），非把一个业务 record 拆成无名槽位。故按机制允许清单登记理由，不为消除脚本告警篡改框架回调签名。
