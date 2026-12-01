# 事项清单 — 2026-12-01（§1–§3 已完成，§4–§5 未着手）

> 每条标注状态与计划完整性。**已完成**项保留落地记录（做了什么、验证结果），
> 便于后续会话确认，不伪装成未做。**未着手**项注明缺什么。
>
> 本文件**不是待裁决项**：`docs/PENDING_DECISIONS.md` 决策区仍为 **0 项**。全部是
> "按已定规则继续做"的实现工作，不设选择题、不推给 owner。
>
> 依据链：owner 逐字见 `docs/PENDING_DECISIONS.md`、`docs/ISSUE-2026-12-01-binance-wire-fields.md`；
> 官文字段见后者 §3；模块归属见 `docs/DESIGN-2026-12-01-binance-module-organization.md`。

## 1. ✅ 已完成 — Binance REST wire 12 字段（owner 点名）

官文事实与 owner 逐字已入库 `docs/ISSUE-2026-12-01-binance-wire-fields.md` §3.1。

- **type**：`KlineWire` → `BinanceKlineWire`，7 → 官文 12 字段，名字逐字用官文，
  并设为 `pub`（provider 原生形态公开，供测试钉住字段）。
- **解码器**：`kline_decoder` 用 `decode.list(of: kline_cell_decoder())` + `decode.then`
  按位置读全 12 字段，不再塞假值；`KlineCell`(Int|String) `one_of` 处理 LONG/decimal
  混合类型；字段数不足 12 或类型错位整体 `FetchDecodeFailed`。
  `decode.field(int,…)` 在 Erlang 只索引 Gleam List 前 8 个元素，故不用它。
- **公开出口**：新增 `decode_kline_wires(payload) -> Result(List(BinanceKlineWire), FetchError)`
  （R47 命名读者）；`decode_klines` 复用它再转标准 `SourceBar`。
- **测试**：`decode_kline_wires_preserves_all_twelve_official_fields_test` 钉住真实 payload
  的 12 个字段真值（尤其后 5 个不再假值）；`decode_kline_wires_refuses_a_short_row_test`
  钉住 8 字段行被拒。
- **验证**：见 §7 门禁记录（130 passed）。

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

代码见 `src/glibe/binance/{history,stream}.gleam`，计划见 `.planning/phases/14-binance-module-organization/14-00-PLAN.md`。

- `rest.gleam` → `history.gleam`（HTTP 下载）+ `stream.gleam`（WS 推送参数），`rest.gleam` 删除；
  `RestError` → `FetchError`，`KlineWire` → `BinanceKlineWire`。
- 测试 `binance_rest_test.gleam` → `binance_history_test.gleam`；活动代码 `rest` 命名零命中。
- 三个 `to_sourcebar` 各归其类型：`history`（wire）、`kline`（REST 强类型）、`kline`（WS 实时）。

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

## 6. 执行顺序（建议，未裁定）

1. §4 Phase 10 dict 化 —— 唯一的"正事"，排队最久、影响面最大，单独一轮。
2. §5 IB 骨架 —— 最终产品前填实。

## 7. 门禁记录（§1–§3 完成后）

`gleam format --check` / `check` / `docs build` / `export package-interface` 全绿；
`gleam test` **130 passed, no failures**（127 + 3 新增字段测试）；
WAE 红仅因 IB 三处 `SKELETON` 骨架 warning + 5 条骨架未用参数，无 `Unused imported module` 真错误。
