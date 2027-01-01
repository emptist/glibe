//// RED tests for `.planning/phases/17-assignment-fixes/17-01-PLAN.md`.
////
//// Owner's working-tree annotations (verbatim, 2026-12-07):
//// *"this function should not accept this IntervalSettings argument"*;
//// *"this timeframe has sourcebar_list so it knows what the interval is. So it
//// just needs to pass the interval information, or generate the settings here,
//// however, what are in this settings? if more than anyone would use, then why
//// send this big thing to each one?"*
////
//// These pin the new shape BEFORE any body changes: `databar_processing(..)` takes
//// only the Timeframe; the interval is read from `sourcebar_list`'s closed
//// variant; `indicator` gets only the indicator numbers, `leaves(..)`/`branches(..)`
//// get only the branch count. R56: written and run RED before GREEN.

import fixture
import gleam/dict
import gleam/option
import gleam/time/timestamp
import gleeunit
import glibe/action
import glibe/api/interval
import glibe/api/sourcebar
import glibe/config
import glibe/databar.{type DataBar, DataBar}
import glibe/timeframe

pub fn main() {
  gleeunit.main()
}

/// The big 12-field bag is gone from the pipe head; each step receives only
/// the values its own body reads. A drift to the old bag fails to compile here.
pub fn settings_ownership_shape_test() {
  let _line: fn(timeframe.Timeframe) -> timeframe.Timeframe =
    timeframe.databar_processing
  let _sma_step: fn(timeframe.Timeframe, config.SmaWindowSettings) ->
    timeframe.Timeframe = timeframe.calc_sma_series
  let _bb: fn(timeframe.Timeframe, config.BollingerSettings) ->
    timeframe.Timeframe = timeframe.calc_bb
  let _kdj: fn(timeframe.Timeframe, config.KdjSettings) -> timeframe.Timeframe =
    timeframe.calc_kdj
  let _branch_steps: List(
    fn(timeframe.Timeframe, config.BranchSettings) -> timeframe.Timeframe,
  ) = [timeframe.leaves, timeframe.branches]
  Nil
}

/// A closed Interval maps TOTALly to one interval's slices. No Result, no
/// default-on-miss: the closed set says which nine answers exist.
pub fn settings_for_interval_is_total_test() {
  let one_hour = config.settings_for(interval.IntervalOneHour)
  assert one_hour.bollinger.sma_for_bbm == config.MovingAverageMedium
  assert one_hour.branch.branch_exit_leaf_size == 40
  let one_week = config.settings_for(interval.IntervalOneWeek)
  assert one_week.bollinger.sma_for_bbm == config.MovingAverageSmall
  assert one_week.branch.branch_exit_leaf_size == 8
  Nil
}

fn bar_at(idx: Int, close: Float) -> DataBar {
  DataBar(
    idx: idx,
    timestamp: timestamp.from_unix_seconds(1_499_040_000 + idx),
    open: close,
    high: close,
    low: close,
    close: close,
    volume: 0,
    action: action.Watch,
    sma_tiny: 20.0,
    sma_small: 20.0,
    sma_medium: 20.0,
    sma_large: 20.0,
    sma_huge: 20.0,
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

/// The caller hands NO settings. One 1h SourceBar at the head of
/// `sourcebar_list` is the interval's only source; the same pipe driven by a
/// 1w bar must read 1w numbers instead. Here the observable difference is the
/// SMA warm-up: with one settled bar (mean 20) and arriving close 30, the
/// 1h/1w window sizes both warm up to 25, so the test also pins that the whole
/// line still archives the working bar at its own idx.
pub fn processing_reads_interval_from_sourcebar_list_test() {
  let qualified =
    sourcebar.SourceBarOneHour(
      timestamp: timestamp.from_unix_seconds(1_499_040_001),
      open: 30.0,
      high: 30.0,
      low: 30.0,
      close: 30.0,
      volume: 1,
      closed: option.None,
    )
  let working_databar = bar_at(1, 30.0)
  let tf =
    timeframe.Timeframe(
      ..fixture.timeframe_with(option.Some(working_databar), [bar_at(0, 20.0)]),
      sourcebar_list: [qualified],
    )
  // Owner 2026-12-11 (R95): archiving is the LAST step of the OUTER pipe,
  // not inside `databar_processing(..)` — so the test spells the two steps out.
  let out =
    timeframe.working_databar_archived(
      timeframe.databar_processing(tf),
      ignore_emit,
    )
  let assert Ok(archived_databar) =
    dict.get(out.databar_dict, working_databar.idx)
  assert archived_databar.sma_medium == 25.0
    as "the interval came from sourcebar_list, not from a caller's bag"
  Nil
}

fn ignore_emit(t: timeframe.Timeframe) -> Nil {
  let _ = t
  Nil
}
