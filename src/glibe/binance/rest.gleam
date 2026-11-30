//// The Binance LIVE REST data source. Implements Task 1–2 of
//// `.planning/phases/05-live-feed/05-01-PLAN.md`.
////
//// WHAT ARRIVES, AND WHY THIS IS NOT `binance/kline.gleam`: the public
//// endpoint `GET /api/v3/klines` returns an ARRAY OF ARRAYS — Binance's own
//// wire shape for this endpoint — not the twelve-named-field record that
//// `binance/kline.BinanceKline` models (that record is Binance's other,
//// websocket-facing shape). R28: each provider keeps its native shape and
//// standardises it in its OWN module. So this module decodes the REST wire
//// here and writes the ONE internal standard `SourceBar`; it never pretends
//// the wire is `BinanceKline` and never folds the two shapes together.
////
//// WHY THE DECODE IS PURE AND SEPARATE: `decode_klines` takes a payload
//// STRING, so a test pins it with a REAL captured response from
//// `data-api.binance.vision` — no network in the test gate. `fetch_klines`
//// is the only impure function: it builds the GET, calls `httpc.send`,
//// checks the status, then hands the body to `decode_klines`. This is the
//// sans-IO split (core §11): a request builder + a response parser, with
//// the boundary kept to one function.
////
//// THE WIRE'S FIELDS (owner's provider docs, Binance `/api/v3/klines`):
//// index 0 = Open time (epoch ms), 1 = Open, 2 = High, 3 = Low, 4 = Close,
//// 5 = Volume, 6 = Close time, 7 = Quote asset volume, 8 = Number of trades,
//// 9 = Taker buy base, 10 = Taker buy quote, 11 = Ignore. On the Erlang
//// target `decode.field` indexes only the first EIGHT list elements, so
//// this module reads 0–6 — the six a standard bar needs (0 + 1..5) plus
//// `close_time` (6). Fields 7–11 are not needed to birth a `SourceBar` and
//// are deliberately NOT invented: they belong to the WS record in
//// `binance/kline.gleam` when a consumer needs them (R26).
////
//// THE CLOSED-BAR LAW — the exchange's own words: a kline's values are final
//// only AFTER its period ends. Binance returns the still-forming candle as the
//// LAST element of the response, and that candle's `close_time` (wire index 6)
//// is the end of its period while its close and volume are still moving. So
//// this module keeps a kline only when `close_time <= exchange_now`, where
//// `exchange_now` is the EXCHANGE's clock (`/api/v3/time` → `serverTime`), not
//// the local one: "has the exchange closed this bar" is a fact about the
//// exchange, and a local clock would answer it with our own drift.
//// The clock is read BEFORE the klines are fetched, so the comparison is
//// conservative — a bar that closed in between is refused and arrives on the
//// next poll, rather than arriving with values that were still moving.
//// THE MODEL ASKS NO CLOCK (R33): `timeframe.sourcebar_gate` stays pure, and
//// a `SourceBar` that has not closed never reaches it (R39) — the provider is
//// where that question is answered (frozen glib: *"the provider drops every
//// kline the exchange has not closed"*, `glib/trading/live.gleam:30`).
////
//// R27: the wire's epoch milliseconds become ONE absolute `Timestamp` HERE,
//// at the boundary, and nowhere else. R23/R37: the interval is the caller's
//// key and names the standard variant; it is not a field smuggled onto a bar.
//// R33: history and live are ONE stream of real klines. A fetch failure is
//// reported to the caller, never papered over with synthetic data.
////
//// R19 status (2026-11-25): skeleton — `////` → types → `///` + signature →
//// `todo` → RED test → one body at a time to GREEN.
////
//// OFFICIAL DOWNLOAD LIMITS (surveyed 2026-11-30; this is the LAST-LINE data
//// source, so its limits are DEFINED here, not left to the caller — owner:
//// *"Binance功能必须完整，因为他是最后防线"*). `GET /api/v3/klines`, official
//// spot page `developers.binance.com` › 行情接口:
//// - `limit`: default 500, MAXIMUM 1000 — enforced by `KlineLimit`, so an
////   illegal count cannot be built and sent (定义域不溢出).
//// - request weight: 2 per klines call. The REST `/api/v3` IP weight ceiling is
////   NOT hard-coded here: the exchange publishes the current value in
////   `/api/v3/exchangeInfo` → `rateLimits` (`REQUEST_WEIGHT`, `interval=MINUTE`);
////   the official WebSocket rate-limits page shows `limit: 6000` as its current
////   per-minute example. A fixed number in our code would drift from the
////   exchange, so 429/418 are handled as typed errors instead.
//// - 429 = request-weight limit hit; the caller MUST back off (official:
////   *"收到429时,您有责任停止发送请求"*). 418 = IP ban for ignoring 429
////   (*"收到429后仍然继续违反访问限制,会被封禁IP"*, 2 minutes to 3 days).
////   Both keep their own `RestError` constructor; they are not flattened into
////   `FetchBadStatus`.
//// Unlike IB there is NO per-interval download cap on the klines endpoint;
//// the bound is the per-request count above (official page shows only
//// `limit` 500/1000, `startTime`/`endTime`, weight 2).
////
//// OFFICIAL REALTIME / PUSH PARAMETERS (surveyed 2026-11-30; owner 2026-11-30:
//// *"实时数据的获取方式，各自不同，如果是推送，推送间隔，推送的类型，也会
//// 各式各样，这些都应该在各自模块中有准确定义"*). Binance spot pushes over
//// WebSocket, so its facts are DEFINED here, not guessed by a caller:
//// - `BinanceStream` is the CLOSED set of spot market-data streams; the kline
////   stream is `<symbol>@kline_<interval>`.
//// - `binance_stream_update_interval_ms` gives each stream's OWN update speed
////   from the official spot WS page: kline / miniTicker / ticker 1000ms,
////   aggTrade / bookTicker / partial-depth 100ms, trade per-fill.
//// - `BinanceRealtimeKline` (`binance/kline.gleam`) carries the WS `k.x` flag
////   as `is_closed`; `realtime_kline_to_sourcebar` maps it to the standard
////   `closed: Some(bool)` — a forming bar is NOT dropped here, that is the
////   live feed's job (frozen glib `trading/live.gleam`).
//// - Session constants: base URL `wss://stream.binance.com:443`,
////   market-data-only `wss://data-stream.binance.vision`, 24h connection
////   lifetime, 20s PING / 60s PONG timeout, 5 messages per second — all
////   verbatim from the spot WS page. These are Binance facts, NOT settings
////   (config.gleam's SCOPE already excludes provider parameters).

import gleam/dynamic/decode
import gleam/float
import gleam/http/request
import gleam/httpc
import gleam/int
import gleam/json
import gleam/list
import gleam/option.{Some}
import gleam/result
import gleam/time/timestamp.{type Timestamp}
import glibe/api/interval.{type Interval}
import glibe/api/sourcebar.{
  type SourceBar, SourceBarFifteenMinute, SourceBarFourHour, SourceBarOneDay,
  SourceBarOneHour, SourceBarOneMinute, SourceBarOneMonth, SourceBarOneWeek,
  SourceBarThirtyMinute, SourceBarThreeMinute,
}

/// The public, official market-data host. `api.binance.com` and
/// `api-gcp.binance.com` time out from this host (measured 2026-11-25);
/// `data-api.binance.vision` returns HTTP 200 with live klines. This is the
/// provider's own host spelling, held here as the provider's boundary fact.
const host = "https://data-api.binance.vision/api/v3/klines"

/// A real failure of a REST fetch, one constructor per failure that has a
/// caller. Errors carry the context needed to diagnose them (core §6), never
/// a bare `String`.
pub type RestError {
  /// The URL could not be built.
  FetchBadUrl
  /// The HTTP request failed at the transport / TLS layer.
  FetchHttpFailed
  /// The exchange answered, but not with 200. Carries the real status code.
  FetchBadStatus(status: Int)
  /// The body was not the kline wire shape.
  FetchDecodeFailed
  /// A numeric wire field (price, volume, epoch) failed to parse. Carries
  /// the field's wire index so the caller can locate it.
  FetchBadNumber(field_index: Int)
  /// The exchange's CLOCK body was not `{"serverTime": …}` — the clock is what
  /// says whether a kline has closed, so a missing clock is its own failure.
  FetchBadServerTimeBody
  /// Binance answered 429: the request-weight limit was hit and the caller
  /// MUST back off (official: *"收到429时,您有责任停止发送请求"*). Kept distinct
  /// from a generic bad status so the last-line defence can react to it.
  FetchRateLimited
  /// Binance answered 418: an IP ban after ignoring 429 (official: *"收到429后
  /// 仍然继续违反访问限制,会被封禁IP"*). Never papered over as a normal status.
  FetchIpBanned
}

/// The download COUNT is Binance's own bounded value, so it is DEFINED here in
/// binance's module — not a bare `Int` from a caller whose domain could overflow
/// (owner 2026-11-30: *"与之相关的各项参数，都应该在各自的模块定义"*). Official
/// `/api/v3/klines`: default 500, max 1000. The constructor refuses anything
/// outside 1..=1000; a wrong value cannot reach the download at all (core §2).
pub type KlineLimit {
  KlineLimit(Int)
}

/// Why a requested kline count is not legal. One constructor per real bound,
/// carrying the offending value so a caller can diagnose it (core §6).
pub type KlineLimitError {
  KlineLimitBelowMinimum(Int)
  KlineLimitAboveMaximum(Int)
}

/// The official default count when the caller has no preference.
pub const default_kline_limit = 500

/// The official maximum count for one `/api/v3/klines` request.
pub const maximum_kline_limit = 1000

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

/// Construct a legal kline count. READS an `Int`, WRITES a `KlineLimit` only when
/// it is inside Binance's 1..=1000 domain; otherwise the real bound is returned
/// as an error. No panic, no silent clamp — a wrong count is refused (R13).
pub fn kline_limit(count: Int) -> Result(KlineLimit, KlineLimitError) {
  case count < 1 {
    True -> Error(KlineLimitBelowMinimum(count))
    False ->
      case count > maximum_kline_limit {
        True -> Error(KlineLimitAboveMaximum(count))
        False -> Ok(KlineLimit(count))
      }
  }
}

/// The count this limit carries, for the wire URL builder.
pub fn kline_limit_value(limit: KlineLimit) -> Int {
  case limit {
    KlineLimit(count) -> count
  }
}

/// One kline's seven usable wire fields, decoded from the array. Held only
/// inside this module: it is the REST wire's own shape, not an internal bar.
/// `close_time_ms` is the end of the kline's period — the exchange's own word
/// for "this bar is over".
type KlineWire {
  KlineWire(
    open_time_ms: Int,
    open: String,
    high: String,
    low: String,
    close: String,
    volume: String,
    close_time_ms: Int,
  )
}

/// Binance's own spelling of the interval for `GET /api/v3/klines`
/// (`1m`/`3m`/`15m`/`30m`/`1h`/`4h`/`1d`/`1w`/`1M`) — the exchange's wire
/// code, never a type constructor (R21). Mirrors frozen glib
/// `binance.gleam:218-236`. Names every `Interval` variant, so adding a
/// tenth period is an `Inexhaustive patterns` error here (R13).
pub fn interval_to_binance_string(interval: Interval) -> String {
  case interval {
    interval.IntervalOneMinute -> "1m"
    interval.IntervalThreeMinute -> "3m"
    interval.IntervalFifteenMinute -> "15m"
    interval.IntervalThirtyMinute -> "30m"
    interval.IntervalOneHour -> "1h"
    interval.IntervalFourHour -> "4h"
    interval.IntervalOneDay -> "1d"
    interval.IntervalOneWeek -> "1w"
    // Capital M is Binance's month; the settings file spells it 1mo.
    interval.IntervalOneMonth -> "1M"
  }
}

/// The wire body in, standard bars out — PURE, so a real captured payload can
/// pin it without a network. Decodes `decode_klines`'s array-of-arrays into
/// `KlineWire`, keeps only the klines the exchange has CLOSED (their
/// `close_time` is not after `exchange_now_ms` — the exchange's own clock),
/// folds each epoch-ms to an absolute `Timestamp` (R27), and births the
/// standard `SourceBar` variant named by `interval` (R23/R37).
/// Names every variant, so a tenth is a compile error (R13). A malformed
/// numeric field becomes `FetchBadNumber` — refusal, never a panic.
pub fn decode_klines(
  payload: String,
  interval: Interval,
  exchange_now_ms: Int,
) -> Result(List(SourceBar), RestError) {
  case json.parse(payload, decode.list(of: kline_decoder())) {
    Error(_) -> Error(FetchDecodeFailed)
    Ok(wires) ->
      wires
      |> list.filter(fn(wire) { wire.close_time_ms <= exchange_now_ms })
      |> list.try_map(fn(wire) { to_sourcebar(wire, interval) })
  }
}

/// The exchange's own clock, in epoch milliseconds — PURE, so a captured body
/// pins it without a network. Binance's `/api/v3/time` answers
/// `{"serverTime": <epoch ms>}`; the milliseconds are the exchange's, not ours,
/// so the closed-bar comparison carries no clock drift of our own.
pub fn decode_server_time(payload: String) -> Result(Int, RestError) {
  case
    json.parse(payload, decode.field("serverTime", decode.int, decode.success))
  {
    Error(_) -> Error(FetchBadServerTimeBody)
    Ok(exchange_now_ms) -> Ok(exchange_now_ms)
  }
}

/// The decoder for ONE kline array. Reads fields 0–6 — the six a standard bar
/// needs (0 + 1..5) and `close_time` (6), the end of the bar's period — with
/// the prices/volume arriving as numeric STRINGS (Binance's own wire
/// spelling) and the epoch times as milliseconds. The parse to Float/Int is
/// deferred to `to_sourcebar` so a bad number becomes a typed
/// `FetchBadNumber` rather than a decoder failure with no field index.
fn kline_decoder() -> decode.Decoder(KlineWire) {
  use open_time_ms <- decode.field(0, decode.int)
  use open <- decode.field(1, decode.string)
  use high <- decode.field(2, decode.string)
  use low <- decode.field(3, decode.string)
  use close <- decode.field(4, decode.string)
  use volume <- decode.field(5, decode.string)
  use close_time_ms <- decode.field(6, decode.int)
  decode.success(KlineWire(
    open_time_ms: open_time_ms,
    open: open,
    high: high,
    low: low,
    close: close,
    volume: volume,
    close_time_ms: close_time_ms,
  ))
}

/// Fold the wire's epoch milliseconds into one absolute `Timestamp` (R27),
/// the same truncation glib `sourcebar.gleam:298` proved exact for every bar
/// from 2020 on. The domain is positive epochs, so ms % 1000 is never negative.
fn epoch_ms_to_timestamp(ms: Int) -> Timestamp {
  timestamp.from_unix_seconds_and_nanoseconds(
    ms / 1000,
    int.absolute_value(ms % 1000) * 1_000_000,
  )
}

/// ONE wire kline becomes ONE standard bar of the caller's interval. Strings
/// are parsed here so a malformed field names its wire index (R13). Names
/// every interval variant, so a tenth period is a compile error (R13).
fn to_sourcebar(
  wire: KlineWire,
  interval: Interval,
) -> Result(SourceBar, RestError) {
  use open <- result.try(parse_number(wire.open, 1))
  use high <- result.try(parse_number(wire.high, 2))
  use low <- result.try(parse_number(wire.low, 3))
  use close <- result.try(parse_number(wire.close, 4))
  use volume_float <- result.try(parse_number(wire.volume, 5))
  let timestamp = epoch_ms_to_timestamp(wire.open_time_ms)
  let volume = float.truncate(volume_float)
  Ok(case interval {
    interval.IntervalOneMinute ->
      SourceBarOneMinute(
        timestamp:,
        open:,
        high:,
        low:,
        close:,
        volume:,
        closed: Some(True),
      )
    interval.IntervalThreeMinute ->
      SourceBarThreeMinute(
        timestamp:,
        open:,
        high:,
        low:,
        close:,
        volume:,
        closed: Some(True),
      )
    interval.IntervalFifteenMinute ->
      SourceBarFifteenMinute(
        timestamp:,
        open:,
        high:,
        low:,
        close:,
        volume:,
        closed: Some(True),
      )
    interval.IntervalThirtyMinute ->
      SourceBarThirtyMinute(
        timestamp:,
        open:,
        high:,
        low:,
        close:,
        volume:,
        closed: Some(True),
      )
    interval.IntervalOneHour ->
      SourceBarOneHour(
        timestamp:,
        open:,
        high:,
        low:,
        close:,
        volume:,
        closed: Some(True),
      )
    interval.IntervalFourHour ->
      SourceBarFourHour(
        timestamp:,
        open:,
        high:,
        low:,
        close:,
        volume:,
        closed: Some(True),
      )
    interval.IntervalOneDay ->
      SourceBarOneDay(
        timestamp:,
        open:,
        high:,
        low:,
        close:,
        volume:,
        closed: Some(True),
      )
    interval.IntervalOneWeek ->
      SourceBarOneWeek(
        timestamp:,
        open:,
        high:,
        low:,
        close:,
        volume:,
        closed: Some(True),
      )
    interval.IntervalOneMonth ->
      SourceBarOneMonth(
        timestamp:,
        open:,
        high:,
        low:,
        close:,
        volume:,
        closed: Some(True),
      )
  })
}

/// A numeric wire field is a decimal string; parse it or name the field index
/// that failed (R13), never panic and never a fabricated zero.
fn parse_number(value: String, field_index: Int) -> Result(Float, RestError) {
  case float.parse(value) {
    Error(_) -> Error(FetchBadNumber(field_index))
    Ok(number) -> Ok(number)
  }
}

/// The exchange's clock endpoint. Binance's own spelling of the one question
/// the boundary must ask: "has the exchange closed this bar?"
const server_time_url = "https://data-api.binance.vision/api/v3/time"

/// The impure half of the clock: ask the exchange what time it is. One small
/// request, and the answer is the exchange's own — never our local wall clock.
pub fn server_time() -> Result(Int, RestError) {
  use request <- result.try(
    request.to(server_time_url) |> result.map_error(fn(_) { FetchBadUrl }),
  )
  use response <- result.try(
    httpc.send(request) |> result.map_error(fn(_) { FetchHttpFailed }),
  )
  case response.status {
    200 -> decode_server_time(response.body)
    status -> Error(status_to_error(status))
  }
}

/// A non-200 status is NOT one flat failure: 429 (back off) and 418 (IP ban)
/// are distinct official states the last-line defence must see separately, so
/// they keep their own constructors; every other status carries its real code.
fn status_to_error(status: Int) -> RestError {
  case status {
    429 -> FetchRateLimited
    418 -> FetchIpBanned
    code -> FetchBadStatus(code)
  }
}

/// The impure boundary: build `GET /api/v3/klines?symbol=…&interval=…&limit=…`,
/// send it with `httpc`, require status 200, and hand the body to
/// `decode_klines` together with the EXCHANGE's clock. Never falls back to
/// synthetic bars: any failure is returned so the caller can log and retry
/// (R33, no fake data).
///
/// THE CLOCK IS READ FIRST, and the order matters: the clock says a bar was
/// already closed when the clock was read, so the klines snapshot taken AFTER
/// it holds that bar's final values. Read the other way round, a bar could
/// close between the snapshot and the clock, and its still-moving values would
/// be admitted as if they were final.
pub fn fetch_klines(
  symbol: String,
  interval: Interval,
  limit: KlineLimit,
) -> Result(List(SourceBar), RestError) {
  use exchange_now_ms <- result.try(server_time())
  let url =
    host
    <> "?symbol="
    <> symbol
    <> "&interval="
    <> interval_to_binance_string(interval)
    <> "&limit="
    <> int.to_string(kline_limit_value(limit))
  use request <- result.try(
    request.to(url) |> result.map_error(fn(_) { FetchBadUrl }),
  )
  use response <- result.try(
    httpc.send(request) |> result.map_error(fn(_) { FetchHttpFailed }),
  )
  case response.status {
    200 -> decode_klines(response.body, interval, exchange_now_ms)
    status -> Error(status_to_error(status))
  }
}

/// A human-readable line for logging a failed fetch. Names every error
/// variant, so a new failure is a compile error here (R13).
pub fn describe_error(error: RestError) -> String {
  case error {
    FetchBadUrl -> "could not build the Binance request URL"
    FetchHttpFailed -> "the Binance HTTP request failed at the transport layer"
    FetchBadStatus(status) ->
      "Binance answered with status " <> int.to_string(status)
    FetchDecodeFailed -> "the Binance kline body was not decodable"
    FetchBadNumber(field_index) ->
      "Binance kline bad numeric field at index " <> int.to_string(field_index)
    FetchBadServerTimeBody -> "the Binance serverTime body was not decodable"
    FetchRateLimited -> "Binance answered 429: back off before the next request"
    FetchIpBanned -> "Binance answered 418: this IP is banned"
  }
}
