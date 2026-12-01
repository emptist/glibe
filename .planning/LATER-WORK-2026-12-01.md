# 事项清单 — 2026-12-01（§1–§3 已完成，§4–§5 未着手）

> 每条标注状态与计划完整性。**已完成**项保留落地记录（做了什么、验证结果），
> 便于后续会话确认，不伪装成未做。**未着手**项注明缺什么。
>
> 本文件**不是待裁决项**：`docs/PENDING_DECISIONS.md` 决策区仍为 **0 项**。全部是
> "按已定规则继续做"的实现工作，不设选择题、不推给 owner。
>
> 依据链：owner 逐字见 `docs/PENDING_DECISIONS.md`、`docs/ISSUE-2026-12-01-binance-wire-fields.md`；
> 官文字段见后者 §3；模块归属见 `docs/DESIGN-2026-12-01-binance-module-organization.md`。

## 1. ✅ 已完成 — Binance REST 12 字段 → 唯一 `BinanceKline`

官文事实与 owner 逐字见 `docs/ISSUE-2026-12-01-binance-wire-fields.md` §3.1；
"一个官文类型不许两套"的清理见 `docs/ISSUE-2026-12-01-binance-two-types.md`。

- **type**：一个官文 REST kline = 一个 Gleam 类型 `kline.BinanceKline`（9 变体各
  12 字段，强类型，interval 由变体承载）。曾短暂存在的 `BinanceKlineWire`/`KlineCell`
  已删除——owner：*"为什么一个类型弄出两套东西，正确的类型设计了不用"*。
- **解码器**：`history.decode_binance_klines` 用
  `decode.list(of: decode.list(of: decode.dynamic))` 读原生行，逐位置转强类型：
  LONG 字段 `decode.int`、decimal STRING 字段 `decode.string` + `float.parse`、
  ms → `Timestamp`。`decode.field(int,…)` 在 Erlang 只索引 Gleam List 前 8 个元素，
  故用 `decode.dynamic` 绕开（无索引上限）。
- **错误**：坏字段精确实位 `FetchBadNumber(field_index)`（A 方案，不退化成
  `FetchDecodeFailed`）；字段数不足 12 整体拒绝。
- **出口**：`decode_klines` 解码 → 按 `close_time` 过滤闭仓 → 统一走
  `kline.to_sourcebar`（全 provider 唯一的 REST 标准出口）。
- **测试**：`decode_binance_klines_preserves_all_twelve_official_fields_test`
  钉住真实 payload 的 12 个强类型字段真值；`..._refuses_a_short_row_test`；
  `..._names_the_bad_field_index_test` 钉住 `FetchBadNumber(1)`。
- **验证**：见 §7 门禁记录（131 passed）。

## 2. ✅ 已完成 — Binance WS 17 字段

官文 `k` 对象 17 字段 `t,T,s,i,f,L,o,c,h,l,v,n,x,q,V,Q,B` 见 ISSUE §3.2。

- **type**：`BinanceRealtimeKline` 9 个变体各 7 → 16 字段，补 `T/s/f/L/n/q/V/Q/B`，
  名字用全称（`close_time`/`symbol`/`first_trade_id`/`last_trade_id`/`number_of_trades`/
  `quote_asset_volume`/`taker_buy_base_asset_volume`/`taker_buy_quote_asset_volume`/`ignore`）。
  **单字母只留在 wire 传输层**（为减小 JSON 体积），不进 Gleam type（owner 2026-12-01；
  R21 全称）。`i`(interval) 由变体承载，不入字段（R23/R37）——16 字段 + interval 变体 = 17。
- **测试**：`one_minute_kline` 辅助构造 16 字段；`binance_realtime_kline_preserves_all_official_fields_test`
  钉住后 9 字段真值；`closed` 转化测试复用辅助函数。

## 3. ✅ 已完成 — Phase 14 模块重组

代码见 `src/glibe/binance/{history,realtime}.gleam`，计划见 `.planning/phases/14-binance-module-organization/14-00-PLAN.md`。

- `rest.gleam` → `history.gleam`（HTTP 下载 + wire 解码）+ `realtime.gleam`（WS 推送参数），
  `rest.gleam` 删除；`RestError` → `FetchError`。
- 测试 `binance_rest_test.gleam` → `binance_history_test.gleam`；活动代码 `rest` 命名零命中。
- 两个 `to_sourcebar` 各归其原生类型：`kline`（REST `BinanceKline`）、`kline`（WS
  `BinanceRealtimeKline`）。`history` 不再自持标准出口，只解码 + 过滤 + 调用前者。

## 4. Phase 10 — `databar_list` → `databar_dict`（排队最久的"正事"）

- **状态**：未着手。
- **计划完整性**：**不完整** —— `10-00-PLAN.md` 写在命名清理之前，其中符号名可能已过时；
  `10-02-PLAN.md`（S1）与 S1 测试核对清单 `10-01-S1-test-audit.md` 已读，但**当前代码符号尚未
  逐项核对**，不能直接照搬计划执行。
- **要做**：S1 = `databar_list` → `databar_dict: Dict(Int, DataBar)`，保持行为等价
  （dict 按 idx 寻址 vs list 按 head 寻址），影响面最大。
- **缺**：当前实际符号名对照表、S2 及以后阶段的细化。

## 5. IB 三个骨架填充（最终产品必须做）

- **状态**：未着手（骨架已就位并带 `SKELETON` 标签，body 是 todo）。
- **计划完整性**：**不完整** —— 只钉死了缺口位置，无实现设计。
- **要做**：`ib/sourcebar.gleam` 的 `fetch_historical_bars`、`request_bar_size_wire`、
  `subscribe_realtime_bars` —— TWS/wire 订阅、pacing、socket 接线。
- **缺**：TWS API 接线方式、降级策略、WAE 转绿的验收条件。
- **现状**：开发期允许 WAE 红（3 条带标签 `Todo found` + 5 条骨架未用参数）；
  最终产品必须 WAE 绿。系统目前仅靠 Binance 运转，IB 无 `test/` 外调用方。

## 6. Account 按 provider 分族（owner 2026-12-01 追问；新发现缺口）

- **状态**：未着手；只记录 owner 裁定，未出 issue / design / plan。
- **计划完整性**：**不完整** —— 缺 provider 变体集、Broker 形状、ID 归属、读写函数归位、测试清单。
- **owner 逐字**：*"Account怎么可能是一个独立的type？"*；*"难道BinanceAccount以及她的若干变体，和IBAccount以及她的若干变体，两个账户可以通用？？？？"*；*"我说各经纪商账户的类型定义应该在她自己的文件里面，不应该在其他通用模块里面定义，难道 each in its own file 是你所说的独立的Account type的意思？"*。
- **裁定落点**：`docs/RULINGS.md` R85。账户不通用；Account 依附 Broker（R59/R37），不是主干独立层。
- **文件落位**：R50 的 *"should be in its own file"* = 各经纪商账户的 type 定义落在各自 provider 自己的文件（BinanceAccount 在 binance 侧、IBAccount 在 ib 侧），不在通用模块；不是"独立通用 `Account` type 单独放 `account.gleam`"。
- **官文字段调研**：`docs/ISSUE-2026-12-01-account-provider-families.md`（Binance `GET /api/v3/account` 全字段；IB `reqAccountSummary` 29 tag + `reqAccountUpdates` / `updatePortfolio` 回调字段）。字段已知，Gleam 形状未设计。
- **当前代码**：`src/glibe/account.gleam:27` 的 `Account { Account }` 与 `src/glibe/broker.gleam:49` 的 `Dict(AccountId, Account)` 只是通用空壳占位，不是定案。
- **下一步**：先 plan 再 GDLTDD；不得直接把某个 provider 的变体塞进现有空壳。

## 6b. Broker 是 provider 身份，当前是空壳（owner 2026-12-01 看代码后指出；新发现缺口）

- **状态**：未着手；只记录 owner 裁定，未出 issue / design / plan。
- **计划完整性**：**不完整** —— 缺 provider Broker 变体集、字段、与 account/instrument/session 关系、读写归位、测试清单。
- **owner 逐字**：*"broker也完全是空壳，BinanceBroker IBroker完全没有在各自的folder里面定义。难道你用一个抽象的Broker去做交易？"*。
- **裁定落点**：`docs/RULINGS.md` R86。设计源 `glib/docs/reference/switch-home-2026-10-30.md:326` 写 `Broker = provider's identity itself … Binance | IB`。
- **当前代码**：`src/glibe/broker.gleam:46-51` 的 `Broker` 只有两个 Dict；`src/glibe/desk.gleam:59` 装这个通用空壳。`BinanceBroker` / `IBBroker` 在活动树零命中。
- **下一步**：先 plan 再 GDLTDD；provider Broker 类型落在各自 folder。禁止拿空壳冒充已实现。

## 6c. sourcebar 类型与转换链核查 + 系统运行链缺口（owner 2026-12-01 指令；新登记 issue）

- **状态**：类型与转换出口已核查为完整（详见该 issue §2）；运行链缺口全部**未着手**，未出 plan。
- **性质**：owner 逐字 *"你现在只能写issues报告把这些先记下来…有关sourcebar类型，
  以及数据源自定义类型向glibe标准类型的转换，是必须要做好的…整个系统根本无法跑，
  如果能跑那只能是你瞎编瞎跑"*。本轮**只写 issue，未改代码、未进 Phase 10**。
- **完整 issue**：`docs/ISSUE-2026-12-01-sourcebar-chain-runtime-gaps.md`。
- **已做对（§2，可直接作 GDLTDD 起点，不必重做）**：标准 `SourceBar` 9 变体 × 7 字段无
  todo；三 provider 原生类型（`BinanceKline` 9×12 / `BinanceRealtimeKline` 9×16 /
  `IbSourceBar` 21×8）字段完整；三转换出口（REST/WS/IB）穷尽、interval 来自变体、
  closed 来自 provider 判据、原生类型零进入内部层。
- **缺口（§3，全部未着手）**：G1 运行时装配缺失（`main` 是 Hello world，`fetch_klines` /
  `desk_ingest.feed` / WS 转换零生产调用方，131 passed 全是孤立测试）；G2 WS kline 无
  wire→`BinanceRealtimeKline` 解码入口；G3 IB 数据无入口（三骨架 todo + 合成/转化零调用方）；
  G4 REST `closed` 恒 `Some(True)` 的跨模块隐含契约；G5 volume `Float→Int` 截断丢小数。
- **与 Phase 10 正交**：上述缺口在 provider 边界与装配层，Phase 10 改的是 `Timeframe`
  内部容器，无共用读写点；互不阻塞。
- **需裁决项**（只登记不自行定案）：G1 装配层归属与驱动方式、G2 解码函数归属、G4 closed
  硬约束是否类型强制、G5 volume 是否改小数。先 plan 再 GDLTDD。

## 7. 执行顺序（建议，未裁定）

1. §4 Phase 10 dict 化 —— 排队最久、影响面最大，单独一轮。
2. §5 IB 骨架 —— 最终产品前填实。
3. §6 Account provider-specific —— 新发现缺口，尚未设计；与 §4 的优先级未裁定，先停在计划前。
4. §6b Broker provider-specific —— owner 看代码后新发现，空壳；尚未设计。
5. §6c 运行链缺口 —— G1–G5；owner 强调 sourcebar 类型/转换已做对、但系统跑不起来，需先 plan。

## 8. 门禁记录（§1–§3 完成后）

`gleam format --check` / `check` / `docs build` / `export package-interface` 全绿；
`gleam test` **130 passed, no failures**（127 + 3 新增字段测试）；
WAE 红仅因 IB 三处 `SKELETON` 骨架 warning + 5 条骨架未用参数，无 `Unused imported module` 真错误。
