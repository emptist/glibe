//// RED-first tests for the 2026-11-30 IB sourcebar correction.
//// Implements `.planning/phases/11-ib-sourcebar/11-00-PLAN.md`.
////
//// Owner's three rulings, each pinned by a test below:
//// ① `IbSourceBar` has the official 21 barSize variants, not one.
//// ② Every variant has a `to_sourcebar(..)` conversion defined IN ib's module.
//// ③ Composition builds an IB variant first, then converts; the standard
////    layer never imports `IbSourceBar` and `instrument` only sees standard
////    `SourceBar`.
////
//// `closed` is None on every IB variant: IB's official eight fields
//// (time/open/high/low/close/volume/WAP/barCount) have NO closed flag — the
//// provider has no actual content to fill, so the Option is None. Binance
//// fills Some from its own `close_time` field (see `kline_test` there).

import gleam/list
import gleam/option.{None, Some}
import gleam/time/timestamp
import glibe/api/sourcebar
import glibe/ib/sourcebar as ib_sourcebar

fn sample_ib_bar() -> ib_sourcebar.IbSourceBar {
  ib_sourcebar.IbSourceBarFiveSecond(
    time: timestamp.from_unix_seconds(100),
    open: 10.0,
    high: 12.0,
    low: 9.0,
    close: 11.0,
    volume: 5,
    wap: 10.5,
    count: 3,
  )
}

/// ② The conversion lives in the DATA SOURCE module and takes only IB's own
/// bar (R28: the interval comes from the variant, not a caller's claim).
pub fn ib_to_sourcebar_shape_test() {
  let _convert: fn(ib_sourcebar.IbSourceBar) -> Result(sourcebar.SourceBar, Nil) =
    ib_sourcebar.to_sourcebar
  Nil
}

/// ② The five-second bar converts to an IB-defined variant BEFORE it reaches
/// the standard layer. The system's nine intervals start at one minute, so a
/// five-second IB bar has no standard counterpart: refusing it here is the
/// typed, honest answer, and composition is the route from five seconds to a
/// standard bar.
pub fn ib_five_second_to_sourcebar_test() {
  assert ib_sourcebar.to_sourcebar(sample_ib_bar()) == Error(Nil)
}

/// ② A historical one-minute IB bar converts one-to-one into the standard
/// one-minute variant. All eight native fields are read here; the three the
/// standard bar does not hold (wap/count) stay in the provider's type.
pub fn ib_one_minute_to_sourcebar_test() {
  let bar =
    ib_sourcebar.IbSourceBarOneMinute(
      time: timestamp.from_unix_seconds(1_499_040_000),
      open: 1.0,
      high: 3.0,
      low: 0.5,
      close: 2.0,
      volume: 7,
      wap: 1.5,
      count: 4,
    )
  assert ib_sourcebar.to_sourcebar(bar)
    == Ok(sourcebar.SourceBarOneMinute(
      timestamp: timestamp.from_unix_seconds(1_499_040_000),
      open: 1.0,
      high: 3.0,
      low: 0.5,
      close: 2.0,
      volume: 7,
      closed: None,
    ))
}

/// ③ Composition builds IB's OWN one-hour variant, not a standard one. The
/// growing value is IB's type; the arriving bar is IB's type; the emitted
/// closed bar is IB's type. Conversion to standard is a separate step.
pub fn ib_composition_builds_ib_variant_test() {
  let #(closed, growing) =
    ib_sourcebar.five_second_to_one_hour(None, sample_ib_bar())
  assert closed == None
  assert growing
    == Some(ib_sourcebar.IbSourceBarOneHour(
      time: timestamp.from_unix_seconds(100),
      open: 10.0,
      high: 12.0,
      low: 9.0,
      close: 11.0,
      volume: 5,
      wap: 10.5,
      count: 3,
    ))
}

/// ③ When the UTC boundary is reached, the whole grown IB bar is emitted and
/// growing returns to None. Converting THAT bar yields the standard variant,
/// carrying closed: None because IB has no closed field of its own.
pub fn ib_composition_converts_to_standard_test() {
  let grown =
    ib_sourcebar.IbSourceBarOneHour(
      time: timestamp.from_unix_seconds(100),
      open: 10.0,
      high: 12.0,
      low: 9.0,
      close: 11.0,
      volume: 5,
      wap: 10.5,
      count: 3,
    )
  let boundary_bar =
    ib_sourcebar.IbSourceBarFiveSecond(
      time: timestamp.from_unix_seconds(3600),
      open: 11.0,
      high: 11.5,
      low: 10.5,
      close: 11.2,
      volume: 7,
      wap: 0.0,
      count: 1,
    )
  let #(closed, growing) =
    ib_sourcebar.five_second_to_one_hour(Some(grown), boundary_bar)
  assert growing == None
  assert closed == Some(grown)
  assert ib_sourcebar.to_sourcebar(grown)
    == Ok(sourcebar.SourceBarOneHour(
      timestamp: timestamp.from_unix_seconds(100),
      open: 10.0,
      high: 12.0,
      low: 9.0,
      close: 11.0,
      volume: 5,
      closed: None,
    ))
}

/// The official per-barSize limits are a TOTAL table over the closed 21-size
/// set — one entry per barSize, no duplicates (R13). This is the "defined
/// sufficiently" owner asked for: the limits are code values in ib's module,
/// not prose a future downloader would have to re-read.
pub fn ib_download_limits_cover_all_21_bar_sizes_test() {
  let limits = ib_sourcebar.ib_download_limits()
  assert list.length(limits) == 21
  let bar_sizes = list.map(limits, fn(limit) { limit.bar_size })
  assert list.length(bar_sizes) == list.length(unique_bar_sizes(bar_sizes))
  Nil
}

/// 1 secs is the lone official exception: 2000 S, every longer unit unsupported.
pub fn one_second_limit_is_2000_seconds_only_test() {
  let assert [one_second, ..] = ib_sourcebar.ib_download_limits()
  assert one_second.maximum_second_duration == 2000
  assert one_second.maximum_day_duration == None
  assert one_second.maximum_week_duration == None
  assert one_second.maximum_month_duration == None
  assert one_second.maximum_year_duration == None
  Nil
}

/// Every other size is 86400 S / 365 D / 52 W / 12 M / 68 Y (official table).
pub fn other_bar_size_limits_are_the_standard_span_test() {
  let limits = ib_sourcebar.ib_download_limits()
  let rest = list.drop(limits, 1)
  assert list.all(rest, fn(limit) {
    limit.maximum_second_duration == 86_400
    && limit.maximum_day_duration == Some(365)
    && limit.maximum_week_duration == Some(52)
    && limit.maximum_month_duration == Some(12)
    && limit.maximum_year_duration == Some(68)
  })
  Nil
}

fn unique_bar_sizes(
  bar_sizes: List(ib_sourcebar.IbBarSize),
) -> List(ib_sourcebar.IbBarSize) {
  list.fold(bar_sizes, [], fn(acc, bar_size) {
    case list.contains(acc, bar_size) {
      True -> acc
      False -> [bar_size, ..acc]
    }
  })
}

/// IB realtime subscription options are the provider's OWN facts, defined in
/// IB's module (owner 2026-11-30: push type / interval differ per source and
/// must be accurately defined, else "瞎编, 以后出bug都不知道怎么出现的").
/// OFFICIAL `reqRealTimeBars` / `realtime_bars.html`: whatToShow has exactly
/// TRADES / MIDPOINT / BID / ASK; volume/VWAP/trade count require TRADES.
pub fn ib_realtime_what_to_show_is_closed_test() {
  let all = [
    ib_sourcebar.IbRealtimeWhatToShowTrades,
    ib_sourcebar.IbRealtimeWhatToShowMidpoint,
    ib_sourcebar.IbRealtimeWhatToShowBid,
    ib_sourcebar.IbRealtimeWhatToShowAsk,
  ]
  assert list.length(all) == 4
  Nil
}

/// Each whatToShow variant has ONE official wire spelling — adapter data held
/// in IB's module, never a caller-supplied string (R21 / R28).
pub fn ib_realtime_what_to_show_wire_test() {
  assert ib_sourcebar.ib_realtime_what_to_show_wire(
      ib_sourcebar.IbRealtimeWhatToShowTrades,
    )
    == "TRADES"
  assert ib_sourcebar.ib_realtime_what_to_show_wire(
      ib_sourcebar.IbRealtimeWhatToShowMidpoint,
    )
    == "MIDPOINT"
  assert ib_sourcebar.ib_realtime_what_to_show_wire(
      ib_sourcebar.IbRealtimeWhatToShowBid,
    )
    == "BID"
  assert ib_sourcebar.ib_realtime_what_to_show_wire(
      ib_sourcebar.IbRealtimeWhatToShowAsk,
    )
    == "ASK"
  Nil
}

/// Realtime bar interval and pacing are IB facts, not settings: only five
/// seconds (EClient: "Currently, only 5 seconds bars are provided"), and no
/// more than 60 NEW realtime-bar requests in 10 minutes (600 seconds).
pub fn ib_realtime_bar_facts_test() {
  assert ib_sourcebar.ib_realtime_bar_seconds == 5
  assert ib_sourcebar.ib_realtime_max_new_subscriptions == 60
  assert ib_sourcebar.ib_realtime_pacing_window_seconds == 600
  Nil
}
