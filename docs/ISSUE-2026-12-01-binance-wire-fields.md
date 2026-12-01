# ISSUE — 2026-12-01 — Binance wire 字段必须全部定义，不得随便取舍

## 1. owner 指令（逐字）

> "因为你说binance给你12个无名字段数据，现在要准确定义 BinanceSourceBar or BinanceKline
> type 里面要有哪些 field，这里必须要定义的，不能随便取舍，因为12的值应该都是有用的，
> 要查文档，将名字找到，放进type field里面"
>
> "KlineWire这个名字也要改，加上Binance，否则会造成后期的混乱。"

此前审计文档已记 owner 逐字（2026-11-30）：
*"不要丢失有用信息，即便暂时没有用到，也不要丢失，要保留"*
（`docs/ISSUE-2026-11-30-sourcebar-conversion-audit.md:47`）。

## 2. 根因

`KlineWire`（`src/glibe/binance/rest.gleam:256`）是我当初"随便取舍"的产物：Binance REST
wire 给 12 个字段，它只定义了 7 个（index 0–6），丢掉 7–11。理由曾是"标准 bar 不需要"——
这正是 owner 否掉的取舍逻辑。类型名 `KlineWire` 又不带 provider 前缀，多数据源并列时会混淆。

## 3. 官文事实（已查证，非推断）

### 3.1 REST `GET /api/v3/klines` — 每根 kline 是 12 元素数组

Binance Spot API 官方 market-data 文档（developers.binance.com，查证 2026-12-01）：

| index | 官方字段名 | type | wire 形态 |
|---:|---|---|---|
| 0 | Open time | LONG | 毫秒 epoch（int） |
| 1 | Open | STRING | 价格字符串 |
| 2 | High | STRING | 价格字符串 |
| 3 | Low | STRING | 价格字符串 |
| 4 | Close | STRING | 价格字符串 |
| 5 | Volume | STRING | 数量字符串 |
| 6 | Close time | LONG | 毫秒 epoch（int） |
| 7 | Quote asset volume | STRING | 成交额字符串 |
| 8 | Number of trades | LONG | 成交笔数（int） |
| 9 | Taker buy base asset volume | STRING | 主动买入量字符串 |
| 10 | Taker buy quote asset volume | STRING | 主动买入额字符串 |
| 11 | Ignore | STRING | 保留字段（"0"） |

### 3.2 WS `<symbol>@kline_<interval>` 的 `k` 对象 — 17 字段

官文 payload（developers.binance.com，查证 2026-12-01）逐字段：
`t`(start), `T`(close), `s`(symbol), `i`(interval), `f`(first trade id), `L`(last trade id),
`o`(open), `c`(close), `h`(high), `l`(low), `v`(volume), `n`(number of trades),
`x`(is closed), `q`(quote asset volume), `V`(taker buy base), `Q`(taker buy quote),
`B`(ignore)。

## 4. 处置

### 4.1 ✅ 已完成（REST 12 字段这条线，owner 明确点名）

> 2026-12-01 后续修正：一度把 12 字段放进 `BinanceKlineWire`（第二个 wire 类型），
> owner 定性为"一个类型弄出两套东西、正确的类型设计了不用"。已按
> `docs/ISSUE-2026-12-01-binance-two-types.md` 清理——**只留 `BinanceKline` 一个原生
> 类型**，`BinanceKlineWire`/`KlineCell` 删除。下面字段事实不变，承载类型改为唯一。

- **一个官文 REST kline = 一个 Gleam 类型** `kline.BinanceKline`（9 变体各 12 字段，
  强类型），官文 12 字段名逐字用全称：`open_time` / `open` / `high` / `low` /
  `close` / `volume` / `close_time` / `quote_asset_volume` / `number_of_trades` /
  `taker_buy_base_asset_volume` / `taker_buy_quote_asset_volume` / `ignore`。
- 解码器 `history.decode_binance_klines` 用 `decode.list(of: decode.dynamic)` 读整行
  （`decode.field(int,…)` 在 Erlang 只索引 Gleam List 前 8 个元素），逐位置转强类型，
  **不丢失任何字段**；坏数字精确报 `FetchBadNumber(field_index)`。
- 标准 `SourceBar` 转化走唯一出口 `kline.to_sourcebar`；其余 5 个字段**保留在
  `BinanceKline` 里**，符合 R28/R26"不丢信息，即便当前无消费方"。

### 4.2 ✅ 已完成 — WS 17 字段这条线

owner 2026-12-01 后续逐字："这部分的工作，尤其是 Binance 的数据源自定义类型，必须定义完整，
不留死角"——明确把 WS 也纳入。`BinanceRealtimeKline` 9 变体各 7 → 16 字段，补全
`T/s/f/L/n/q/V/Q/B`；`i`(interval) 由变体承载（R23/R37），16 + 1 = 17。

**命名原则（owner 2026-12-01）**：Binance 的单字母 `T/s/f/L/n/q/V/Q/B` 是 wire 传输层
为减小 JSON 体积的缩写，**不照搬进 Gleam type**；已知全称的字段一律用全称
（`close_time`/`symbol`/`first_trade_id`/`last_trade_id`/`number_of_trades`/
`quote_asset_volume`/`taker_buy_base_asset_volume`/`taker_buy_quote_asset_volume`/`ignore`），
一目了然（R21）。单字母仅出现在文档映射行，说明官文 wire 出处。

测试 `binance_realtime_kline_preserves_all_official_fields_test` 钉住后 9 字段真值。

## 5. 认知锚点（防止再绕）

此前几轮我把一个简单事实讲复杂了，逐条钉死，防止复发：

1. **Gleam type 字段数无上限**——语言规范从无"只能几个 field"之说。
2. "前 8 元素"只是 `decode.field(整数, ...)` 在 Erlang 上对 **Gleam List** 的索引细节
   （stdlib `gleam_stdlib:index/2` 对 list 手写 0–7 子句）；不是解析问题、不是类型问题。
3. **原始 JSON 一直在 Gleam 手里**（`response.body` → `decode_klines(payload: String, ...)`）；
   `json.parse` 用官方 `gleam_json` 包，底层 FFI 到 OTP 27 的 `json:decode/1`，是标准库常规做法。
4. wire 变 Gleam type 是一次性边界转换，`decode.list` 读全部字段无障碍。当前问题不是
   "能不能读"，是"我当初只定义了 7 个字段"——取舍错误，不是技术障碍。

## 6. 门禁预期

- 六门禁全绿；WAE 仅因 IB 三处 `SKELETON` 骨架 warning 红，无新增真错误。
