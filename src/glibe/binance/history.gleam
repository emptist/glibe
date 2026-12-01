//// Binance's historical-kline HTTP download boundary. Implements Task 1–2 of
//// `.planning/phases/05-live-feed/05-01-PLAN.md` and the module reorganisation
//// in `.planning/phases/14-binance-module-organization/14-00-PLAN.md`.
////
//// This module owns ONLY the HTTP download of historical klines (owner
//// 2026-12-01: *"肯定要先把module划分好，然后才好改其他的东西"*). The WS push
//// parameters live in `binance/stream.gleam`; the native typed kline and its
//// transform live in `binance/kline.gleam`. R80: one file, one ownership
//// relation. The failure type is `FetchError` and the wire shape is
//// `BinanceKlineWire` — both fully provider-prefixed (R21).
////
//// WHAT ARRIVES, AND WHY THIS IS NOT `binance/kline.gleam`: the public
//// endpoint `GET /api/v3/klines` returns an ARRAY OF ARRAYS — Binance's own
//// wire shape for this endpoint — not the twelve-named-field record that
//// `binance/kline.BinanceKline` models (that record is Binance's other shape).
//// R28: each provider keeps its native shape and standardises it in its OWN
//// module. So this module decodes the wire here and writes the ONE internal
//// standard `SourceBar`; it never pretends the wire is `BinanceKline` and never
//// folds the two shapes together.
////
//// THE WIRE'S FIELDS (owner's provider docs, Binance `/api/v3/klines`, checked
//// 2026-12-01): index 0 = Open time (epoch ms), 1 = Open, 2 = High, 3 = Low,
//// 4 = Close, 5 = Volume, 6 = Close time, 7 = Quote asset volume,
//// 8 = Number of trades, 9 = Taker buy base, 10 = Taker buy quote, 11 = Ignore.
//// ALL TWELVE are named in `BinanceKlineWire` — owner: *"12的值应该都是有用的，
//// 要查文档，将名字找到，放进type field里面"* and *"不要丢失有用信息，即便暂时
//// 没有用到，也不要丢失，要保留"*. Fields 7–11 are defined even though only
//// 0–6 feed a standard bar today (R26).
////
//// WHY THE DECODE IS PURE AND SEPARATE: `decode_klines` takes a payload
//// STRING, so a test pins it with a REAL captured response from
//// `data-api.binance.vision` — no network in the test gate. `fetch_klines`
//// is the only impure function: it builds the GET, calls `httpc.send`,
//// checks the status, then hands the body to `decode_klines`. This is the
//// sans-IO split (core §11): a request builder + a response parser, with
//// the boundary kept to one function.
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
//// OFFICIAL DOWNLOAD LIMITS (surveyed 2026-11-30; this is the LAST-LINE data
//// source, so its limits are DEFINED here, not left to the caller — owner:
//// *"Binance功能必须完整，因为他是最后防线"*). `GET /api/v3/klines`, official
//// spot page `developers.binance.com` › 行情接口:
//// - `limit`: default 500, MAXIMUM 1000 — enforced by `KlineLimit`, so an
////   illegal count cannot be built and sent (定义域不溢出).
//// - request weight: 2 per klines call. The `/api/v3` IP weight ceiling is
////   NOT hard-coded here: the exchange publishes the current value in
////   `/api/v3/exchangeInfo` → `rateLimits` (`REQUEST_WEIGHT`, `interval=MINUTE`);
////   the official WebSocket rate-limits page shows `limit: 6000` as its current
////   per-minute example. A fixed number in our code would drift from the
////   exchange, so 429/418 are handled as typed errors instead.
//// - 429 = request-weight limit hit; the caller MUST back off (official:
////   *"收到429时,您有责任停止发送请求"*). 418 = IP ban for ignoring 429
////   (*"收到429后仍然继续违反访问限制,会被封禁IP"*, 2 minutes to 3 days).
////   Both keep their own `FetchError` constructor; they are not flattened into
////   `FetchBadStatus`.
//// Unlike IB there is NO per-interval download cap on the klines endpoint;
//// the bound is the per-request count above (official page shows only
//// `limit` 500/1000, `startTime`/`endTime`, weight 2).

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

/// A real failure of a historical-kline download, one constructor per failure
/// that has a caller. Errors carry the context needed to diagnose them (core
/// §6), never a bare `String`.
pub type FetchError {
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

/// One Binance historical kline in the provider's own wire shape — ALL TWELVE
/// fields of `GET /api/v3/klines` (official Binance Spot market-data doc, checked
/// 2026-12-01), none discarded. Field names come verbatim from that doc; the
/// `Int` fields are its LONG ones (0 open time, 6 close time, 8 trade count),
/// the rest are its STRING ones, kept in their raw wire form. Held only inside
/// this module: it is the wire's own shape, not an internal bar.
/// `close_time_ms` (index 6) is the end of the kline's period — the exchange's
/// own word for "this bar is over". Fields 7–11 are defined even though only
/// 0–6 feed the standard bar today — owner: *"不要丢失有用信息，即便暂时没有
/// 用到，也不要丢失，要保留"*. Prefix `Binance` so a second provider's wire
/// type cannot be confused with it (owner 2026-12-01).
pub type BinanceKlineWire {
  BinanceKlineWire(
    open_time_ms: Int,
    open: String,
    high: String,
    low: String,
    close: String,
    volume: String,
    close_time_ms: Int,
    quote_asset_volume: String,
    number_of_trades: Int,
    taker_buy_base_asset_volume: String,
    taker_buy_quote_asset_volume: String,
    ignore: String,
  )
}

/// One positional element of a raw kline array, before it is assigned to a
/// named field. Binance's 12 fields alternate LONG (`Int`) and decimal STRING
/// (`String`), so a row is decoded as a list of these tagged cells and then
/// matched field-by-field. A private decoder detail — never leaves this module.
type KlineCell {
  KlineCellInt(Int)
  KlineCellString(String)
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
/// `BinanceKlineWire`, keeps only the klines the exchange has CLOSED (their
/// `close_time` is not after `exchange_now_ms` — the exchange's own clock),
/// folds each epoch-ms to an absolute `Timestamp` (R27), and births the
/// standard `SourceBar` variant named by `interval` (R23/R37).
/// Names every variant, so a tenth is a compile error (R13). A malformed
/// numeric field becomes `FetchBadNumber` — refusal, never a panic.
pub fn decode_klines(
  payload: String,
  interval: Interval,
  exchange_now_ms: Int,
) -> Result(List(SourceBar), FetchError) {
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
pub fn decode_server_time(payload: String) -> Result(Int, FetchError) {
  case
    json.parse(payload, decode.field("serverTime", decode.int, decode.success))
  {
    Error(_) -> Error(FetchBadServerTimeBody)
    Ok(exchange_now_ms) -> Ok(exchange_now_ms)
  }
}

/// Decode the raw array-of-arrays into the provider's OWN wire shape, all
/// twelve official fields per row, nothing discarded — owner: *"12的值应该
/// 都是有用的…要保留"*. PURE: a captured payload pins it with no network.
/// Public so a test can assert the wire fields survive (R47: name the reader);
/// `decode_klines` is the reader that turns these into standard `SourceBar`s.
/// A row that is not exactly twelve well-typed fields is refused as a whole —
/// no silent padding with fake zeros (R13).
pub fn decode_kline_wires(
  payload: String,
) -> Result(List(BinanceKlineWire), FetchError) {
  case json.parse(payload, decode.list(of: kline_decoder())) {
    Error(_) -> Error(FetchDecodeFailed)
    Ok(wires) -> Ok(wires)
  }
}

/// The decoder for ONE kline array. Binance sends a twelve-element array whose
/// LONG fields (0 open time, 6 close time, 8 trade count) are JSON integers and
/// whose other nine are decimal STRINGS. `decode.field(int, …)` on Erlang
/// indexes only the first eight elements of a Gleam List, so the whole row is
/// read with `decode.list` (no index cap, measured 2026-12-01) into tagged
/// `KlineCell`s, then matched position-by-position into `BinanceKlineWire`.
/// Exactly twelve cells are required; a short/long row or a wrong-typed cell
/// fails the decoder and becomes `FetchDecodeFailed` — never a fake default.
fn kline_decoder() -> decode.Decoder(BinanceKlineWire) {
  decode.list(of: kline_cell_decoder())
  |> decode.then(fn(cells) {
    case cells {
      [
        KlineCellInt(open_time_ms),
        KlineCellString(open),
        KlineCellString(high),
        KlineCellString(low),
        KlineCellString(close),
        KlineCellString(volume),
        KlineCellInt(close_time_ms),
        KlineCellString(quote_asset_volume),
        KlineCellInt(number_of_trades),
        KlineCellString(taker_buy_base_asset_volume),
        KlineCellString(taker_buy_quote_asset_volume),
        KlineCellString(ignore),
      ] ->
        decode.success(BinanceKlineWire(
          open_time_ms: open_time_ms,
          open: open,
          high: high,
          low: low,
          close: close,
          volume: volume,
          close_time_ms: close_time_ms,
          quote_asset_volume: quote_asset_volume,
          number_of_trades: number_of_trades,
          taker_buy_base_asset_volume: taker_buy_base_asset_volume,
          taker_buy_quote_asset_volume: taker_buy_quote_asset_volume,
          ignore: ignore,
        ))
      _ -> decode.failure(binance_kline_wire_placeholder, "12-field kline row")
    }
  })
}

/// A placeholder for a failed decode. Never returned — `decode.failure` only
/// uses it to carry the expected-type name in the error (stdlib contract).
const binance_kline_wire_placeholder =
  BinanceKlineWire(
    open_time_ms: 0,
    open: "",
    high: "",
    low: "",
    close: "",
    volume: "",
    close_time_ms: 0,
    quote_asset_volume: "",
    number_of_trades: 0,
    taker_buy_base_asset_volume: "",
    taker_buy_quote_asset_volume: "",
    ignore: "",
  )

/// One positional cell of a kline row: Binance's LONG fields are JSON ints,
/// the rest decimal strings. `one_of` first tries int, then string.
fn kline_cell_decoder() -> decode.Decoder(KlineCell) {
  decode.one_of(decode.int |> decode.map(KlineCellInt), [
    decode.string |> decode.map(KlineCellString),
  ])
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
/// are parsed here so a malformed field names its wire index (R13). Fields
/// 7–11 of the wire are held but not read yet (R26). Names every interval
/// variant, so a tenth period is a compile error (R13).
fn to_sourcebar(
  wire: BinanceKlineWire,
  interval: Interval,
) -> Result(SourceBar, FetchError) {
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
fn parse_number(value: String, field_index: Int) -> Result(Float, FetchError) {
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
pub fn server_time() -> Result(Int, FetchError) {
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
fn status_to_error(status: Int) -> FetchError {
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
) -> Result(List(SourceBar), FetchError) {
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

/// A human-readable line for logging a failed download. Names every error
/// variant, so a new failure is a compile error here (R13).
pub fn describe_error(error: FetchError) -> String {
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
