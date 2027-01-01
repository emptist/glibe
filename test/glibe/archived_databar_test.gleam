//// GDLTDD RED — `Timeframe.archived_databar` (owner 2026-12-09 逐字, R93 §3).
////
//// owner verbatim: *"working_databar_archived, 将asign 一个 archived_databar to hold
//// the past working_databar,新bar到来时就方便获得idx，也能方便某些技术指标计算以及
//// 策略分析。"*
////
//// This test pins THREE promises before the field exists:
////   (a) ARCHIVING HOLDS — after `working_databar_archived(..)`, `archived_databar`
////       IS the bar just archived (its idx is that bar's own idx);
////   (b) THE PREVIOUS BAR IS DIRECTLY AVAILABLE — when the next bar arrives,
////       `archived_databar` is exactly the `idx - 1` bar, WITHOUT consulting
////       `databar_dict` — and it is the SAME bar the dict holds (the two agree);
////   (c) EMPTY IS NONE — before anything is archived, `archived_databar` is
////       `None`; never a fabricated zero-valued bar (R46: no invented neutral
////       pretending to be history).
////
//// Plus one boundary: archiving twice in a row leaves the LAST archived bar
//// there (not an accumulation).
////
//// The field does not exist yet — this file does not compile. That IS the RED.

import fixture
import gleam/dict
import gleam/option.{None, Some}
import gleam/time/timestamp
import gleeunit
import glibe/action
import glibe/databar.{type DataBar, DataBar}
import glibe/timeframe

pub fn main() {
  gleeunit.main()
}

/// A bar with chosen idx / close / high / low and chosen carried SMA. Every
/// other field is neutral, so each test states only the values it relies on.
fn databar_at(
  idx: Int,
  close: Float,
  high: Float,
  low: Float,
  sma: Float,
) -> DataBar {
  DataBar(
    idx: idx,
    timestamp: timestamp.from_unix_seconds(1_499_040_000 + idx),
    open: close,
    high: high,
    low: low,
    close: close,
    volume: 0,
    action: action.Watch,
    sma_tiny: sma,
    sma_small: sma,
    sma_medium: sma,
    sma_large: sma,
    sma_huge: sma,
    bb_m: 0.0,
    bb_u3: 0.0,
    bb_l3: 0.0,
    bb_u2: 0.0,
    bb_u1: 0.0,
    bb_l1: 0.0,
    bb_l2: 0.0,
    sigma_n: 0,
    sigma_mean: 0.0,
    sigma_m2: 0.0,
    k: 0.0,
    d: 0.0,
    j: 0.0,
    rsv: 0.0,
    m: 0.0,
    kdj_h: 0.0,
    kdj_h_idx: 0,
    kdj_l: 0.0,
    kdj_l_idx: 0,
    yin_leaf_cma: 0.0,
    yang_leaf_cma: 0.0,
  )
}

/// A Timeframe carrying `working_databar` and the already-settled bars.
fn with_working(
  working_databar: DataBar,
  settled: List(DataBar),
) -> timeframe.Timeframe {
  fixture.timeframe_with(Some(working_databar), settled)
}

/// Promise (c): before anything is archived, `archived_databar` is `None`.
/// Not a fabricated bar — R46 forbids inventing a neutral value that pretends
/// to be history.
pub fn empty_timeframe_has_no_archived_databar_test() {
  let timeframe = fixture.timeframe_with(None, [])
  assert timeframe.archived_databar == None
}

/// Promise (a): archiving HOLDS the bar just archived. `working_databar_archived(..)`
/// is the only writer.
pub fn archiving_holds_the_archived_bar_test() {
  let bar = databar_at(0, 10.0, 12.0, 9.0, 10.0)
  let timeframe = with_working(bar, [])
  let after_archiving =
    timeframe.working_databar_archived(timeframe, ignore_emit)

  let assert Some(archived_bar) = after_archiving.archived_databar
  assert archived_bar.idx == 0
  assert archived_bar.close == 10.0
  assert archived_bar.high == 12.0
  assert archived_bar.low == 9.0
}

/// Promise (b): when the NEXT bar arrives, `archived_databar` IS the previous
/// bar — obtainable without touching `databar_dict`, and identical to what the
/// dict holds. This is the whole point of owner 2026-12-09: the previous bar
/// is at hand, so its idx and its already-computed values (the SMA series the
/// indicators need) cost nothing extra to read.
pub fn previous_bar_is_directly_available_test() {
  let first = databar_at(0, 10.0, 12.0, 9.0, 10.0)
  let second = databar_at(1, 11.0, 13.0, 10.5, 10.5)
  let timeframe = with_working(second, [first])
  let after_archiving =
    timeframe.working_databar_archived(timeframe, ignore_emit)

  // The previous bar, read from the field — no dict lookup in this test.
  let assert Some(previous_bar) = after_archiving.archived_databar
  assert previous_bar.idx == 1
  assert previous_bar.close == 11.0

  // It is the SAME bar the dict holds: the field is a convenience reference,
  // `databar_dict` stays the one carrier of history (R93 §3).
  let assert Ok(in_dict) = dict.get(after_archiving.databar_dict, 1)
  assert in_dict.close == previous_bar.close
  assert in_dict.sma_tiny == previous_bar.sma_tiny
}

/// Boundary: archiving twice leaves the LAST archived bar, not an accumulation.
pub fn archiving_twice_keeps_the_last_bar_test() {
  let first = databar_at(0, 10.0, 12.0, 9.0, 10.0)
  let second = databar_at(1, 11.0, 13.0, 10.5, 10.5)

  let _after_archiving_first_bar =
    timeframe.working_databar_archived(with_working(first, []), ignore_emit)
  let after_archiving_second_bar =
    timeframe.working_databar_archived(
      with_working(second, [first]),
      ignore_emit,
    )

  let assert Some(archived_bar) = after_archiving_second_bar.archived_databar
  assert archived_bar.idx == 1
  assert archived_bar.close == 11.0
}

fn ignore_emit(t: timeframe.Timeframe) -> Nil {
  let _ = t
  Nil
}
