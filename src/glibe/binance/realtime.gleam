//// Binance's WebSocket real-time push boundary. Implements the module split in
//// `.planning/phases/14-binance-module-organization/14-00-PLAN.md` and the push
//// parameters of `.planning/phases/13-realtime-feed-params/13-00-PLAN.md` (13-01).
////
//// The module is named `realtime` as the WS push counterpart of `history`
//// (owner 2026-12-01): HTTP download and real-time push are two acquisition
//// boundaries. Binance's own provider noun stays `BinanceStream` — that is the
//// closed set of streams a subscriber may ask Binance for, not a module name.
////
//// THIS FILE HOLDS ONLY the WS push facts (owner 2026-12-01: *"肯定要先把
//// module划分好，然后才好改其他的东西"*). The HTTP download lives in
//// `binance/history.gleam`; the WS kline shape and its transform live in
//// `binance/kline.gleam`. R80: one file, one ownership relation.
////
//// OFFICIAL REALTIME / PUSH PARAMETERS (surveyed 2026-11-30; owner 2026-11-30:
//// *"实时数据的获取方式，各自不同，如果是推送，推送间隔，推送的类型，也会
//// 各式各样，这些都应该在各自模块中有准确定义"*). Binance spot pushes over
//// WebSocket, so its facts are DEFINED here, not guessed by a caller:
//// - `BinanceStream` is the CLOSED set of spot market-data streams; the kline
////   stream is `<symbol>@kline_<interval>`.
//// - `binance_stream_update_interval_ms(..)` gives each stream's OWN update speed
////   from the official spot WS page: kline / miniTicker / ticker 1000ms,
////   aggTrade / bookTicker / partial-depth 100ms, trade per-fill.
//// - `BinanceRealtimeKline` (`binance/kline.gleam`) carries the WS `k.x` flag
////   as `is_closed`; `realtime_kline_to_sourcebar(..)` maps it to the standard
////   `closed: Some(bool)` — a forming bar is NOT dropped here, that is the
////   live feed's job (frozen glib `trading/live.gleam`).
//// - Session constants: base URL `wss://stream.binance.com:443`,
////   market-data-only `wss://data-stream.binance.vision`, 24h connection
////   lifetime, 20s PING / 60s PONG timeout, 5 messages per second — all
////   verbatim from the spot WS page. These are Binance facts, NOT settings
////   (config.gleam's SCOPE already excludes provider parameters).

/// Binance spot market-data push streams — the CLOSED set a caller may subscribe
/// to. OFFICIAL (spot WebSocket market-data page, surveyed 2026-11-30): the
/// kline stream is `<symbol>@kline_<interval>`, plus trade / aggregate-trade /
/// ticker / book-ticker / depth streams. One constructor per stream type, full
/// names with the `BinanceStream` prefix (R21); the lowercase wire spelling
/// (`@kline_1m`, `@aggTrade`) is adapter data and lives ONLY in the codec, never
/// as a constructor. Defined HERE — the push type is a Binance boundary fact,
/// not a caller-supplied string and not a system setting (config SCOPE excludes
/// provider parameters). A new stream is a new constructor, a compile error in
/// every `case` (R13).
pub type BinanceStream {
  BinanceStreamKline
  BinanceStreamAggregateTrade
  BinanceStreamTrade
  BinanceStreamMiniTicker
  BinanceStreamTicker
  BinanceStreamBookTicker
  BinanceStreamPartialBookDepth
}

/// THE provider's own push interval for each stream type, in milliseconds.
/// OFFICIAL spot WebSocket page (surveyed 2026-11-30, verbatim): kline stream
/// "推送间隔1000毫秒(如有刷新)" / "更新速度 1000ms"; `@miniTicker` 1000ms;
/// `@aggTrade` "更新速度 100ms" (fills at the same price and taking side in a
/// 100ms window are aggregated); `@trade` is pushed per trade. This is a fact
/// about Binance, so it is DEFINED here and a caller never guesses it — the
/// alternative (a number in the caller) is exactly the "瞎编 / 出bug 不知道
/// 怎么来的" owner ruled out. Exhaustive over `BinanceStream` (R13).
pub fn binance_stream_update_interval_ms(stream: BinanceStream) -> Int {
  case stream {
    BinanceStreamKline -> 1000
    BinanceStreamAggregateTrade -> 100
    BinanceStreamTrade -> 1000
    BinanceStreamMiniTicker -> 1000
    BinanceStreamTicker -> 1000
    BinanceStreamBookTicker -> 100
    BinanceStreamPartialBookDepth -> 100
  }
}

/// Binance spot WebSocket base URL. OFFICIAL spot WebSocket page (surveyed
/// 2026-11-30): `wss://stream.binance.com:9443` or `wss://stream.binance.com:443`.
pub const binance_websocket_base_url = "wss://stream.binance.com:443"

/// The market-data-only URL. OFFICIAL: `wss://data-stream.binance.vision` can
/// subscribe to market-data-only streams; account data is unavailable there.
pub const binance_market_data_only_url = "wss://data-stream.binance.vision"

/// A connection's maximum lifetime. OFFICIAL: "每个到 stream.binance.com 的
/// 链接有效期不超过24小时，请妥善处理断线重连".
pub const binance_stream_connection_lifetime_hours = 24

/// Server PING cadence. OFFICIAL: "WebSocket 服务器每20秒发送 PING 消息".
pub const binance_stream_ping_interval_seconds = 20

/// PONG timeout. OFFICIAL: "如果 WebSocket 服务器没有在一分钟之内收到PONG
/// 消息应答，连接会被断开" — one minute = 60 seconds.
pub const binance_stream_pong_timeout_seconds = 60

/// Per-second message ceiling. OFFICIAL: "WebSocket服务器每秒最多接受5个消息"
/// (PING, PONG and JSON subscribe/unsubscribe frames all count).
pub const binance_stream_max_messages_per_second = 5
