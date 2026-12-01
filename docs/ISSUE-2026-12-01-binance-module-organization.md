# ISSUE — Binance 数据源模块组织：弃用 `rest` 命名 + 按类型/函数归属重新分模块

> 性质：owner 2026-12-01 两条逐字指令的调研 + 问题记录。**只记录问题和事实，不改实现。**
> owner 逐字：
> 1. *"first of all you should never use rest to mean restful anytime anywhere unless you're an idot."*
> 2. *"secondly, you should find out which are types and which are functions, and put them in proper organized modules"*
>
> 收尾规则（owner 2026-11-30 逐字，见 `docs/PENDING_DECISIONS.md`）：
> *"设计思路出来后，计划和代码中的文档写好之后，停止，让我看。"*
> ⇒ 本轮只出 issue + design + plan 三份文档，停在 owner 看过之前，不进入实现。
>
> **owner 2026-12-01 后续纠正**：WS 推送模块定名 `realtime.gleam`，与 `history.gleam` 对举；
> 下方第 2/3 节的模块名按纠正后的定名阅读。owner 逐字：*"the stream module should have been
> named as realtime module (vs history)"*。

---

## 1. 问题（实测，非印象）

### 1.1 命名错误：`rest` 表示 RESTful
`src/glibe/binance/rest.gleam` 的文件名、`RestError` 类型、`rest.` 调用点全部用 `rest` 指代 HTTP
RESTful 取数。owner 明令此用法在任何时候任何地方都不成立。需全部改名。

### 1.2 归属混乱：一个文件混了两类数据获取方式
`rest.gleam` 一个文件里同时装了：

- **HTTP 历史下载**：`KlineWire`（私有 wire 类型）、`decode_klines`/`kline_decoder`、
  `epoch_ms_to_timestamp`、私有 `to_sourcebar(wire, interval)`、`parse_number`、`server_time`/
  `decode_server_time`、`status_to_error`、`fetch_klines`、`interval_to_binance_string`、
  `KlineLimit`/`KlineLimitError`/`kline_limit`/`kline_limit_value`、`Fetch*` 错误族。
- **WebSocket 实时推送**：`BinanceStream`（7 构造器）、`binance_stream_update_interval_ms`、
  `binance_websocket_base_url` 等 5 个 WS 连接常量。

两类获取方式的官方参数互不相干（一个是 `GET /api/v3/klines` 的 limit/weight/429/418，一个是
WS 的 1000/100ms 推送间隔、24h 连接、20s PING/60s PONG、5 msg/s），却挤在同一文件，违反
R80（一文件一归属关系）。

### 1.3 三个 `to_sourcebar` 分散（R81 表面症状）
| 函数 | 输入类型 | 实际调用方 |
|---|---|---|
| `kline.to_sourcebar` | `BinanceKline`（REST 12 字段强类型） | **仅 test**（`glibe_test.gleam:701/729`） |
| `kline.realtime_kline_to_sourcebar` | `BinanceRealtimeKline`（WS 7 字段含 `is_closed`） | **仅 test**（`binance_realtime_test.gleam:89`） |
| `rest` 私有 `to_sourcebar` | `KlineWire`（REST 7 字段 wire 字符串） | `decode_klines`（唯一生产路径） |

owner 指令 2 要求「分清哪些是类型、哪些是函数，放进组织得当的模块」——关键事实是：
**三个函数各转化一个不同类型，不是同一职责被拆散**。真实生产路径只走第三个；前两个是
「类型定义 + 转化函数」成对存在、供未来消费方使用（R26：有用信息先定义不丢）。

---

## 2. 归属判定（每个符号归到哪里，依据 R80/R81）

| 符号 | 性质 | 当前位置 | 应归模块 | 依据 |
|---|---|---|---|---|
| `BinanceKline`（9 变体，12 字段） | 类型 | kline.gleam | `kline.gleam`（不动） | Binance REST 原生 kline 形态（R28） |
| `BinanceRealtimeKline`（9 变体，7 字段） | 类型 | kline.gleam | `kline.gleam`（不动） | Binance WS 原生 kline 形态（R28） |
| `to_sourcebar` | 函数 | kline.gleam | `kline.gleam`（不动） | 与 `BinanceKline` 成对（R81：转化跟原生类型走） |
| `realtime_kline_to_sourcebar` | 函数 | kline.gleam | `kline.gleam`（不动） | 与 `BinanceRealtimeKline` 成对 |
| `KlineWire`（私有） | 类型 | rest.gleam | `history.gleam` | HTTP wire 形态，HTTP 下载模块私有 |
| `decode_klines` / `kline_decoder` / `epoch_ms_to_timestamp` / 私有 `to_sourcebar` / `parse_number` | 函数 | rest.gleam | `history.gleam` | HTTP wire→标准 的纯解码链 |
| `server_time` / `decode_server_time` / `status_to_error` / `fetch_klines` | 函数 | rest.gleam | `history.gleam` | HTTP 取数 + 交易所时钟 |
| `interval_to_binance_string` | 函数 | rest.gleam | `history.gleam` | HTTP URL 的 wire 编码 |
| `RestError` → 改名 | 类型 | rest.gleam | `history.gleam` | HTTP 错误族；名字去 `rest` |
| `KlineLimit` / `KlineLimitError` / `kline_limit` / `kline_limit_value` / 两个 limit 常量 | 类型+函数 | rest.gleam | `history.gleam` | HTTP 下载条数上限（官文 500/1000） |
| `BinanceStream`（7 构造器） | 类型 | rest.gleam | `realtime.gleam` | WS 推送流类型，非 HTTP |
| `binance_stream_update_interval_ms` | 函数 | rest.gleam | `realtime.gleam` | WS 推送间隔（1000/100ms） |
| 5 个 `binance_*` WS 连接常量 | 常量 | rest.gleam | `realtime.gleam` | WS 会话参数（24h/20s/60s/5 msg） |

## 3. 新模块划分（owner 指令 2 的落地）

| 模块 | 归属（一句话） | 含什么 |
|---|---|---|
| `binance/kline.gleam` | Binance 的原生 kline **形态** + 各自的标准化转化 | 2 个类型 + 2 个 `to_sourcebar` 函数 |
| `binance/history.gleam`（新） | Binance HTTP **历史下载**边界 | wire 类型、HTTP 错误族、下载上限、全部 HTTP 解码/取数函数 |
| `binance/realtime.gleam`（新） | Binance WS **实时推送**边界 | `BinanceStream` 类型、推送间隔函数、5 个连接常量 |

`rest.gleam` 删除。改名规则：`RestError` → `FetchError`（"rest" → 描述 HTTP 取数的 `Fetch`，
与构造器 `FetchBadUrl`/`FetchHttpFailed`/… 的前缀一致，避免裸 `rest`）。

> 命名点已定：`history.gleam` / `realtime.gleam` / `FetchError`；WS 模块名经 owner 2026-12-01
> 后续纠正为 `realtime.gleam`，与 `history.gleam` 对举。

## 4. 不在本轮范围（避免过度扩张）

- 不动 `BinanceKline` / `BinanceRealtimeKline` 的字段集，不改转化语义，不补生产调用方——
  那是「数据源自定义类型变体 vs 标准变体补缺」的另一条工作（owner 2026-11-30 批注第 1 条），
  本轮只按 owner 12-01 指令做**模块组织**。
- 不动历史文档（R38 no rewind）：`docs/RULINGS.md`、归档 plan、deprecated 里的 `rest` 字样
  保持原文；只改活动代码 + 活动文档的新引用。
- 不进入 Phase 10 list→dict（owner 明确"停在 owner 看过之前"）。

## 5. 验证方式（实施阶段）

- 六门禁：format / check / docs build / export package-interface / test / WAE。
- WAE 红只允许 IB 三处 `SKELETON` 骨架 warning（08dfeb9 已标签化）；不得出现
  `Unused imported module` 等真错误。
- `grep -rn 'rest' src/glibe/binance/ test/binance_*` 在活动代码零命中（RULINGS 历史原文除外）。
