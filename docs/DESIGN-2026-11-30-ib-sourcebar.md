# 设计思路 — 2026-11-30 — IB 自定义 sourcebar 补全 + 转化 + 合成链

> **性质**：执行 owner 2026-11-30 逐字指令"设计思路出来后…停止，让我看"的**设计思路**。
> 事实依据见 `docs/ISSUE-2026-11-30-ib-sourcebar-incomplete.md`（官文 URL + `file:line`）。
> **本文件只写设计判断，不改实现 body、不提交。等 owner 看过再动。**
> 命名全部用完整名词；"转化"与"合成"严格分开，不混用。

---

## 1. 三层分工（owner 逐字定的边界）

| 层 | 归属模块 | 只做什么 | 不做什么 |
|---|---|---|---|
| **IB 原生层** | `ib/sourcebar.gleam` | 定义 IB 官文全部 21 个 barSize 对应的 `IbSourceBar` 变体；保存官文字段（含 `WAP` / `barCount`）；**IB 自己的类型合成 IB 自己的类型** | 不产出标准 `SourceBar` 变体；不引用 `instrument` / `timeframe` |
| **转化层** | `ib/sourcebar.gleam`（每个变体一个 `to_sourcebar`） | 把**当前这一刻**收到的 IB 自定义变体即时转成标准 `SourceBar` 变体（一对一，"甘草药材→标准饮片"） | 不做周期变化；不累计；不等 `sourcebar_gate` |
| **标准层** | `api/sourcebar.gleam` | 只有标准 `SourceBar` 变体进入内部 | 不认识任何 provider 原生类型 |
| **合成层** | `instrument.gleam`（标准层的小 `SourceBar` → 大 `SourceBar`） | 把小的标准 `SourceBar` 组织成大的标准 `SourceBar` | 不出现 `IbSourceBar`；数据源侧的周期变化不在这里做 |

owner 逐字锚点：
- 转化：*"转化是当下状态下，立刻把各种规格的甘草药材，经过处理，变成标准饮片"*。
- 谁做转化：*"什么模块从外部数据源获得数据，谁就做这件事…只有glibe里面对接数据源的模块做标准化转换转化"*。
- 边界：*"只有标准SourceBar的变体可以进入instrument和timeframe等内部部门"*。
- 合成：*"ib只有5秒钟realtime 数据给你的话，他的模块把标准化的5秒数据给你 instrument 了，看你 instrument 如何组织安排工作，去把标准的小sourcebar合成标准的大sourcebar了"*。

---

## 2. IB 原生层：定义完整的 `IbSourceBar` 变体集

按官文 21 个 barSize（`docs/ISSUE-...-incomplete.md` §2.1）逐一定义，命名沿用项目既有规则"来源 + bar 名称 + 时间跨度"（owner 逐字）：

```
IbSourceBarOneSecond, IbSourceBarFiveSecond, IbSourceBarTenSecond,
IbSourceBarFifteenSecond, IbSourceBarThirtySecond,
IbSourceBarOneMinute, IbSourceBarTwoMinute, IbSourceBarThreeMinute,
IbSourceBarFiveMinute, IbSourceBarTenMinute, IbSourceBarFifteenMinute,
IbSourceBarTwentyMinute, IbSourceBarThirtyMinute,
IbSourceBarOneHour, IbSourceBarTwoHour, IbSourceBarThreeHour,
IbSourceBarFourHour, IbSourceBarEightHour,
IbSourceBarOneDay, IbSourceBarOneWeek, IbSourceBarOneMonth
```

字段沿用官文 `historical-data-bar` 的 8 个要素（现有 `FiveSecond` 已一一对应，见查错报告 §2.4）：
`time: Timestamp, open: Float, high: Float, low: Float, close: Float, volume: Int, wap: Float, count: Int`。

**设计判断**：21 个是官文全集，一次定义到位，不再"用到哪个加哪个"。owner 逐字"ib自定义类型，你没有定义完整，要看ib文档来补齐"——补齐指的是**全集**，不是我此前的单个 `FiveSecond`。

---

## 3. 转化层：每个 `IbSourceBar` 变体一个 `to_sourcebar`

- 命名：`ib/sourcebar.to_sourcebar(ib_sourcebar: IbSourceBar) -> Result(SourceBar, SourceBarRejection)`（具体签名在计划阶段定）。
- 一对一：21 个 IB 变体 → 标准 `SourceBar` 对应变体；即时、无累计、无等待。
- `closed` 字段（owner 逐字提示）：*"标准SourceBar 仅需一个 closed: option(Boolean) field, 即可提取数据源这类信息…对于没有特别字段的，当然这个option就是没有啦"*。
  - **设计判断**：标准 `SourceBar` 各变体加 `closed: Option(Bool)`，表达"这个周期走完了没有"。IB 有明确判别字段的数据源填 `Some(bool)`，没有的填 `None`。这是标准层形状调整，**会影响现有 9 个变体与全部构造点，属本次最大改动**，写在计划里由 owner 过目。
  - 这样 21 个 barSize 不需要 21 个标准变体就能表达时段——时段仍由标准变体区分；`closed` 只承担"是否走完"这一件事，与 owner 提示一致。

---

## 4. 合成层：IB 自己的类型合成 IB 自己的类型

owner 逐字纠正：*"ib自己的数据类型合成自己的数据类型，是因为其他自定义各变体向标准变体的转换必须存在"*。

- **IB 内部合成**：`IbSourceBarFiveSecond` 逐根累积 → `IbSourceBarOneMinute` 等 IB 自定义大周期变体；函数写在 `ib/sourcebar.gleam`，产出 IB 类型。
- **再转化**：合成出的 IB 大周期变体走 §3 的 `to_sourcebar` → 标准 `SourceBar` 变体。
- **instrument 只接标准**：`instrument.gleam` 删掉 `IbSourceBar` 的 import 与 9 个 hardcoded 分派臂；标准层的小 `SourceBar` 合成大 `SourceBar` 是 instrument 的事，与 IB 内部合成是**两段不同的合成**，不混。
- 边界结果：`IbSourceBar` 不出现在 `instrument.gleam` / `timeframe.gleam` / `test/glibe_test.gleam` 的 instrument 调用里。

---

## 5. 关键区分：转化 ≠ 合成（本轮错误的根）

| | 转化 `to_sourcebar` | 合成 `compose` |
|---|---|---|
| 输入 | 一个 IB 自定义变体（当下收到） | 多个小 `SourceBar`（标准层）或多个 `IbSourceBar`（原生层） |
| 输出 | 一个标准 `SourceBar` 变体 | 一个更大的同族变体 |
| 何时 | 立刻，一对一 | 跨多根累计，到周期边界 |
| 位置 | `ib/sourcebar.gleam`（谁收数据谁转化） | IB 原生层 / 标准合成层各一段 |
| 我之前的错 | 没有转化函数（§3.2） | 把合成写成"IB→标准"的硬编码（§3.3），跳过了 IB 自己的大周期变体 |

owner 逐字："你把**转化**，篡改成**'合成'**，篡改用词，混淆视听" —— 本设计把两者分开落地。

---

## 6. 保留有用信息（owner："不要丢失有用信息"）

- `WAP` / `barCount`：官文 8 字段已有，21 个变体全部保留，不因"暂时没消费方"删掉。
- binance 交易字段（`quote_asset_volume` / `number_of_trades` / `taker_buy_*`）：owner 提示要研究"交易信号、order id、成交报告 id 是否该进 `DataBar`"。**本轮不处理**——属 binance 侧的独立补缺，另立计划，不与本次 IB 完成混做。
- owner 逐字："即便暂时没有用到，也不要丢失，要保留。"

---

## 7. 停下来等 owner 看的点

1. §2 的 21 个变体全集命名是否与 owner 预期一致。
2. §3 的 `closed: Option(Bool)` 加到标准 `SourceBar` 9 个变体——这是标准层形状改动，影响面最大。
3. §4 的两段合成（IB 原生层 + 标准合成层）分工是否符合 owner 设想。

**不改实现 body、不提交。** 你确认后我按 `.planning/phases/11-ib-sourcebar/11-00-PLAN.md` 用 GDLTDD 执行。
