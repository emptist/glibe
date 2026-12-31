//// The closed set that keys `Instrument.timeframes`. Implements
//// `.planning/BRIEF.md`.
////
//// READS: `gleam_time.Timestamp`.
//// WRITES: `Interval`, the key of `Instrument.timeframes:
//// Dict(Interval, Timeframe)` (R23 / R37).
////
//// R37: the interval is the name the HOLDER gives, so it is a Dict key and
//// never a field of `Timeframe`. Owner: *"你的左手不知道他是左还是右"*.
//// R21: constructors are spelled out with the type name; owner's own list:
//// *"what is D1/H1/H4? … such as IntervalOneDay, IntervalFourHour, and so
//// on."* Wire codes like `"1h"` live ONLY in the codec / adapter.
//// R13: adding a constructor makes every incomplete `case` a compile error.
////
//// ONE CLOSED SET, THREE PLACES. The nine constructors below ARE the nine
//// variants of `api/sourcebar.SourceBar` and the nine target grades a
//// provider must be able to write. A provider that serves them all
//// (Binance) maps one-to-one; a provider that serves only a finer native
//// granularity (IB's five seconds) writes one composition function per
//// constructor in ITS OWN module (`ib/sourcebar.accumulate(..)`). That
//// finer native span is a variant of THAT source's bar, never a tenth
//// `Interval` and never a tenth standard `SourceBar` variant. Owner
//// 2026-11-13: *"转换周期的工作是在SourceBar层面完成的"*, so the change
//// happens before a `DataBar` exists and `DataBar` needs no variant.
////
//// R29: `sourcebar_closed(..)` is a UTC unix-second grid. An exchange whose
//// grid is not UTC-aligned (US equities open 09:30 Eastern, one hour
//// earlier in summer) is a market-calendar debt: when a consumer for that
//// market exists it belongs to that market's rules with `tzif`, never to a
//// fixed offset here. R30: the web view's local wall clock is an
//// OUTPUT-side projection; it never changes this grid.
////
//// NAMING (owner 2026-11-15): the noun comes from the `SourceBar` Type,
//// the verb is `close`, and neither is `bucket` / `ends` / `started`. The
//// difference from `timeframe.working_databar_archived(..)` is a difference
//// of VALUES: a `SourceBar` closes when its period completes, while
//// `working_databar` was already closed on entry and is archived when the
//// computation assigned to it is done. Owner's verbatim words are in
//// `docs/RULINGS.md` (2026-11-15 执行注记).
////
//// R19 status: bodies filled — `to_string(..)` / `from_string(..)` (the
//// `Interval` codec pair) and `sourcebar_closed(..)` (the UTC unix-second
//// grid predicate for all nine intervals, R27 / R29; exchange-session and
//// DST alignment stays R29 market-calendar debt). No `todo` remains here.
////
//// OWNER ANNOTATION (verbatim, closed in 22-08): originally above `all()`;
//// that list is gone from `src/` (per-interval values come from total `case`
//// functions in `config.gleam` and literal lists in tests), owner text kept
//// verbatim and unmodified:
//// <**human: 这里的 Interval 明显是一个多变体type呀，也就是其他语言的enum，为什么使用方要用到他的list？这不是头上长头吗？**>

import gleam/time/timestamp.{type Timestamp}

/// The intervals. Constructors carry the type name and spell the value out
/// in full (R21); exchange wire codes are not model names.
pub type Interval {
  /// One minute.
  IntervalOneMinute
  /// Three minutes.
  IntervalThreeMinute
  /// Fifteen minutes.
  IntervalFifteenMinute
  /// Thirty minutes.
  IntervalThirtyMinute
  /// One hour.
  IntervalOneHour
  /// Four hours.
  IntervalFourHour
  /// One day.
  IntervalOneDay
  /// One week.
  IntervalOneWeek
  /// One month.
  IntervalOneMonth
}

/// The exchange wire spelling. Boundary data, never a constructor name.
pub fn to_string(interval: Interval) -> String {
  case interval {
    IntervalOneMinute -> "1m"
    IntervalThreeMinute -> "3m"
    IntervalFifteenMinute -> "15m"
    IntervalThirtyMinute -> "30m"
    IntervalOneHour -> "1h"
    IntervalFourHour -> "4h"
    IntervalOneDay -> "1d"
    IntervalOneWeek -> "1wk"
    IntervalOneMonth -> "1mo"
  }
}

/// Read a wire spelling. Failure has nothing to say, so the error is `Nil`
/// (core §6); this is a codec, not a validation layer.
pub fn from_string(name: String) -> Result(Interval, Nil) {
  case name {
    "1m" -> Ok(IntervalOneMinute)
    "3m" -> Ok(IntervalThreeMinute)
    "15m" -> Ok(IntervalFifteenMinute)
    "30m" -> Ok(IntervalThirtyMinute)
    "1h" -> Ok(IntervalOneHour)
    "4h" -> Ok(IntervalFourHour)
    "1d" -> Ok(IntervalOneDay)
    "1wk" -> Ok(IntervalOneWeek)
    "1mo" -> Ok(IntervalOneMonth)
    _ -> Error(Nil)
  }
}

/// The name is settled as `sourcebar_closed(..)` (RULINGS.md:2829-2843): the noun
/// comes from the `SourceBar` Type and `close` stays in the function name; the
/// official conventions page has no rule for Bool/predicate verb tense.
/// READS: the `Interval` key of `Instrument.timeframes` and one absolute
/// `Timestamp`. WRITES: one `Bool` — whether a `SourceBar` of that
/// interval has closed at that `Timestamp` on the UTC unix-second grid
/// (R27 / R29).
///
/// The reader is `ib/sourcebar.accumulate(..)`: it takes ONE arriving IB bar
/// and uses this grid to know whether a whole bar of the target period has
/// closed. It lives in the data-source module and builds IB's OWN larger
/// variant; the boundary is a PERIOD, not a count of bars. The target period
/// is the `Interval` VALUE it is handed — one name for one concept (R102),
/// where before there were nine functions whose names each carried their own
/// copy of the period (R108: the IB bar is IB's shape; the standard bar is
/// the system's view; the door is where the two meet).
///
/// `sourcebar` names the one Type in this question and `closed` is the
/// verb IN the name. A candle's `open` means open and its `close` means
/// close; there is no other word for either. This is NOT
/// `timeframe.working_databar_archived(..)`: that bar was already closed
/// before it entered the system, and `archived` names the end of the work
/// THIS system assigned to it (R39). Pure UTC calendar grid, no offset, no
/// system clock. Market-session/DST calendar alignment stays R29 debt.
pub fn sourcebar_closed(interval: Interval, timestamp: Timestamp) -> Bool {
  let #(seconds, _nanoseconds) =
    timestamp.to_unix_seconds_and_nanoseconds(timestamp)
  case interval {
    IntervalOneMinute -> seconds % 60 == 0
    IntervalThreeMinute -> seconds % 180 == 0
    IntervalFifteenMinute -> seconds % 900 == 0
    IntervalThirtyMinute -> seconds % 1800 == 0
    IntervalOneHour -> seconds % 3600 == 0
    IntervalFourHour -> seconds % 14_400 == 0
    IntervalOneDay -> seconds % 86_400 == 0
    IntervalOneWeek -> { seconds + 259_200 } % 604_800 == 0
    IntervalOneMonth -> is_first_day_of_month_utc(seconds)
  }
}

/// Whether the unix-second instant falls on 00:00:00 UTC of the 1st day of a
/// month in the proleptic Gregorian calendar. Pure integer O(1) arithmetic
/// (Hinnant's `civil_from_days` decomposition, 1970-01-01 civil offset
/// 719_468 days); exact for leap February (29 days) and 30/31-day months.
fn is_first_day_of_month_utc(seconds: Int) -> Bool {
  let days = seconds / 86_400
  let z = days + 719_468
  let era = z / 146_097
  let doe = z - era * 146_097
  let yoe = { doe - doe / 1460 + doe / 36_524 - doe / 146_096 } / 365
  let doy = doe - { 365 * yoe + yoe / 4 - yoe / 100 }
  let mp = { 5 * doy + 2 } / 153
  let day = doy - { 153 * mp + 2 } / 5 + 1
  day == 1
}
