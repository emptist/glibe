# glib ↔ glibe 逐项对比（2026-12-09）

> **为什么要写**：owner 2026-12-09 指示 *"你需要对比 glib，尤其是两边不一致的地方，
> 需要记录清楚，自己分析不明白的，要存放到待决定文档中，我会去看。"*
>
> **本文不是"以 glib 为目标"** —— glib 已冻结（R42 / owner 2026-12-07：*"glib确实冻结了，
> 意思是他不会有后续开发"*）。**本文的用途是：把两边不一样的地方逐条摊开，标明每一处
> 是「glibe 有意不同（有据）」还是「我分析不明白（已进待决定）」。**
>
> **对照口径**：
> - **权威序**：owner 当前陈述 > owner 逐字 > glibe 已落地且测试钉住的设计 >
>   glib 的 owner 逐字指导 > glib 代码 > 我的推断。
> - **glib 路径**：`/Users/jk/gits/hub/tools_ib/glib/src/glib/**`（只读，冻结）。
> - **glibe 路径**：`/Users/jk/gits/hub/tools_ib/glibe/src/glibe/**`。
> - 每条都带**行号**；带「逐字」的标出处。

---

## 1. 顶层形状（Desk ▸ Broker ▸ Instrument ▸ Timeframe）

| 项 | glib（冻结） | glibe（当前） | 判定 |
|---|---|---|---|
| `Desk` | `Desk(brokers: Dict(BrokerId, Broker))`（`desk.gleam:11-13`） | **同形**（`desk.gleam:58-60`） | ✅ 一致 |
| `Broker` | **通用单 type**：`Broker(instruments, accounts)`（`broker.gleam:29-34`） | **变体**：`BinanceBroker \| IBBroker`，各 provider 自己的 Account（`broker.gleam:59-68`） | ⚠️ **glibe 有意不同** —— R86 owner 逐字 *"难道你用一个抽象的Broker去做交易？"*；R85 各 provider 的 Account 不可互换 |
| `Instrument` | `Instrument(timeframes: Dict(Interval, Timeframe))` | **同形**（`instrument.gleam:82`） | ✅ 一致 |
| `Timeframe` | `Timeframe(settings, working_databar, databar_list, growing×2, signif×2, growing branch×2, branch×2, sourcebar_buffer)` | `Timeframe(growing_target_sourcebar, sourcebar_list, next_idx, working_databar, databar_dict, …)`（18 字段） | ⚠️ **字段集差异大**，见 §2 |
| `Desk` 的 `new()` | `pub fn new() -> Desk`（`desk.gleam:15-16`） | **没有**（R49：`new/create/make` = bug；构造器本身就是出生） | ⚠️ **glibe 有意不同** —— R49 |
| 空层出生点 | 无（glib 未解决 R65 §3） | `desk.broker_at` / `broker.instrument_at` / `instrument.timeframe_at`（R64/R65 §3） | ✅ glibe 更前 |

## 2. Timeframe 字段逐字段对比

| 概念 | glib | glibe | 判定 |
|---|---|---|---|
| 历史载体 | `databar_list: List(DataBar)`（`timeframe.gleam` 类型体） | `databar_dict: Dict(Int, DataBar)`，key = `DataBar.idx` | ⚠️ **glibe 有意不同** —— owner 2026-11-28 逐字（*"databar_dict 用 idx 做 key"*）；R93 §1 |
| 下一根编号 | **无字段**：`bars_listed(databar_list)` = `list.first(databar_list).idx + 1`（`timeframe.gleam:827`） | `next_idx: Int`（由 `working_databar_archived` 写） | ⚠️ **glibe 有意不同** —— owner 2026-12-05 逐字 *"idx 在 sourcebar 转化为 databar 前完成"*；glib 的 list 载体没有这个需求 |
| settings | `settings: IntervalSettings` **是字段** | **无 settings 字段**（R46：*"TimeframeSettings 是AI搞出来的东西"*）；数值在管道里由调用方传 | ⚠️ **glibe 有意不同** —— R46 |
| 原始 sourcebar 记录 | `sourcebar_buffer`（`timeframe.gleam` 类型体） | `sourcebar_list`（R45/R83：`buffer` 是被禁的误名） | ⚠️ **glibe 有意不同** —— owner 2026-12-07 逐字：改名是"偿还历史欠账"，"AI过去违背设计要求擅自改名为buffer" |
| 合成中间态 | **无此字段** | `growing_target_sourcebar: Option(SourceBar)` | ⚠️ **glibe 独有** —— owner 2026-11-13 定；用途见 §6 |
| 上一根已归档 bar | **无此字段** | `archived_databar: Option(DataBar)` | ⚠️ **glibe 独有** —— owner 2026-12-09 逐字（R93 §3） |

## 3. 数据入口三函数的形状（**最重要的一处**）

| 函数 | glib | glibe（当前） | 判定 |
|---|---|---|---|
| `sourcebar_gate` | `fn(Timeframe, SourceBar) -> #(Option(DataBar), Timeframe)` —— **转换在 gate 内做**，返回 DataBar（`timeframe.gleam:192-196`） | `fn(Timeframe, SourceBar) -> Result(Timeframe, SourceBarRejection)` —— gate 只 validate + 记录，转换在别处 | ⚠️ **glibe 有意不同** —— owner 2026-12-06 逐字 *"sourcebar_gate() as its name only return sourcebar"*；R93 §2 |
| 转换函数 | `sourcebar.to_databar(bar, idx)`（`sourcebar.gleam:428`）—— **住在 api 层** | 同名同位（`api/sourcebar.gleam:304`）—— **但 R71 要求住在 `timeframe`** | ❌ **glibe 未落实 R71** —— R93 §2.2 已登记；owner 2026-11-24 逐字 *"转换函数放在 timeframe定义呀"* |
| `databar_processing` | `fn(Timeframe, DataBar, fn(Timeframe) -> Nil) -> Timeframe` —— **接 bar 作参数**，owner 逐字背书：*"the super function must have at least one argument: `databar: DataBar`, which is to be worked on"* [user 2026-09-22] | `fn(Timeframe) -> Timeframe` —— **管道内转换**，每步只吃 Timeframe（R40/R41） | ⚠️ **两边形状不同，且都有 owner 依据** —— 见 §7 待决定 B |
| 管道形状 | **单函数体顺序调用**（`indicator.compute_bar` → leaves → branches → strategy → archive），**不是 `\|>` 管道** | **真管道**：`timeframe \|> indicator \|> bar_admitted \|> leaves \|> branches \|> strategy \|> working_databar_archived` | ⚠️ **glibe 有意不同** —— owner 2026-12-07/08 定 R40/R41；owner 2026-12-08 逐字 *"管道中套管道"*；且 `compute_bar` 黑箱已被 owner 判死并删除（`3f6db81`） |
| closed 判定 | **用时钟**：`timestamp.compare(clock.now(), sourcebar.period_end(sourcebar))`（`timeframe.gleam:260-261`）；有独立 `glib/clock.gleam` | **无 clock 模块**；靠 provider 交付的 `closed: Option(Bool)`（Binance 全 `Some(True)`，IB 全 `None`） | ⚠️ **两边机制不同** —— 见 §7 待决定 C |

## 4. 指标层

| 项 | glib | glibe | 判定 |
|---|---|---|---|
| KDJ 窗口极值 | `list.take(databar_list, w-1) \|> list.fold(...)`（`kdj.gleam:119-139`） | **递归 + dict 逐根取比较**：`batch_window` → `fold_window(databar_dict, idx, end_idx, extrema)`（`kdj.gleam:140-178`） | ✅ **glibe 更优**（R93 §6.0） |
| SMA / σ / leaf CMA | 递推同形，载体是 list | 递推同形，载体是 dict | ✅ **glibe 更优** |
| 指标黑箱 | `indicator.compute_bar`（一个函数算全部，8 次 record update） | **已删**；`indicator` 是内层管道，每步一个指标 | ✅ **glibe 有意不同** —— owner 2026-12-08 逐字 *"管道中套管道"* |
| 纯函数边界 | 指标函数直接接 `databar_list` | 纯函数只收裸值（`sma.sma_value` / `leaf.cma_value` / `bollinger.sigma_value` / `kdj.kdj_value`），历史由 `timeframe` 侧准备 | ✅ **glibe 有意不同** —— owner 2026-12-09 逐字 *"模块之外也不应该需要dict.size之类的东西"* |
| KDJ 摊销 | UC-64：离场 bar 命中极值才重扫一次 | **同**（`kdj.rsv_extrema`） | ✅ 一致 |

## 5. 类型层

| 项 | glib | glibe | 判定 |
|---|---|---|---|
| `Signal` | **六态**：`SignalBuy/Sell/Hold/Call/Put/Watch`（`signal.gleam:29-36`） | **三态**：`SignalBuy/Sell/NoSignal`（`trading/signal.gleam:24-31`） | ⚠️ **两边不一致**：owner 逐字（长对话 L5579）是 **四态** `Action { Buy Hold Sell Watch }` —— **glib 多出的 Call/Put 在 owner 的逐字里没有**；glibe 现三态是旧的转录（`RULINGS.md:2194` 已记为错）。**目标态 = 四态**，Phase 18-01。**owner 2026-12-09 追加了原因**：*"glib六态源自ibOptions目前不再需要那样划分策略信号了"* —— 六态是 **ibOptions 时代的历史包袱**，Call/Put **不恢复、不移植**（R94 §3） |
| `Action` | 不存在（用 `SignalType`） | 不存在（**故意不建**） | ✅ **glibe 有意不同** —— owner 逐字 L6375 *"Action itself is the same as Signal, but a different name"* ⇒ 不另建同义 type |
| `SourceBar` | `sourcebar.gleam` 单模块，变体含 `closed` | `api/sourcebar.gleam`，**九变体**，每个含 `closed: Option(Bool)` | ✅ **glibe 有意不同** —— owner 2026-11-19 逐字 *"定义变体才是对的，glib 是错误的，后面进行不下去"* |
| provider 转换 | `sourcebar.to_databar` 在 api 层；**无 `to_sourcebar`**（provider 直接给标准 bar） | `to_sourcebar` 在**每个 provider 自己模块**（`binance/kline.gleam` / `ib/sourcebar.gleam`） | ✅ **glibe 有意不同** —— owner 2026-11-30 逐字（"只有标准SourceBar的变体可以进入instrument和timeframe等内部部门"） |
| provider 小周期合成 | glib **没有**（IB 只 parse/时区） | `ib/sourcebar.gleam` 的 `five_second_to_*` 九臂 | ⚠️ **glibe 多出来的能力** —— 见 §7 待决定 D |

## 6. `growing_target_sourcebar`（glib 没有、glibe 有）

- **glib**：无此字段（实测 0 处命中）。glib 的 `sourcebar_gate` 用**时钟 + bar 自带的
  `period_end`** 判 closed，**不靠合成状态**。
- **glibe**：字段在 `Timeframe` 上（owner 2026-11-13 定）；用途由 owner 2026-12-09 逐字
  说清：*"有些数据源…以1hour data为例，他会每隔几秒钟给你一个1hour bar，他每次给你的
  都不同，为什么，因为没结束，这时候，不是小周期合成大周期问题，他已经是1hour bar，
  可是没有完成"*。
- **⇒ 与 provider 侧的小周期合成（`ib/sourcebar.five_second_to_*`）是两件事**，
  我此前混为一谈（已在 R93 §2.3.1 记录并撤销了据此登记的待决项）。

## 7. 需要 owner 决定的三处（**我分析不明白，已进 `docs/PENDING_DECISIONS.md`**）

| 编号 | 问题 | 为什么我分析不明白 |
|---|---|---|
| **A** | `databar_processing` 的形状：接 `databar` 参数（glib + owner 2026-09-22 逐字）还是管道内转换（glibe + R40/R41） | **两边都有 owner 依据**。glib 的逐字是 2026-09-22（早），R40/R41 是 2026-12-07/08（晚，按权威序新话覆盖旧话）；但 owner 2026-12-08 逐字 *"管道中套管道"* 讲的是**管道形状**，未直接裁决"转换这一步是否也算管道的一步"。**我不能自己拍** —— 两种都能实现 owner 的每一条逐字 |
| **B** | closed 判定：glib 用**时钟**（`clock.now()` vs `period_end`），glibe 用 **provider 交付的 `closed`** | owner 2026-11-30 逐字定的是 `closed: option(Boolean)` 字段（**glibe 的做法**）；但 glib 用时钟也是 owner 逐字认可的（glib `timeframe.gleam:260`）。**且 R33 禁止 actor/clock/poll**（"LIVE pure Desk→Desk, no actor/clock/poll"）—— 时钟与"无 clock"两条 owner 裁决在此有张力 |
| **C** | provider 侧的小周期合成（`ib/sourcebar.five_second_to_*`）是否该移回 `instrument` 层 | owner 2026-11-30 逐字 *"看你 instrument 如何组织安排工作，去把标准的小sourcebar合成标准的大sourcebar了"* 指向 instrument；但 R50/R80（一条归属关系一个文件）指向 provider 侧，且实测现状（合成在 provider）已被 owner 认可地跑着。**且它与 `growing_target_sourcebar` 是两回事**（§6） |

## 8. 一句话结论

- **结构层（Desk▸Broker▸Instrument▸Timeframe）：两边同形**，差异只在
  `Broker`（glibe 变体，有据）、`Account`（glibe 按 provider 分，有据）。
- **数据入口层：两边形状不同**，glibe 拆得更细（gate 只管门、转换独立），方向由
  owner 2026-12-06/07/08 的逐字定，但**"转换这一步算不算管道的一步"owner 没直接说**
  （待决定 A）。
- **指标层：glibe 全面优于 glib**（dict 取代 list、纯函数取代黑箱、摊销保留），
  **且不得因"像 glib"而回退**。
- **类型层：glibe 领先**（九变体、provider 各自转换、四态 Signal 目标），但
  **Signal 的目标态与 glib 的六态差 Call/Put 两个** —— owner 逐字只给了四态，
  **且 2026-12-09 说明了原因：glib 的六态源自 ibOptions，那个划分策略信号的方式
  现在不需要了**（R94 §3）⇒ 按 owner 的四态走，**不移植 Call/Put**。
- **三个真正需要 owner 开口的点**：§7 的 A / B / C。
