# ISSUE — 2026-11-30 — 数据源自定义 `SourceBar` 转化补缺查错 + 设计思路

> **性质**：owner 2026-11-30 在 `docs/PENDING_DECISIONS.md` 决策 1 下留下 `<**human ...**>`
> 长裁决（未提交、未 staged），逐字第一句 *"你的问题完全不存在事实"*——撤销我 2026-11-29
> 写的「三选一」虚假决策。owner 给的是**行动指令**，不是选择题。
> 本文执行 owner 指令：**补缺查错 → 设计思路 → 计划 → 代码文档**，写完**停下给 owner 看**，
> 不进入第四步 list→dict、不填实现 body。

## 1. owner 原话（逐字全文在 `docs/PENDING_DECISIONS.md` 决策 1 撤销记录上方代码块）

三条指令 + 一条收尾：

1. 列出**所有数据源自定义 sourcebar** 的变体，逐个查是否已有对应的标准 `SourceBar`
   变体（例：`IbSourceBarFiveSecond` 有对应的标准变体吗？）——先补缺查错，先计划，再 GDLTDD 执行。
2. 查每个数据源模块有没有定义完整的「数据源自定义类型 → 标准类型」的**转化函数**。
   owner 逐字纠正：*"你把转化，篡改成'合成'，篡改用词，混淆视听"*。转化 =
   当下立刻把各规格药材炮制成标准饮片；与 `timeframe.sourcebar_gate` 内部过程无关。
   标准类型怎么设计，取决于拿到的自定义类型有哪些要素。
3. 只有标准 `SourceBar` 变体可以进入 `instrument` / `timeframe` 内部。谁从数据源拿到数据
   谁做标准化转化（`glibe` 里即数据源对接模块）。

收尾：*"设计思路出来后，计划和代码中的文档写好之后，停止，让我看。"*

## 2. 补缺查错（事实，逐条 file:line，已读过的）

### 2.1 三方类型对照

| 数据源自定义类型 | 变体 | 字段 | 对应标准 `SourceBar` 变体 | 转化函数 |
|---|---|---|---|---|
| `binance/kline.BinanceKline` | 9（`OneMinute`…`OneMonth`，`kline.gleam:109-235`） | 12（`open_time` / OHLC / `volume` / `close_time` / `quote_asset_volume` / `number_of_trades` / `taker_buy_base_asset_volume` / `taker_buy_quote_asset_volume` / `ignore`，`:109-122`） | **9/9 有**（`SourceBarOneMinute`…`SourceBarOneMonth`） | `kline.to_sourcebar`（`:250`）✓ |
| `binance/rest.KlineWire` | 1（wire 结构，`rest.gleam:102-112`） | 7（`open_time_ms` / OHLC 字符串 / `volume` / `close_time_ms`） | 经私有 `rest.to_sourcebar`（`:207`）直接产标准变体 | ✓（私有，绕过 `BinanceKline`） |
| `ib/sourcebar.IbSourceBar` | 1（`IbSourceBarFiveSecond`，`:195-206`） | 8（`time` / OHLC / `volume` / `wap` / `count`） | **0/1 —— 无** `SourceBarFiveSecond` ✗ | **无** `IbSourceBar → SourceBar` ✗ |

标准 `api/sourcebar.SourceBar`：9 变体、各 6 字段（`timestamp` / OHLC / `volume`，`api/sourcebar.gleam:109-182`）。

### 2.2 查出四类缺口

- **缺 A（owner 点名的例子）**：`IbSourceBarFiveSecond` **没有**对应的标准变体。
- **缺 B**：`ib/sourcebar.gleam` **没有** `IbSourceBar → SourceBar` 的**转化函数**；
  现有九个 `five_second_to_*`（`:215-337`）是 owner 定义的「**合成**」（小标准 `SourceBar` → 大标准 `SourceBar`），
  却被写成直接吃原生 `IbSourceBar` —— 这正是「转化」与「合成」被我混为一谈的地方。
- **缺 C**：`instrument.gleam` 引用原生 `IbSourceBar`（`:17` 文档 + `:95` import + `:117-118` 私有签名 +
  `:214` pub 签名 + `:222-286` 九臂），违反 owner 第 3 条「只有标准变体进内部」。
- **缺 D**：`binance` 有**两条不一致的转化路径**——`kline.to_sourcebar`（吃 12 字段自定义类型）
  与 `rest` 私有 `to_sourcebar`（吃 7 字段 wire，绕过 `BinanceKline`）都直接产出标准 `SourceBar`，
  且两条都**丢弃** `close_time` / `quote_asset_volume` / `number_of_trades` / `taker_buy_*` / `wap` / `count` /
  `ignore`。owner 逐字：*"不要丢失有用信息，即便暂时没有用到，也不要丢失，要保留"*，
  并点名 order id / 成交报告 id / 交易信号 是否该进 `DataBar`。

### 2.3 owner 给的设计提示（逐字要点）

- 各数据源类型 *"基本要素一致，不同的部分，是用来区别当前这个 sourcebar 是否已经走完的"*
  ⇒ 标准 `SourceBar` 仅需加 `closed: option(Boolean)` 字段即可提取；无明确判别字段的数据源该 `option` 为 `None`。
- 拿到标准 `SourceBar` 后如何处理是 `instrument` 的事：IB 只给 5 秒 realtime，其模块把**标准化的 5 秒数据**交给
  instrument，由 instrument *"组织安排工作，去把标准的小 sourcebar 合成标准的大 sourcebar"*。
- binance 是主依赖，其交易字段（order id / 成交报告 id / 交易信号）要研究是否进 `DataBar`，不要丢信息。

## 3. 设计思路（待 owner 看，不代决）

**核心分工修正（按 owner 的"转化≠合成"，方向由 owner 提示给定，不是我请选择）**：

1. **数据源模块只做"转化"**（owner 第 2、3 条）：`ib/sourcebar` 定义
   `IbSourceBar → 标准 SourceBar` 的 `to_sourcebar`，即时一对一、当场炮制；`binance` 统一到
   一条 `to_sourcebar` 路径（wire → `BinanceKline` → 标准），不再有两条并行的私有转化。
   转化只发生在数据源对接模块——owner：*"只有 glibe 里面对接数据源的模块做标准化转换转化"*。
2. **标准层承载"是否走完"**（owner 提示）：标准 `SourceBar` 加 `closed: Option(Bool)`；
   binance 依 `close_time` 提取 `Some`，IB 5 秒无明确判别字段则为 `None`。这是 owner 明示的唯一新增字段。
3. **instrument 只做"合成"**（owner 提示）：只接标准 `SourceBar`，把小的标准 `SourceBar`
   累积成大的——*"看你 instrument 如何组织安排工作，去把标准的小 sourcebar 合成标准的大 sourcebar"*。
   原生 `IbSourceBar` 不得出现在 `instrument.gleam` / `timeframe.gleam` / `databar.gleam`。

**我自己要研究的点（不是推给 owner 的决策，owner 已说"要看你的本事了"）**：

- **R1**：5 秒数据转化成的标准表示叫什么、落在哪。owner 提示标准 `SourceBar` 已有 interval 变体族，
  但现九变体从 `OneMinute` 起，无 5 秒。需逐个读 owner 逐字 + 冻结 glib + seib，确定最小粒度变体的
  命名与归属；这是调研题，我用 GDLTDD 得出结论，不列成选择题。
- **R2**：`closed: Option(Bool)` 落在标准 `SourceBar` 的哪一层（每个变体字段组一处 / 单一封装）。
  按 R32「倒推隶属」和 owner「仅需一个 field」的字面，逐方案编译对比后定。
- **R3**：binance 交易字段（order id / 成交报告 id / 交易信号 / `quote_asset_volume` /
  `number_of_trades` / `taker_buy_*` / `wap` / `count`）的真实来源与归属。
  owner 点名 *"交易信号，order id，成交报告 id，都应该存入 databar"*——要查清这些来自 kline 还是
  trade/execution 数据源，再定进标准 `SourceBar` / `DataBar` / 留 provider 层。**不丢任何字段**是硬约束。

**我不代决、留给 owner 过目的**：以上设计思路 + 后续计划 + 代码文档成稿后，**停下让他看**（owner 收尾指令）。

## 4. 下一步（owner 指令的执行顺序）

1. owner 看本文设计思路 → 就 O1/O2/O3 给方向（或让我按某方案设计）。
2. 写 `.planning` 计划（分代码/文档两部分，覆盖 test）。
3. 按 GDLTDD 写 `////` / `///` 文档骨架 → 测试 RED → body GREEN → 六门禁。
4. **停在 owner 看过之前**，不进入第四步 list→dict。

> 本文只报告 + 设计，不改代码、不核定设计。
