# ISSUE — Account 不是通用 type：Binance / IB 账户族字段调研（2026-12-01）

> 性质：owner 追问后的_provider 官文调研 + 缺口记录_；**只记录事实，不改实现**。
> 裁定见 `docs/RULINGS.md` R85；开放项见 `.planning/LATER-WORK-2026-12-01.md` §6。
>
> owner 逐字：
> *"Account 我不是明确描述过属于那一个type 吗？"*
> *"Account怎么可能是一个独立的type？"*
> *"难道BinanceAccount以及她的若干变体，和IBAccount以及她的若干变体，两个账户可以通用？？？？"*
> *"难道BinanceAccount里面有什么，IBAccount里面有什么，你一无所知？"*
> *"我说各经纪商账户的类型定义应该在她自己的文件里面，不应该在其他通用模块里面定义，难道 each in its own file 是你所说的独立的Account type的意思？"*

---

## 1. 归属判据（不是新设计，是已记载的 owner 规则）

- R59 owner 逐字：`Desk → (at least two values of) Broker → (at least one) Account + (at least 2 values of) Instrument → Timeframe`。Account 在 **Broker** 这一层里面，不是顶层独立层。
- R37 owner 逐字：主干外的 type *"依附于某一个type，但是不是隶属关系"*。Account 依附 `Broker`，不插进主干上下级之间。
- R28：provider 原生形态留在各自 provider 边界；R34：broker 就是 api provider 的另一角度。因此账户也按 provider 分族：**Binance 账户族**和 **IB 账户族**不是同一个东西。
- **文件落位（owner 2026-12-01 逐字澄清）**：*"各经纪商账户的类型定义应该在她自己的文件里面，不应该在其他通用模块里面定义"*。`BinanceAccount` 及其变体的 type 定义落在 binance 侧文件，`IBAccount` 及其变体落在 ib 侧文件。R50 的 *"should be in its own file"* 指的是这件事，不是"一个独立通用 `Account` type 单独放 `account.gleam`"。因此 `src/glibe/account.gleam` 的通用 `Account { Account }` 与 "should be in its own file" 无关，是早期空壳。

## 2. Binance 官文：`GET /api/v3/account`

来源：Binance Spot API，Account Endpoints，`GET /api/v3/account`（官方页，surveyed 2026-12-01）：
`https://developers.binance.com/legacy-docs/binance-spot-api-docs/rest-api/account-endpoints`
中文页：`https://developers.binance.com/legacy-docs/zh-CN/binance-spot-api-docs/rest-api/account-endpoints`

请求参数：`timestamp` (LONG, 必填)、`recvWindow` (DECIMAL, 可选, ≤ 60000)、
`omitZeroBalances` (BOOLEAN, 可选, 默认 false)。数据源标注 `Memory => Database`。

响应字段（官文示例逐项）：

| 字段 | 类型/形状 | 含义 |
|---|---|---|
| `makerCommission` | INT | maker 佣金 |
| `takerCommission` | INT | taker 佣金 |
| `buyerCommission` | INT | 买入佣金 |
| `sellerCommission` | INT | 卖出佣金 |
| `commissionRates` | object | `maker` / `taker` / `buyer` / `seller`，十进制定点字符串 |
| `canTrade` | BOOL | 是否可交易 |
| `canWithdraw` | BOOL | 是否可提现 |
| `canDeposit` | BOOL | 是否可充值 |
| `brokered` | BOOL | 是否经纪账户 |
| `requireSelfTradePrevention` | BOOL | 是否要求自成交防止 |
| `preventSor` | BOOL | 是否阻止 SOR |
| `updateTime` | LONG | 更新时间 |
| `accountType` | STRING | 账户类型，官文示例为 `"SPOT"` |
| `balances` | array | 每项 `{ asset: STRING, free: STRING, locked: STRING }` |
| `permissions` | array of STRING | 官文示例 `["SPOT"]` |
| `uid` | LONG | 用户 id |

WebSocket `account.status` 的 `result` 是同一组账户字段（官方 Account requests 页，surveyed 2026-12-01）。

**未擅自定稿**：`accountType` / `permissions` 的完整闭集必须在写任何 Gleam type 之前从官方页逐项查清；官文示例只给出 `SPOT`，不能据此发明变体。

## 3. IB 官文：`reqAccountSummary` 与 `reqAccountUpdates`

来源：Interactive Brokers TWS API（官方页，surveyed 2026-12-01；页面顶部注明已 deprecated、应转 IBKR Campus，但字段名仍是官方记录）：
- `https://interactivebrokers.github.io/tws-api/classIBApi_1_1AccountSummaryTags.html`
- `https://interactivebrokers.github.io/tws-api/account_summary.html`
- `https://interactivebrokers.github.io/tws-api/interfaceIBApi_1_1EWrapper.html`
- `https://interactivebrokers.github.io/tws-api/account_updates.html`

`AccountSummaryTags` 是 `EClientSocket::reqAccountSummary` 报告的 tag 全集（29 项）：

`AccountType`, `NetLiquidation`, `TotalCashValue`, `SettledCash`, `AccruedCash`,
`BuyingPower`, `EquityWithLoanValue`, `PreviousDayEquityWithLoanValue`,
`GrossPositionValue`, `ReqTEquity`, `ReqTMargin`, `SMA`, `InitMarginReq`,
`MaintMarginReq`, `AvailableFunds`, `ExcessLiquidity`, `Cushion`,
`FullInitMarginReq`, `FullMaintMarginReq`, `FullAvailableFunds`,
`FullExcessLiquidity`, `LookAheadNextChange`, `LookAheadInitMarginReq`,
`LookAheadMaintMarginReq`, `LookAheadAvailableFunds`,
`LookAheadExcessLiquidity`, `HighestSeverity`, `DayTradesRemaining`, `Leverage`。
（上表按官方 class reference 逐项抄录，共 29 项。）

官文对其中关键 tag 的定义（EWrapper `accountSummary` 页）：`NetLiquidation` = 总资产定价基础（total cash + stock + options + bond）；`TotalCashValue` = 交易时点确认的总现金 + futures PNL；`SettledCash` = 结算确认现金；`BuyingPower` = 可买证券的美元价值；`AvailableFunds` = 可交易资金；`ExcessLiquidity` = 强平前保证金缓冲；`Cushion` = 超额流动性占净清算价值百分比；`HighestSeverity` = 接近强平程度；`DayTradesRemaining = -1` 表示不限；`Leverage = GrossPositionValue / NetLiquidation`。

`reqAccountSummary`：初始返回全部所请求值，之后**每 3 分钟**只返回变化值；`$LEDGER` / `$LEDGER:CURRENCY` / `$LEDGER:ALL` 可按币种取 CashBalance / TotalCashBalance；同时最多两个 active summary subscription。

`reqAccountUpdates` / `updateAccountValue` 的回调字段：`key`, `value`, `currency`, `accountName`（C++/Python 第二参数名 `val`）。`accountReady` 为 false 表示 IB 服务器正在重置，当批后续值可能过期。key 后缀 `-C` = commodities，`-S` = securities，无后缀 = totals。一次只能订阅一个账户；FA 账户可在 account code 后加 `A` 取所有子账户。

`updatePortfolio` 的回调字段：`contract`, `position`, `marketPrice`, `marketValue`, `averageCost`, `unrealizedPNL`, `realizedPNL`, `accountName`。

## 4. 结论（针对当前代码）

- `BinanceAccount` 的字段是 commission / permission / balance / uid 一族；`IBAccount` 的字段是 net liquidation / margin / funds / severity / leverage / portfolio positions 一族。**两者 contents 不同，不能通用**，也不能由一个空 `Account { Account }` 代表。
- 当前 `src/glibe/account.gleam:27` 与 `src/glibe/broker.gleam:49` 的通用 `Account` / `Dict(AccountId, Account)` 是早期空壳占位，不是最终设计；本次只记录缺口，不改代码。
- 具体 Gleam 形状（每个 provider 的变体集、id 类型、Broker 是否分变体、读写函数归位）未设计，必须先出 plan 再 GDLTDD。
