# 设计思路 — 2026-12-01 — Binance 模块按类型/函数归属重组

> 性质：owner 2026-12-01 逐字指令 2「分清哪些是类型、哪些是函数，放进组织得当的模块」的
> 设计思路。事实依据见 `docs/ISSUE-2026-12-01-binance-module-organization.md`。
> **本文件只写设计判断，不改实现 body、不提交代码。等 owner 看过再动。**
> 命名全用完整名词；"转化"与"合成"严格分开。
>
> **owner 2026-12-01 后续纠正**：WS 推送模块定名 `realtime.gleam`，与 `history.gleam` 对举；
> 下方模块名按纠正后的定名阅读。owner 逐字：*"the stream module should have been named as
> realtime module (vs history)"*。
>
> 本文保留为初始设计记录；后续 `BinanceKlineWire` 删除与 WS 16 字段补全见
> `docs/ISSUE-2026-12-01-binance-two-types.md`，当前符号以活动代码为准。

---

## 1. 设计原则（owner 逐字锚点 + 项目规则）

- owner 2026-12-01：*"you should find out which are types and which are functions, and put them
  in proper organized modules"* → 先认清每个符号是类型还是函数，再按归属归位，不按"看起来都叫
  to_sourcebar"归类。
- owner 2026-12-01：*"never use rest to mean restful"* → 文件名、类型名、调用点一律去 `rest`。
- R80：一个模块一条归属关系 → HTTP 下载、WS 推送、kline 形态是三条归属，不混装。
- R81：同一归属的函数不分散 → 转化函数跟着它转化的原生类型走。
- R28：每个 provider 保留自己的原生形态，在自己的模块标准化 → 类型定义不离开 binance 模块族。

## 2. 三个模块的归属边界（一句话各一条）

| 模块 | 归属 | 类型 | 函数 / 常量 |
|---|---|---|---|
| `kline.gleam` | Binance 原生 kline **形态**及各自的标准化 | `BinanceKline`(REST 12 字段)、`BinanceRealtimeKline`(WS 7 字段) | `to_sourcebar`、`realtime_kline_to_sourcebar` |
| `history.gleam` | Binance **HTTP 历史下载**边界 | `FetchError`(原 `RestError`)、`KlineLimit`、`KlineLimitError`、`KlineWire`(私有) | `fetch_klines`、`decode_klines`、`server_time`、`decode_server_time`、`kline_limit`、`kline_limit_value`、`interval_to_binance_string`、`describe_error`；私有 `kline_decoder`、`epoch_ms_to_timestamp`、`to_sourcebar`、`parse_number`、`status_to_error`；常量 `default_kline_limit`、`maximum_kline_limit`、`host`、`server_time_url` |
| `realtime.gleam` | Binance **WS 实时推送**边界 | `BinanceStream` | `binance_stream_update_interval_ms`；5 个连接常量 |

`rest.gleam` 删除；`RestError` → `FetchError`。

## 3. 为什么三个 `to_sourcebar` 不算"同一职责分散"

owner 指令 2 点破的关键：**先分清类型与函数**。三个同名函数的输入类型完全不同：

- `kline.to_sourcebar(BinanceKline)` — 12 字段强类型 REST kline → 标准，与 `BinanceKline` 成对；
- `kline.realtime_kline_to_sourcebar(BinanceRealtimeKline)` — WS 7 字段 kline → 标准，与
  `BinanceRealtimeKline` 成对；
- `history` 私有 `to_sourcebar(KlineWire, Interval)` — HTTP wire 字符串 → 标准，与
  `KlineWire` 成对，且是唯一生产路径（`decode_klines` 调用）。

按 R81，函数跟着它读写的类型走：前两个留在 `kline.gleam`（与各自类型同文件），第三个随
`KlineWire` 进 `history.gleam`。三者归位后各属一个类型，**不是**同一归属被拆到三处。

## 4. 为什么这样切而不是别的切法

- **不把 WS 也塞进 `kline.gleam`**：`BinanceStream` 和 5 个连接常量是"订阅会话参数"，与
  "kline 长什么样"不是一条归属（R80）。它们现在挤在 `rest.gleam` 里正是问题本身。
- **不建 `binance.gleam` 汇总模块**：owner 历史上否掉过 provider 联合类型/通用 raw bar
  （R28：binance 的 kline 与 ib 的 bar 绝对不同，保留原生态）。
- **不用 `rest` 命名任何新东西**：owner 12-01 明令。`FetchError` 的 `Fetch` 与既有构造器
  `FetchBadUrl` / `FetchHttpFailed` / `FetchRateLimited` 前缀一致，改名后不改语义。

## 5. 迁移步骤（GDLTDD，实施阶段）

1. 新模块骨架：`history.gleam` / `realtime.gleam` 的 `////` 模块文档 + type + `///` 签名。
2. tests RED：测试 import 改指向新模块名（`binance_rest_test.gleam` → `binance_history_test.gleam`
   或保留文件名只改 import，见 plan 决策）；命名断言跟改。
3. bodies GREEN：把类型/函数搬进新模块，`kline.gleam` 删掉迁走的部分，`rest.gleam` 删除。
4. 活动文档引用更新：`src/glibe/api/sourcebar.gleam:119`、`src/glibe/binance/kline.gleam` 模块文档、
   `test/binance_realtime_test.gleam` 头注释里的 `binance/rest.gleam` 字样。
5. 六门禁 + grep 验证。

## 6. 已由 owner 纠正的命名点

新名字三个：`history.gleam`（HTTP 下载）、`realtime.gleam`（WS 推送）、`FetchError`（原 `RestError`）。
前两者是本次纠正后的定名：`history.gleam`（HTTP 下载）与 `realtime.gleam`（WS 推送）成对；
`FetchError` 为去 `rest` 命名后的 HTTP 错误族。
