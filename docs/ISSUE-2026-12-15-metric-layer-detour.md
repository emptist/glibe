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
| **2** | **KDJ**：删 `kdj_value`（6 个裸数字）→ `kdj_stream` 内部直接算；删 `kdj_stream_with` 这层转发 | `kdj_stream` 的签名不再有"上一根的 K/D 数值"；数值不变（现有 KDJ 测试全部继续绿） | 待做 |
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
