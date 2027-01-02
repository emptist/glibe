# 欠账登记（DEBT-REGISTER）—— "没人用"但**不是垃圾**的那些

> owner 逐字（2026-12-16，R105 判据②）：*"暂时无应用，说明本来有，但是后来重写遗漏了应用"*
> ⇒ **"没人用" ≠ "垃圾"**。本文件登记每一个"生产无读者"的函数**为什么留着**。
>
> **机器读的那份**：`docs/DEAD-CODE-ALLOWED.txt`（机制 `scripts/check-dead-code.sh`：
> 新增候选 ⇒ 退出码 1 ⇒ 必须来这里登记理由）。
> **人读的那份**（本文件）：三类理由。
>
> **处置原则更新（owner R116.3，2027-01-01 第 3 条 law）**：top-down 整理中发现未用到的函数、类型等**一律暂不删除**；跨函数、类型、模块三个维度的可读总索引见 **`docs/UNUSED-SYMBOLS.md`**（35 个无 `src/` 读者的 `pub fn` + 5 个已接回读者备查 `pub fn` + 24 个跨模块无类型名引用的 `pub type` + 7 个待外部接线的边界/入口模块），供以后裁定保留或清理。

---

## 1. 入口（5 个）—— 它们**就是**读者或外部驱动的调用入口

| 函数 | 位置 | 为什么留着 |
|---|---|---|
| `main` | `src/glibe.gleam:83` | 程序的入口（根 `Desk` 在本函数内作局部循环状态持有，R120.1） |
| `read` | `sourcebar_export.gleam:128` | 导出文件的读入口 |
| `export` | `sourcebar_export.gleam:97` | 导出文件的写入口 |
| `branch_summary` | `src/view/branch_projection.gleam:38` | 22-15 新增 UI-B 分支只读投影入口：把 4 个 `branch` 度量投影成 `BranchSummary`；供未来 UI 详情面板/汇总层调用（按入口类登记 allowlist） |
| `databar_feed_event` | `src/view/chart_app.gleam:265` | 22-16 新增 UI-C 实时喂入事件入口：外部数据泵调 `plushie.dispatch_event(instance, databar_feed_event(bar))` 把新归档 `DataBar` 送进指定窗口实例；按入口类登记 allowlist（`src/` 内不伪造自调） |

## 2. 骨架 —— **owner 的待办**（IB / provider 未接线，不是垃圾）

| 函数 | 位置 | 状态 |
|---|---|---|
| `fetch_historical_bars` | `ib/sourcebar.gleam:803` | `todo`（owner 2026-11-30 批注） |
| `subscribe_realtime_bars` | `ib/sourcebar.gleam` | `todo` |
| `request_bar_size_wire` | `ib/sourcebar.gleam:813` | IB 的线格式编码，随 IB 一起 |
| `get_ib_account` · `put_ib_account` | `broker.gleam:131/142` | IB 账户，随 IB 一起 |
| `ib_download_limits` | `ib/sourcebar.gleam` | IB 下载限额，随 IB 一起 |
| `ib_realtime_what_to_show_wire` | `ib/sourcebar.gleam` | IB 线格式编码 |
| `fetch_klines` | `binance/history.gleam` | provider 未接线 |
| `realtime_kline_to_sourcebar` | `binance` | provider 未接线 |
| `binance_stream_update_interval_ms` | `binance` | provider 未接线 |
| `kline_limit` | `binance/history.gleam:152` | 窗口上限，随 kline 一起 |
| `bar_error_text` | `indicator.gleam:79` | 运行时测试的错误文案 |
| `describe_error` | `binance/history.gleam:588` | 错误文案 |

## 3. 应用层欠账 —— **重写遗漏了应用**（owner 12-16；issue §8.7 的同一批）

| 函数 | 位置 | 欠的是什么 |
|---|---|---|
| `get_instrument` | `instrument.gleam` | 视图层读 Instrument（`get_broker` 自 22-18 起在 `merge_timeframe`（22-20 起位于同模块 `src/glibe/desk.gleam`）中有真实 `src/` 调用；本行 `get_instrument` 仍待外部视图调用方） |
| `get_binance_account` · `put_binance_account` | `broker.gleam:106/118` | 账户的读写（应用层） |
| `string_to_symbol` · `string_to_broker_id` · `string_to_account_id` · `from_string` | `api/symbol.gleam` 等 | 外部字符串进模型的入口 |
| `account_id_to_string` · `broker_id_to_string` | 同上 | 反向 |
| `leaf_depth` | `leaf.gleam` | owner 2026-12-16 §8.8 准许保留为 function（*"how 'deep' they are? (corner to top)"*）；**22-09 实测 frozen glib `src/` 亦无生产调用方**（`census.gleam:15` 仅为残留注释），不伪造调用；数值形态待裁决（R113 登记在专属文档） |
| `recognised_start_idx` | `branch.gleam` | 识别起点 |

- **已结清移出欠账（22-15 GREEN `bddcf63`）**：`lower_case_type_name`、`branch_size`、`start_end_move`、`enter_exit_move` 四个函数已由 `src/view/branch_projection.gleam:40-43` 的 `branch_summary` body 真实调用（获得了 22-09 时还未建的真实 UI-B 投影读者），已从 `docs/DEAD-CODE-ALLOWED.txt` 移除；索引备查见 `docs/UNUSED-SYMBOLS.md` §1.1。`leaf_depth` 仍保留欠账（原因见上表）。
- **已结清移出欠账（22-16 GREEN `ee06de4`）**：`databar_pushed` 已由 `src/view/chart_app.gleam:216` 的 `update` `Stream` 分支真实调用，退出 G2 并从 `docs/DEAD-CODE-ALLOWED.txt` 移除（备查同上 §1.1）；§1 入口位由外部数据泵直接调用的 `databar_feed_event` 接替，故入口总数仍为 5。
| `accumulate` | `ib/sourcebar.gleam:515` | IB 五秒 bar ⇒ 目标周期的合成；**IB provider 未接线 ⇒ 还没有调用者**（owner 12-16：本来有，后来重写遗漏了应用）⇒ **欠账，登记不删** |

## 4. 孤儿包装 —— **batch 21-08-2 已删**（2026-12-27）

`ib/sourcebar.gleam` 的九个 `five_second_to_*`（`one_minute` · `three_minute` ·
`fifteen_minute` · `thirty_minute` · `one_hour` · `four_hour` · `one_day` ·
`one_week` · `one_month`）—— **已删**。

⚠ **更正（2026-12-27）**：本文件初版写它们是"**真死**（A2 拆骨的化石）"——
**错了**：它们**调用** `accumulate(.., interval.IntervalXxx, IbSourceBarXxx)`，
是**活的**（`IbSourceBarXxx` 是**构造子**，而 Gleam 里构造子就是函数值 ⇒ 它们出现在
调用点上）。**准确判定：孤儿包装** —— 生产没有任何代码调用它们。

**为什么删**（与"欠账"不同）：
- 它们是**同一份 `accumulate` 的九份复制**（每份只换一个 interval 与一个变体）⇒
  **G5 复制残渣**（R107 附则：同一段逻辑抄多处，改一处就漏一处）；
- 变体选择收进 `accumulate` 之后，它们**完全冗余** ⇒ 生产读者本来就该是 `accumulate`。
  ⇒ 九个名字 = `Interval` 的九个变体**手工抄成的九个函数名** ⇒ 同一套事实三份名字
  ⇒ **R102「一个概念一个名字」** ⇒ 删，一个 `accumulate(..)` 顶掉。

**结果**：`accumulate(growing_ib_sourcebar, arriving_ib_sourcebar, target_interval)`
—— 一个入口、**无裸数字参数**、**没有那个八参数函数类型**（R107 拆骨已治）。
逐周期的聚合结果由 `test/glibe/ib_synthesis_test.gleam` 的 RED 钉住。

## 5. Phase 22 骨架期新增无生产读者登记（2026-12-30，22-04）

| 函数名 | 模块 | 类别与理由 | 计划接通的批次 |
|---|---|---|---|
| `check` | `src/glibe/trading/price_filter.gleam` | **纯函数已填体（22-10 GREEN `0e936d5`）**：手动价格把关返回两态结果；暂留 G2 允许清单因为尚无 `src/` 非测试调用方，接入点随 22-13 交易研究结果与手动入口接线再定 | 22-13 后接线 |
| `account_entry_applied` | `src/glibe/trading/trading_management.gleam` | **骨架暂停（R115.1）**：`AccountEntry` 属预先抽象的通用交易入口，owner R115.1 禁非 OOP 式预抽象 ⇒ **暂停填 body**，去留（替换/移 `deprecated/`）由 Binance API 研究裁定 | 22-13 裁定后 |
| `sourcebar_gate` | `src/glibe/timeframe.gleam:282` | **入口（SourceBar 门）**：R95/R115.2 无状态门；22-18 退役 `desk_ingest` 后其唯一 `src/` 调用方随之消失，留待 L6 Timeframe worker 泵先过门再调 `sourcebar_ingested`（按 R116.3 登记，不伪造自调） | L6 worker 泵接线时 |
| `sourcebar_ingested` | `src/glibe/timeframe.gleam:391` | **入口（Timeframe 层单根外管）**：R119/R120 的单根 SourceBar `Timeframe` 层入口（透传 `emit` 进归档步）；22-18 退役 `desk_ingest` 后待 L6 worker 调用 | L6 worker 泵接线时 |
| `timeframe_at` | `src/glibe/instrument.gleam:94` | **Holder R64 槽位出生读 helper**：`Instrument.timeframes` 读时补空槽；22-18 前唯一 `src/` 调用方为 `desk_ingest`，退役后按 R116.3 保留至 worker 槽位初始化接线 | L6 worker 泵接线时 |

- **已结清**：`action.gleam` 的 `to_string`（22-06 已填体，`cd1e52e`，`191 passed`；旧 `trading/signal.gleam` 已在 22-06 删除）。
