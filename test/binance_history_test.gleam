//// RED→GREEN tests for the Binance historical-kline HTTP download. Implements
//// Task 1 of `.planning/phases/05-live-feed/05-01-PLAN.md` and the module split
//// in `.planning/phases/14-binance-module-organization/14-00-PLAN.md`.
////
//// The decoder is pinned with a REAL response captured from
//// `data-api.binance.vision/api/v3/klines?symbol=BTCUSDT&interval=1m&limit=3`
//// on 2026-11-25 — not a synthetic sourcebar. Every assertion below checks that
//// the exact numbers the exchange sent survive into standard `SourceBar`s.

import gleam/list
import gleam/option.{Some}
import gleam/time/timestamp
import glibe/api/interval.{
  IntervalFifteenMinute, IntervalFourHour, IntervalOneDay, IntervalOneHour,
  IntervalOneMinute, IntervalOneMonth, IntervalOneWeek, IntervalThirtyMinute,
  IntervalThreeMinute,
}
import glibe/api/sourcebar.{type SourceBar, SourceBarOneMinute}
import glibe/binance/history
import glibe/binance/kline.{type BinanceKline}

/// A real captured kline window: three one-minute BTCUSDT sourcebars. Field order
/// is Binance's own (open_time, open, high, low, close, volume, close_time,
/// quote_asset_volume, number_of_trades, taker_buy_base, taker_buy_quote,
/// ignore). Copied verbatim from the live response on 2026-11-25.
const real_payload =
  "[[1795543680000,\"60127.99000000\",\"60152.38000000\",\"60090.92000000\",\"60151.56000000\",\"6.90149000\",1795543739999,\"414869.40223180\",1642,\"3.07468000\",\"184852.55052500\",\"0\"],[1795543740000,\"60151.55000000\",\"60184.12000000\",\"60138.00000000\",\"60138.01000000\",\"7.47379000\",1795543799999,\"449628.77297470\",1902,\"3.08079000\",\"185337.41767210\",\"0\"],[1795543800000,\"60138.01000000\",\"60163.50000000\",\"60120.28000000\",\"60120.29000000\",\"4.41353000\",1795543859999,\"265446.80814490\",754,\"2.12193000\",\"127629.14337440\",\"0\"]]"

/// A real three-sourcebar response decodes to exactly three standard sourcebars.
pub fn decode_real_payload_yields_three_sourcebars_test() {
  let assert Ok(sourcebars) =
    history.decode_klines(
      real_payload,
      IntervalOneMinute,
      exchange_now_later_ms,
    )
  assert list.length(sourcebars) == 3
  Nil
}

/// The first real sourcebar's six fields survive exactly, and its epoch-ms opens
/// became the same absolute Timestamp. Volume is truncated to Int.
pub fn decode_real_sourcebar_preserves_ohlcv_and_timestamp_test() {
  let assert Ok(sourcebars) =
    history.decode_klines(
      real_payload,
      IntervalOneMinute,
      exchange_now_later_ms,
    )
  let assert [sourcebar, ..] = sourcebars
  assert sourcebar
    == SourceBarOneMinute(
      timestamp: timestamp.from_unix_seconds_and_nanoseconds(1_795_543_680, 0),
      open: 60_127.99,
      high: 60_152.38,
      low: 60_090.92,
      close: 60_151.56,
      volume: 6,
      closed: Some(True),
    )
  Nil
}

/// Every decoded sourcebar is of the interval the caller asked for (R23/R37).
pub fn decode_real_sourcebars_carry_the_requested_interval_test() {
  let assert Ok(sourcebars) =
    history.decode_klines(
      real_payload,
      IntervalOneMinute,
      exchange_now_later_ms,
    )
  assert list.all(sourcebars, is_one_minute)
  Nil
}

/// A body that is not a kline array is refused with a typed error, not a
/// crash and not an empty list silently taken as "no data".
pub fn decode_garbage_returns_error_test() {
  case
    history.decode_klines("not-json", IntervalOneMinute, exchange_now_later_ms)
  {
    Error(_) -> Nil
    Ok(_) -> panic as "garbage payload must be refused"
  }
}

/// Binance's own interval spellings (wire codes, never constructors, R21).
pub fn interval_wire_spellings_test() {
  assert history.interval_to_binance_string(IntervalOneMinute) == "1m"
  Nil
}

/// A REAL response captured from
/// `data-api.binance.vision/api/v3/klines?symbol=BTCUSDT&interval=1m&limit=3`
/// on 2026-11-26 at 21:55:01 GMT — copied verbatim. Its LAST kline was still
/// FORMING at that moment: the exchange's own clock read 1795643702285, while
/// that kline's `close_time` (wire index 6) was 1795643759999 — the period had
/// not ended, so its close and volume were still moving. A kline's values are
/// final only after its period ends.
const forming_payload =
  "[[1795643580000,\"60302.89000000\",\"60302.89000000\",\"60267.00000000\",\"60267.00000000\",\"5.25354000\",1795643639999,\"316724.14505490\",1434,\"1.62868000\",\"98186.23985810\",\"0\"],[1795643640000,\"60266.99000000\",\"60297.36000000\",\"60266.99000000\",\"60278.91000000\",\"3.99766000\",1795643699999,\"240995.29060320\",1207,\"1.98339000\",\"119561.60573930\",\"0\"],[1795643700000,\"60278.90000000\",\"60278.90000000\",\"60274.09000000\",\"60274.09000000\",\"0.04689000\",1795643759999,\"2826.34038180\",73,\"0.00300000\",\"180.82806000\",\"0\"]]"

/// The exchange's own clock at the moment of that capture — Binance's
/// `/api/v3/time` answered `{"serverTime":1795643702285}`.
const exchange_now_ms = 1_795_643_702_285

/// The clock a minute later: by then the third kline's period HAS ended
/// (its `close_time` 1795643759999 is in the past), so the exchange's own
/// values for it are final.
const exchange_now_later_ms = 1_795_643_760_000

/// D1: the kline the exchange had NOT closed is REFUSED — two sourcebars come back,
/// not three. Before the fix the boundary could not know a kline's `close_time`
/// at all (the decoder read wire fields 0-5 only), so the forming sourcebar was
/// admitted, the watermark moved past it, and the settled sourcebar the exchange
/// returned afterwards was rejected as "already seen" — the chart kept a
/// partial sourcebar for good.
pub fn decode_refuses_a_kline_the_exchange_has_not_closed_test() {
  let assert Ok(sourcebars) =
    history.decode_klines(forming_payload, IntervalOneMinute, exchange_now_ms)
  assert list.length(sourcebars) == 2
  Nil
}

/// The SAME response, read a minute later: the third kline's period has ended
/// by then, so the exchange's values for it are final and all three sourcebars are
/// admitted. The refusal above is about the CLOCK, not about the payload.
pub fn decode_admits_the_same_kline_once_its_period_has_ended_test() {
  let assert Ok(sourcebars) =
    history.decode_klines(
      forming_payload,
      IntervalOneMinute,
      exchange_now_later_ms,
    )
  assert list.length(sourcebars) == 3
  Nil
}

/// The exchange's own clock is read from Binance's `serverTime` field.
pub fn decode_server_time_reads_the_exchange_clock_test() {
  assert history.decode_server_time("{\"serverTime\":1795643702285}")
    == Ok(1_795_643_702_285)
  Nil
}

/// A clock body that is not the exchange's shape is refused, never guessed.
pub fn decode_server_time_refuses_a_bad_body_test() {
  case history.decode_server_time("not-json") {
    Error(_) -> Nil
    Ok(_) -> panic as "a bad clock body must be refused"
  }
}

fn is_one_minute(sourcebar: SourceBar) -> Bool {
  case sourcebar {
    SourceBarOneMinute(..) -> True
    _ -> False
  }
}

/// Binance's own limit bound (official `/api/v3/klines`: default 500, max 1000).
/// A value OUTSIDE 1..=1000 cannot be constructed — the limit is DEFINED in the
/// binance module (owner: 参数在各自模块定义、定义域不溢出), not a bare Int the
/// caller may set to anything and the download blindly sends.
pub fn kline_limit_rejects_zero_and_over_maximum_test() {
  assert history.kline_limit(0) == Error(history.KlineLimitBelowMinimum(0))
  assert history.kline_limit(1001)
    == Error(history.KlineLimitAboveMaximum(1001))
  Nil
}

/// ALL TWELVE official wire fields must survive decoding into the ONE native
/// `BinanceKline` type — none discarded, none filled with a fake default,
/// NO SECOND wire type. Owner: "12的值应该都是有用的…要保留" and
/// "正确的类型设计了不用，用的是垃圾狗屎BinanceKlineWire".
/// The five fields after close_time (7–11) were previously stuffed with ""
/// and 0; this test pins their REAL captured values so the loss cannot recur.
pub fn decode_binance_klines_preserves_all_twelve_official_fields_test() {
  let assert Ok(klines) =
    history.decode_binance_klines(real_payload, IntervalOneMinute)
  let assert [first, ..] = klines
  assert first.open_time == timestamp.from_unix_seconds(1_795_543_680)
  assert first.open == 60_127.99
  assert first.high == 60_152.38
  assert first.low == 60_090.92
  assert first.close == 60_151.56
  assert first.volume == 6.90149
  assert first.close_time
    == timestamp.from_unix_seconds_and_nanoseconds(1_795_543_739, 999_000_000)
  assert first.quote_asset_volume == 414_869.4022318
  assert first.number_of_trades == 1642
  assert first.taker_buy_base_asset_volume == 3.07468
  assert first.taker_buy_quote_asset_volume == 184_852.550525
  assert first.ignore == "0"
  Nil
}

/// A wire row with fewer than 12 elements is NOT silently padded — it is
/// refused. A partial field set must become a typed error, never fake zeros.
pub fn decode_binance_klines_refuses_a_short_row_test() {
  let short =
    "[[1795543680000,\"60127.99000000\",\"60152.38000000\",\"60090.92000000\",\"60151.56000000\",\"6.90149000\",1795543739999]]"
  case history.decode_binance_klines(short, IntervalOneMinute) {
    Error(_) -> Nil
    Ok(_) -> panic as "an 8-field row must be refused, not padded"
  }
}

/// A malformed numeric field names its WIRE INDEX (R13) — the error carries
/// which of the twelve fields broke, so the boundary can diagnose it. The
/// field at index 1 (open) is a decimal string; "not-a-number" must produce
/// FetchBadNumber(1), NOT a flat FetchDecodeFailed that loses the location.
pub fn decode_binance_klines_names_the_bad_field_index_test() {
  let bad_open =
    "[[1795543680000,\"not-a-number\",\"60152.38000000\",\"60090.92000000\",\"60151.56000000\",\"6.90149000\",1795543739999,\"414869.40223180\",1642,\"3.07468000\",\"184852.55052500\",\"0\"]]"
  assert history.decode_binance_klines(bad_open, IntervalOneMinute)
    == Error(history.FetchBadNumber(1))
  Nil
}

/// The boundary values and the official default are legal.
pub fn kline_limit_accepts_boundaries_and_default_test() {
  assert history.kline_limit(1) == Ok(history.KlineLimit(1))
  assert history.kline_limit(1000) == Ok(history.KlineLimit(1000))
  assert history.kline_limit(500) == Ok(history.KlineLimit(500))
  Nil
}

/// THE PERIOD IS THE VARIANT (R23 / R37): the wire row carries no period —
/// the period is the caller's key — so the decoder decides which
/// `BinanceKline` variant a row becomes, and that decision must be right for
/// EVERY interval. Before this test only the one-minute path was pinned
/// anywhere, so a mis-mapped variant (an hour asked for, a minute handed
/// back) would have stayed green.
pub fn decode_picks_the_variant_of_the_interval_test() {
  let intervals = [
    IntervalOneMinute,
    IntervalThreeMinute,
    IntervalFifteenMinute,
    IntervalThirtyMinute,
    IntervalOneHour,
    IntervalFourHour,
    IntervalOneDay,
    IntervalOneWeek,
    IntervalOneMonth,
  ]
  list.each(intervals, fn(interval) {
    let assert Ok([first, ..]) =
      history.decode_binance_klines(real_payload, interval)
    assert kline_period(first) == history.interval_to_binance_string(interval)
    Nil
  })
  Nil
}

/// The period a decoded kline ended up carrying, in Binance's own spelling —
/// a VARIANT-to-period reading, so it can be compared against the period the
/// caller asked for without spelling the nine periods a second time.
fn kline_period(kline: BinanceKline) -> String {
  case kline {
    kline.BinanceKlineOneMinute(..) -> "1m"
    kline.BinanceKlineThreeMinute(..) -> "3m"
    kline.BinanceKlineFifteenMinute(..) -> "15m"
    kline.BinanceKlineThirtyMinute(..) -> "30m"
    kline.BinanceKlineOneHour(..) -> "1h"
    kline.BinanceKlineFourHour(..) -> "4h"
    kline.BinanceKlineOneDay(..) -> "1d"
    kline.BinanceKlineOneWeek(..) -> "1w"
    kline.BinanceKlineOneMonth(..) -> "1M"
  }
}
