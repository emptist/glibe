# ISSUE — 2026-11-30 — IB 自定义 sourcebar 类型定义不完整 / 转化函数缺失 / 合成硬编码

> **性质**：执行 owner 2026-11-30 逐字指令的第 1 步（补缺查错）。**只报告事实 + 出处，不改实现、不裁决设计**。
> owner 原文见 `docs/PENDING_DECISIONS.md` 撤销记录块（原文不动）。
> 全部事实标 `file:line` 或官方 URL；未查到的如实写"未查到"，不推断。

---

## 1. 官文调研结果（本轮新做，未跳过）

按 owner 指令"要看 ib 文档来补齐"，本轮读 Interactive Brokers 官方文档原文：

| 出处（官方 URL） | 取到的原文要点 |
|---|---|
| `https://www.interactivebrokers.com/docs/tws-api/doc/md/historical-bars` | **Valid Bar Sizes 全集** + **每个周期的最大下载时长表**（原表逐行见 §2） |
| `https://interactivebrokers.github.io/tws-api/historical_bars.html`（TWS API v9.72+） | 21 个 barSize 名称逐一列出，与上一行一致 |
| `https://www.interactivebrokers.com/docs/tws-api/doc/md/market-data-limitations` | 30 秒及以下的 barSize 数据超过六个月不可用；pacing 限制（15 秒 / 2 秒 / 10 分钟） |
| `https://www.interactivebrokers.com/docs/tws-api/doc/md/streaming-data` | 实时数据更新频率（美股 250ms 等），说明实时 ≠ 历史两条路径 |
| `https://interactivebrokers.com/docs/tws-api/protobuf/historical-data-bar` | 历史数据条的字段：`date / open / high / low / close / volume / WAP / barCount` |
| `https://www.interactivebrokers.com/docs/web-api/v1/endpoints/market-data/hmds-period-bar-size` | Web API 侧 period × barSize 约束（区别于 TWS API，本系统用 TWS API） |

**实时 5 秒的官文依据**（`md/historical-bars` 同一体系，`reqRealTimeBars` 文档）：
*"reqRealTimeBars will create an active subscription that will return a single bar in real time every five seconds … can only be used with a bar size of 5 seconds"*；
EClientSocket 参考：*"Currently, only 5 seconds bars are provided"*。
⇒ **实时流只有 5 秒**这一条**，与历史数据有 21 个 barSize 是两件独立的事**——我此前的实现把两者混为一谈。

---

## 2. 官文事实：21 个 barSize 全集 + 每个周期下载上限

### 2.1 Valid Bar Sizes（官文原表，21 个）

```
1 secs, 5 secs, 10 secs, 15 secs, 30 secs,
1 min, 2 mins, 3 mins, 5 mins, 10 mins, 15 mins, 20 mins, 30 mins,
1 hour, 2 hours, 3 hours, 4 hours, 8 hours,
1 day, 1 week, 1 month
```

> 修正：我上一轮口头说"22 个"是错的；官文逐项为 **21 个**。
> `md/historical-bars` 表格末两行写作 `1M` / `1W`，v9.72 页写作 `1 month` / `1 week`，同一 barSize。

### 2.2 每周期最大下载时长（官文原表，逐行照抄）

| Bar Size | Max Second Duration | Max Day Duration | Max Week Duration | Max Month Duration | Max Year Duration |
|---|---|---|---|---|---|
| 1 secs | 2000 S | {Not Supported} | {Not Supported} | {Not Supported} | {Not Supported} |
| 5 secs | 86400 S | 365 D | 52 W | 12 M | 68 Y |
| 10 secs | 86400 S | 365 D | 52 W | 12 M | 68 Y |
| 15 secs | 86400 S | 365 D | 52 W | 12 M | 68 Y |
| 30 secs | 86400 S | 365 D | 52 W | 12 M | 68 Y |
| 1 min | 86400 S | 365 D | 52 W | 12 M | 68 Y |
| 2 mins | 86400 S | 365 D | 52 W | 12 M | 68 Y |
| 3 mins | 86400 S | 365 D | 52 W | 12 M | 68 Y |
| 5 mins | 86400 S | 365 D | 52 W | 12 M | 68 Y |
| 10 mins | 86400 S | 365 D | 52 W | 12 M | 68 Y |
| 15 mins | 86400 S | 365 D | 52 W | 12 M | 68 Y |
| 20 mins | 86400 S | 365 D | 52 W | 12 M | 68 Y |
| 30 mins | 86400 S | 365 D | 52 W | 12 M | 68 Y |
| 1 hour | 86400 S | 365 D | 52 W | 12 M | 68 Y |
| 2 hours | 86400 S | 365 D | 52 W | 12 M | 68 Y |
| 3 hours | 86400 S | 365 D | 52 W | 12 M | 68 Y |
| 4 hours | 86400 S | 365 D | 52 W | 12 M | 68 Y |
| 8 hours | 86400 S | 365 D | 52 W | 12 M | 68 Y |
| 1 day | 86400 S | 365 D | 52 W | 12 M | 68 Y |
| 1M | 86400 S | 365 D | 52 W | 12 M | 68 Y |
| 1W | 86400 S | 365 D | 52 W | 12 M | 68 Y |

官文例句（逐字）：*"As an example, the maximum allowed duration in Seconds for 5 second bars is 86400 S. This means that if I want to retrieve more than 1 day's worth of 5 second bars, I will then need to request data in increments of D (days)."*

### 2.3 官文的额外限定（`md/market-data-limitations`）

逐字要点：
- *"Bars whose size is 30 seconds or less older than six months"* —— 不可用。
- *"Making identical historical data requests within 15 seconds"* —— pacing 违规。
- *"Making six or more historical data requests for the same Contract, Exchange and Tick Type within two seconds"* —— 违规。
- *"Making more than 60 requests within any ten minute period. BID_ASK historical data is counted twice."* —— 违规。

⇒ 这些限定属于**数据源对接层的请求编排**，不是 `SourceBar` 类型本身；但 owner 要求"每一个时间周期下载的最大量都有定限、要注明"，故 §2.2 表原样进代码文档。

### 2.4 字段要素（官文 `historical-data-bar`）

`date / open / high / low / close / volume / WAP / barCount` —— 8 个字段。
当前 `IbSourceBarFiveSecond` 的字段是 `time / open / high / low / close / volume / wap / count`（`src/glibe/ib/sourcebar.gleam:196-205`），与官文一一对应，只是命名不同（`time`↔`date`、`count`↔`barCount`）。**字段集本身是完整的**，缺的是变体，不是字段。

---

## 3. 补缺查错：代码现状 vs 官文事实

### 3.1 IB 自定义类型变体数 —— 严重缺失

- 代码：`src/glibe/ib/sourcebar.gleam:195-206`，`pub type IbSourceBar` **只有 1 个变体** `IbSourceBarFiveSecond`。
- 官文：21 个 barSize（§2.1）。
- 缺口：**20 个变体未定义**。owner 逐字点名的 `IbSourceBarFiveSecond` 只是 21 个中的一个；我把"实时只有 5 秒"错误泛化成"IB 只有 5 秒"，与 owner 指令"ib历史数据有没有分钟，小时，日等interval呢，有"直接冲突。

### 3.2 「数据源自定义类型 → 标准类型」转化函数 —— 完全没有

- 代码：`src/glibe/ib/sourcebar.gleam` **零个 `to_sourcebar`**（grep 全文件无命中）。
- 对照：`src/glibe/binance/kline.gleam:250` 有 `to_sourcebar`，是官文形状 → 标准 `SourceBar` 的唯一出口。
- 缺口：21 个 IB 变体**每个都缺** `to_sourcebar` 转化函数。owner 逐字："每一个数据源模块有没有定义完整的从数据源自定义到标准类型的**转化函数**？"

### 3.3 合成（compose）产出的是标准类型，不是 IB 自定义类型 —— 位置错

- 代码：`src/glibe/ib/sourcebar.gleam:153-189` 私有 `accumulate`：
  `growing_target_sourcebar: Option(SourceBar)` + `arriving_ib_sourcebar: IbSourceBar` → `#(Option(SourceBar), Option(SourceBar))`。
- 九个 `five_second_to_*`（`:215-337`）读 `IbSourceBarFiveSecond`、写 `SourceBarOneMinute` 等**标准**变体。
- 后果：
  1. IB 自己的类型合成不出 IB 自己的大周期变体（缺 `IbSourceBarOneMinute` 等）；
  2. 每条合成路径都 hardcoded 一个目标标准变体（`:222-223` 等），新增 barSize 要改九处 + instrument 九处分派；
  3. owner 逐字："你的处理代码属于hardcoded 不易扩展和维护"——指此。

### 3.4 原生类型进入 instrument / timeframe —— 边界破坏

- `src/glibe/instrument.gleam:95` import `glibe/ib/sourcebar as ib_sourcebar`；`:117-118`、`:214` 函数签名直接出现 `ib_sourcebar.IbSourceBar`；9 个调用臂（`:222-286`）。
- `test/glibe_test.gleam:708-745、793、833、877、926` 直接构造 `IbSourceBarFiveSecond` 并传给 instrument。
- owner 逐字："只有标准SourceBar的变体可以进入instrument和timeframe等内部部门"。

### 3.5 标准 SourceBar 变体现状 —— 9 个

`src/glibe/api/sourcebar.gleam:110-174`：`SourceBarOneMinute / ThreeMinute / FifteenMinute / ThirtyMinute / OneHour / FourHour / OneDay / OneWeek / OneMonth`。
与官文 21 个 barSize 的对应关系（本轮查错的中间产物，**不是设计结论**）：

| 官文 barSize（21） | 现有标准变体（9） |
|---|---|
| 1 secs / 5 secs / 10 secs / 15 secs / 30 secs | 无 |
| 1 min | `SourceBarOneMinute` |
| 2 mins | 无 |
| 3 mins | `SourceBarThreeMinute` |
| 5 mins / 10 mins | 无 |
| 15 mins | `SourceBarFifteenMinute` |
| 20 mins | 无 |
| 30 mins | `SourceBarThirtyMinute` |
| 1 hour | `SourceBarOneHour` |
| 2 hours / 3 hours | 无 |
| 4 hours | `SourceBarFourHour` |
| 8 hours | 无 |
| 1 day / 1 week / 1 month | `SourceBarOneDay / OneWeek / OneMonth` |

⇒ 12 个官文 barSize 在标准层无对应变体。**标准层该怎么补，属设计思路，见 `docs/DESIGN-2026-11-30-ib-sourcebar.md`，本文件不下结论。**

---

## 4. 四类缺口汇总

| 编号 | 缺口 | 事实位置 | owner 逐字依据 |
|---|---|---|---|
| A | `IbSourceBar` 只有 1 个变体，官文 21 个 | `ib/sourcebar.gleam:195-206` | "ib自定义类型，你没有定义完整，要看ib文档来补齐" |
| B | 零个 `IbSourceBar → 标准 SourceBar` 转化函数 | `ib/sourcebar.gleam` 全文 | "每一个数据源模块有没有定义完整的…**转化函数**？" |
| C | 合成产出标准类型而非 IB 自定义类型，9 条 hardcoded 路径 | `ib/sourcebar.gleam:153-189, 215-337` | "ib自己的数据类型合成自己的数据类型" |
| D | 原生 `IbSourceBar` 进入 `instrument.gleam` 与测试 | `instrument.gleam:95,117-118,214`；`test/glibe_test.gleam` | "只有标准SourceBar的变体可以进入instrument…内部部门" |

---

## 5. 下一步（本轮不做）

按 owner 指令："设计思路出来后，计划和代码中的文档写好之后，停止，让我看。"
⇒ 设计思路见 `docs/DESIGN-2026-11-30-ib-sourcebar.md`；计划见 `.planning/phases/11-ib-sourcebar/11-00-PLAN.md`；
代码中的 Gleam documentation 已写入 `src/glibe/ib/sourcebar.gleam`（仅文档，未改实现）。
**停在 owner 看过之前：不改实现 body、不提交。**
