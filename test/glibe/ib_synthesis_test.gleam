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

/// The boundary closes the period: the grown bar is emitted whole and the
/// growing value goes back to None.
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
  assert growing == None
}

/// The one-minute grid: the five-second feed closes a one-minute period on
/// the MINUTE boundary — NOT on every arrival (R27 / R29). The old `True`
/// made every five-second bar close a one-minute bar, so the synthesis
/// produced twelve one-minute bars a minute.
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
  assert growing == None
}
