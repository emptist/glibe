//// RED for batch 21-08-2 — the IB synthesis, one function.
////
//// Concepts (R108, owner 2026-12-27): the IB bar is IB's OWN shape (its
//// `time`, its `wap`/`count`, its 21 official bar sizes); the standard
//// `SourceBar` is the SYSTEM's view; the door `to_sourcebar(..)` is where
//// the two meet. So the synthesis works in IB's type, and the standard
//// layer never sees an `IbSourceBar`.
////
//// ONE function, `accumulate(growing, arriving, target_interval)` — the
//// target period is a VALUE (an `Interval`), not nine hand-copied function
//// names. Each test below asserts the merged bar's WHOLE record: the
//// variant says the period, the fields say the numbers.

import gleam/int
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/time/timestamp
import glibe/api/interval.{
  type Interval, IntervalFifteenMinute, IntervalFourHour, IntervalOneHour,
  IntervalOneMinute, IntervalThirtyMinute, IntervalThreeMinute,
}
import glibe/ib/sourcebar.{
  type IbSourceBar, IbSourceBarFifteenMinute, IbSourceBarFiveSecond,
  IbSourceBarFourHour, IbSourceBarOneHour, IbSourceBarOneMinute,
  IbSourceBarThirtyMinute, IbSourceBarThreeMinute,
}
import glibe/timeframe

/// 1_499_040_000 = 2017-06-19 00:00:00 UTC — a whole hour, so it sits on
/// EVERY sub-daily grid (60 / 180 / 900 / 1800 / 3600 / 14400).
const ts0 = 1_499_040_000

/// The arriving five-second bar — IB's own variant, IB's own field names.
fn arriving_bar(second: Int) -> IbSourceBar {
  case second == ts0 {
    True ->
      IbSourceBarFiveSecond(
        time: timestamp.from_unix_seconds(ts0),
        open: 10.0,
        high: 11.0,
        low: 9.0,
        close: 10.5,
        volume: 100,
        wap: 10.2,
        count: 1,
      )
    False ->
      IbSourceBarFiveSecond(
        time: timestamp.from_unix_seconds(second),
        open: 10.5,
        high: 12.0,
        low: 10.0,
        close: 11.0,
        volume: 200,
        wap: 10.7,
        count: 2,
      )
  }
}

/// Two arrivals inside the period: the FIRST one opens it, the SECOND one
/// merges into it. The merged bar is what the period holds so far.
fn merged_bar(target_interval: Interval) -> IbSourceBar {
  let #(_, growing) =
    sourcebar.accumulate(None, arriving_bar(ts0), target_interval)
  let assert Some(first) = growing
  let #(_, merged) =
    sourcebar.accumulate(Some(first), arriving_bar(ts0 + 5), target_interval)
  let assert Some(merged) = merged
  merged
}

/// The merged values, hand-computed:
/// open = the FIRST bar's open · high = the largest high · low = the lowest
/// low · close = the LATEST close · volume = the sum · wap / count = the
/// latest · time = the first bar's instant.
fn merged_time() -> timestamp.Timestamp {
  timestamp.from_unix_seconds(ts0)
}

/// The ONE signature (R107: the whole bar in, the whole bar out — the
/// target period is a value, not eight numbers).
pub fn accumulation_signature_is_pinned_test() {
  let _accumulate: fn(Option(IbSourceBar), IbSourceBar, Interval) ->
    #(Option(IbSourceBar), Option(IbSourceBar)) = sourcebar.accumulate
  Nil
}

pub fn one_minute_period_test() {
  assert merged_bar(IntervalOneMinute)
    == IbSourceBarOneMinute(
      time: merged_time(),
      open: 10.0,
      high: 12.0,
      low: 9.0,
      close: 11.0,
      volume: 300,
      wap: 10.7,
      count: 2,
    )
}

pub fn three_minute_period_test() {
  assert merged_bar(IntervalThreeMinute)
    == IbSourceBarThreeMinute(
      time: merged_time(),
      open: 10.0,
      high: 12.0,
      low: 9.0,
      close: 11.0,
      volume: 300,
      wap: 10.7,
      count: 2,
    )
}

pub fn fifteen_minute_period_test() {
  assert merged_bar(IntervalFifteenMinute)
    == IbSourceBarFifteenMinute(
      time: merged_time(),
      open: 10.0,
      high: 12.0,
      low: 9.0,
      close: 11.0,
      volume: 300,
      wap: 10.7,
      count: 2,
    )
}

pub fn thirty_minute_period_test() {
  assert merged_bar(IntervalThirtyMinute)
    == IbSourceBarThirtyMinute(
      time: merged_time(),
      open: 10.0,
      high: 12.0,
      low: 9.0,
      close: 11.0,
      volume: 300,
      wap: 10.7,
      count: 2,
    )
}

pub fn one_hour_period_test() {
  assert merged_bar(IntervalOneHour)
    == IbSourceBarOneHour(
      time: merged_time(),
      open: 10.0,
      high: 12.0,
      low: 9.0,
      close: 11.0,
      volume: 300,
      wap: 10.7,
      count: 2,
    )
}

pub fn four_hour_period_test() {
  assert merged_bar(IntervalFourHour)
    == IbSourceBarFourHour(
      time: merged_time(),
      open: 10.0,
      high: 12.0,
      low: 9.0,
      close: 11.0,
      volume: 300,
      wap: 10.7,
      count: 2,
    )
}

/// The boundary closes the period AND starts the next one (22-14b contract):
/// the grown bar is emitted whole and the arriving boundary bar becomes the
/// new `growing` bucket (it is the next period's first 5s bar, not discarded).
pub fn the_period_closes_on_its_boundary_test() {
  let #(_, growing) =
    sourcebar.accumulate(None, arriving_bar(ts0), IntervalOneHour)
  let assert Some(first) = growing
  let #(_, growing) =
    sourcebar.accumulate(Some(first), arriving_bar(ts0 + 5), IntervalOneHour)
  let assert Some(grown) = growing
  // ts0 + 3600 is the next whole hour — the boundary of a one-hour period.
  let #(closed, growing) =
    sourcebar.accumulate(Some(grown), arriving_bar(ts0 + 3600), IntervalOneHour)
  assert closed == Some(grown)
  assert growing
    == Some(IbSourceBarOneHour(
      time: timestamp.from_unix_seconds(ts0 + 3600),
      open: 10.5,
      high: 12.0,
      low: 10.0,
      close: 11.0,
      volume: 200,
      wap: 10.7,
      count: 2,
    ))
}

/// The one-minute grid: the five-second feed closes a one-minute period on
/// the MINUTE boundary — NOT on every arrival (R27 / R29). The minute bar
/// closes on the `ts0 + 60` arrival, which itself opens the next 1m bucket.
pub fn the_one_minute_period_closes_on_the_minute_test() {
  let #(_, growing) =
    sourcebar.accumulate(None, arriving_bar(ts0), IntervalOneMinute)
  let assert Some(first) = growing
  let #(_, growing) =
    sourcebar.accumulate(Some(first), arriving_bar(ts0 + 5), IntervalOneMinute)
  let assert Some(grown) = growing
  let #(closed, growing) =
    sourcebar.accumulate(Some(grown), arriving_bar(ts0 + 60), IntervalOneMinute)
  assert closed == Some(grown)
  assert growing
    == Some(IbSourceBarOneMinute(
      time: timestamp.from_unix_seconds(ts0 + 60),
      open: 10.5,
      high: 12.0,
      low: 10.0,
      close: 11.0,
      volume: 200,
      wap: 10.7,
      count: 2,
    ))
}

/// Five-second bar at `offset` seconds from `ts0` (`offset` a multiple of 5).
/// `ts0 = 1_499_040_000` verified by `date -u` as 2017-07-03 00:00:00 UTC (Mon).
fn bar_at_offset(offset: Int) -> IbSourceBar {
  let k = offset / 5
  let o = 100.0 +. int.to_float(k)
  IbSourceBarFiveSecond(
    time: timestamp.from_unix_seconds(ts0 + offset),
    open: o,
    high: o +. 1.0,
    low: o -. 1.0,
    close: o +. 0.5,
    volume: 10 + k,
    wap: o,
    count: 1,
  )
}

/// 22-14b card ③: a full 1m period is TWELVE five-second bars (`:00`..`:55`).
/// The 13th bar at `ts0 + 60` is the FIRST bar of the NEXT minute bucket:
/// it must both close the previous bucket AND open the next growing bucket
/// — never dropped (`growing = None`) and never double-counted.
pub fn accumulate_one_minute_twelve_bars_keeps_boundary_root_test() {
  let twelve_offsets = [0, 5, 10, 15, 20, 25, 30, 35, 40, 45, 50, 55]
  assert list.length(twelve_offsets) == 12
  let #(emitted_early, growing_before) =
    list.fold(twelve_offsets, #([], None), fn(state, offset) {
      let #(emits, g) = state
      let #(closed, next_g) =
        sourcebar.accumulate(g, bar_at_offset(offset), IntervalOneMinute)
      let emits2 = case closed {
        Some(done) -> [done, ..emits]
        None -> emits
      }
      #(emits2, next_g)
    })
  assert emitted_early == [] as "no 1m bar closes before the next minute starts"

  let boundary_bar =
    IbSourceBarFiveSecond(
      time: timestamp.from_unix_seconds(ts0 + 60),
      open: 200.0,
      high: 205.0,
      low: 199.0,
      close: 203.0,
      volume: 50,
      wap: 200.0,
      count: 1,
    )
  let #(closed, next_growing) =
    sourcebar.accumulate(growing_before, boundary_bar, IntervalOneMinute)
  assert closed
    == Some(IbSourceBarOneMinute(
      time: timestamp.from_unix_seconds(ts0),
      open: 100.0,
      high: 112.0,
      low: 99.0,
      close: 111.5,
      volume: 186,
      wap: 111.0,
      count: 1,
    ))
  assert next_growing
    == Some(IbSourceBarOneMinute(
      time: timestamp.from_unix_seconds(ts0 + 60),
      open: 200.0,
      high: 205.0,
      low: 199.0,
      close: 203.0,
      volume: 50,
      wap: 200.0,
      count: 1,
    ))

  // Next 5s bar at :05 merges into the new bucket whose open is still 200.0.
  let next_arrival =
    IbSourceBarFiveSecond(
      time: timestamp.from_unix_seconds(ts0 + 65),
      open: 210.0,
      high: 212.0,
      low: 208.0,
      close: 211.0,
      volume: 20,
      wap: 210.0,
      count: 3,
    )
  let #(_, grown_next) =
    sourcebar.accumulate(next_growing, next_arrival, IntervalOneMinute)
  assert grown_next
    == Some(IbSourceBarOneMinute(
      time: timestamp.from_unix_seconds(ts0 + 60),
      open: 200.0,
      high: 212.0,
      low: 199.0,
      close: 211.0,
      volume: 70,
      wap: 210.0,
      count: 3,
    ))

  // The emitted closed 1m IB bar converts at provider exit and passes gate.
  let assert Some(done_ib) = closed
  let assert Ok(std_bar) = sourcebar.to_sourcebar(done_ib)
  assert std_bar.closed == None
  assert timeframe.sourcebar_gate(std_bar) == Ok(std_bar)
}

/// 22-14b card ③: Day must NOT close on every arriving 5s bar (the bare
/// `True` bug closed a Day on every 5s bar).
pub fn accumulate_day_does_not_close_on_every_five_second_bar_test() {
  let #(_, first_g) =
    sourcebar.accumulate(None, bar_at_offset(0), interval.IntervalOneDay)
  let #(closed, second_g) =
    sourcebar.accumulate(first_g, bar_at_offset(5), interval.IntervalOneDay)
  assert closed == None as "a 1m offset of 5s cannot close a 1d period"
  let assert Some(g) = second_g
  assert g.open == 100.0
  assert g.volume == 21
}

/// 22-14b: `interval.sourcebar_closed` states its contract on the UTC
/// unix-second grid — Day at UTC midnight, Week on Monday 00:00 UTC, Month
/// on the 1st at 00:00 UTC (exact Gregorian month lengths incl. leap Feb).
/// Epochs verified via `date -u`.
pub fn sourcebar_closed_day_week_month_utc_grid_test() {
  // Day (2017-06-19 00:00 UTC = 1_497_830_400, Monday).
  assert interval.sourcebar_closed(
    interval.IntervalOneDay,
    timestamp.from_unix_seconds(1_497_830_400),
  )
  assert !interval.sourcebar_closed(
    interval.IntervalOneDay,
    timestamp.from_unix_seconds(1_497_834_000),
  )
  assert !interval.sourcebar_closed(
    interval.IntervalOneDay,
    timestamp.from_unix_seconds(1_497_916_799),
  )

  // Week (Mon 2017-06-19 boundary, Sun 2017-06-25 not, Mon 2017-06-26 is).
  assert interval.sourcebar_closed(
    interval.IntervalOneWeek,
    timestamp.from_unix_seconds(1_497_830_400),
  )
  assert !interval.sourcebar_closed(
    interval.IntervalOneWeek,
    timestamp.from_unix_seconds(1_498_348_800),
  )
  assert interval.sourcebar_closed(
    interval.IntervalOneWeek,
    timestamp.from_unix_seconds(1_498_435_200),
  )

  // Month (2017-06-01 is, 2017-06-02 not, 2017-05-31 23:59:59 not; leap year
  // 2016-02-29 not, 2016-03-01 is).
  assert interval.sourcebar_closed(
    interval.IntervalOneMonth,
    timestamp.from_unix_seconds(1_496_275_200),
  )
  assert !interval.sourcebar_closed(
    interval.IntervalOneMonth,
    timestamp.from_unix_seconds(1_496_361_600),
  )
  assert !interval.sourcebar_closed(
    interval.IntervalOneMonth,
    timestamp.from_unix_seconds(1_496_275_199),
  )
  assert !interval.sourcebar_closed(
    interval.IntervalOneMonth,
    timestamp.from_unix_seconds(1_456_704_000),
  )
  assert interval.sourcebar_closed(
    interval.IntervalOneMonth,
    timestamp.from_unix_seconds(1_456_790_400),
  )
}
