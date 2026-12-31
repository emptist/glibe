//// RED — the moving averages: the bar in, the finished bar out.
////
//// Owner 2026-12-25 (verbatim): *"参数设计应该使用完整 type records，不应该拆成数字，
//// 如果为了抽象出一种方法而搞数字游戏，那不如不要抽象"*.
//// The abstraction DOES have two users — the five SMA series and KDJ's M — so it
//// stays; what goes is the NUMBER GAME: the recurrence takes the RECORDS
//// themselves, so no caller has to take the bar apart to feed it.
////
//// What this file pins:
////   * the entrance takes RECORDS (the bar, the previous bar, the settled bars,
////     the settings) and hands back the FINISHED bar;
////   * the series is chosen by the config's enum, and each series writes ITS OWN
////     field — no name→field translation layer (owner 2026-12-12: *"我不可能说
////     sma_of, set_sma_of 这种烂名字"*);
////   * the previous bar is really READ (owner 2026-12-11, R94 §1.1);
////   * the hand-computed means, which are an INDEPENDENT check on the
////     recurrence.
////
//// The hand-computed means (10 / 15 / 25) are computed by hand here — an
//// INDEPENDENT check on the recurrence:
////   window = 2, closes 10 → 20 → 30
////     bar 1: nothing settled → the mean is the bar itself            ⇒ 10
////     bar 2: one held, none left → (1·10 + 20) / 2                   ⇒ 15
////     bar 3: full window → (2·15 + 30 − 10) / 2                      ⇒ 25

import gleam/dict
import gleam/option.{type Option, None, Some}
import gleam/time/timestamp
import gleeunit
import glibe/api/sourcebar.{SourceBarOneMinute}
import glibe/config.{
  type SmaWindowSettings, MovingAverageTiny, SmaWindowSettings,
}
import glibe/databar.{type DataBar, DataBar}
import glibe/sma

pub fn main() {
  gleeunit.main()
}

/// A bar built by the PRODUCTION constructor (`sourcebar.to_databar`).
fn a_bar(idx: Int, close: Float) -> DataBar {
  let qualified =
    SourceBarOneMinute(
      timestamp: timestamp.from_unix_seconds(1_499_040_000 + idx),
      open: close,
      high: close,
      low: close,
      close: close,
      volume: 0,
      closed: None,
    )
  sourcebar.to_databar(qualified, idx)
}

/// The indicator numbers with the TINY window at 2 (so the means are
/// hand-computable) — ONE field changed, not eleven copied.
fn tiny_window_of_two() -> SmaWindowSettings {
  SmaWindowSettings(series: MovingAverageTiny, window_size: 2)
}

/// The three means, hand-computed: 10, then 15, then 25.
pub fn the_hand_computed_means_land_on_the_bar_test() {
  let settings = tiny_window_of_two()

  let first = sma.sma_series(a_bar(0, 10.0), None, dict.new(), settings)
  assert first.sma_tiny == 10.0 as "nothing settled: the mean is the bar itself"

  let second =
    sma.sma_series(
      a_bar(1, 20.0),
      Some(first),
      dict.from_list([#(0, first)]),
      settings,
    )
  assert second.sma_tiny == 15.0 as "one bar held, none left: (1·10 + 20) / 2"

  let third =
    sma.sma_series(
      a_bar(2, 30.0),
      Some(second),
      dict.from_list([#(0, first), #(1, second)]),
      settings,
    )
  assert third.sma_tiny == 25.0
    as "full window: the bar that left is subtracted, (2·15 + 30 − 10) / 2"
}

/// Each series writes ITS OWN field and leaves the others alone.
pub fn each_series_writes_its_own_field_test() {
  let settings = tiny_window_of_two()
  let bar = a_bar(0, 10.0)

  let tiny = sma.sma_series(bar, None, dict.new(), settings)
  assert tiny.sma_tiny == 10.0
  assert tiny.sma_small == 0.0
  assert tiny.sma_medium == 0.0
  assert tiny.sma_large == 0.0
  assert tiny.sma_huge == 0.0
}

/// The PREVIOUS bar is really read: handing in a different one changes the
/// mean (owner 2026-12-11, R94 §1.1 — the previous bar is an ARGUMENT, not a
/// lookup).
pub fn the_previous_bar_is_handed_in_test() {
  let settings = tiny_window_of_two()
  let previous = DataBar(..a_bar(0, 10.0), sma_tiny: 100.0)

  let computed =
    sma.sma_series(
      a_bar(1, 20.0),
      Some(previous),
      dict.from_list([#(0, previous)]),
      settings,
    )
  assert computed.sma_tiny == 60.0
    as "(1·100 + 20) / 2 — the previous bar's carried mean is what continues"
}

/// The SHAPE, at the type level: the entrance takes records and hands back a
/// bar — not a Float.
pub fn the_series_is_computed_by_one_entrance_test() {
  let _series: fn(
    DataBar,
    Option(DataBar),
    dict.Dict(Int, DataBar),
    SmaWindowSettings,
  ) -> DataBar = sma.sma_series
  Nil
}

/// R110 (owner 2026-12-29, verbatim): *"and when you need the previous databar
/// indicators when the next working_databar is working, you just use
/// archived_databar to get it with 0 cost."*
///
/// When `archived_databar` is `None`, the previous bar IS absent — a record at
/// `idx - 1` sitting in `databar_dict` must NOT be read in its place.
pub fn previous_bar_comes_from_archived_databar_not_from_dict_test() {
  let settings = SmaWindowSettings(..tiny_window_of_two(), window_size: 5)
  // working idx = 3 ⇒ held = 3 < window = 5; no leaving bar at idx - window.
  let working = a_bar(3, 100.0)
  // Dict holds an idx - 1 = 2 bar with close 20.0 — a trap: reading it would
  // give (3 * 20 + 100) / 4 = 40.0. With no previous bar the mean is the
  // bar's own value (100.0).
  let out =
    sma.sma_series(
      working,
      None,
      dict.from_list([#(2, a_bar(2, 20.0))]),
      settings,
    )
  assert out.sma_tiny == 100.0
    as "archived_databar is None: no previous bar exists"
}

/// `sma_mean` shape: 1 record in (`SmaMeanInput`), 1 Float out — no closures.
pub fn sma_mean_type_shape_test() {
  let _mean: fn(sma.SmaMeanInput) -> Float = sma.sma_mean
  Nil
}

/// `previous_mean = None` always yields `arriving`, even with a large `held`
/// and a non-matching `leaving` value on the dict.
pub fn sma_mean_no_previous_mean_is_arriving_test() {
  assert sma.sma_mean(sma.SmaMeanInput(
      window_size: 2,
      held: 50,
      previous_mean: None,
      arriving: 42.0,
      leaving: Some(999.0),
    ))
    == 42.0
}

/// Warm-up: `held = 1 < window = 2`, `prev = 10`, `arriving = 20` ⇒ 15.0.
pub fn sma_mean_warm_up_branch_test() {
  assert sma.sma_mean(sma.SmaMeanInput(
      window_size: 2,
      held: 1,
      previous_mean: Some(10.0),
      arriving: 20.0,
      leaving: None,
    ))
    == 15.0
}

/// Full window: `(2*15 + 30 - 10) / 2 = 25.0` — the leaving close is subtracted.
pub fn sma_mean_full_window_subtracts_leaving_test() {
  assert sma.sma_mean(sma.SmaMeanInput(
      window_size: 2,
      held: 2,
      previous_mean: Some(15.0),
      arriving: 30.0,
      leaving: Some(10.0),
    ))
    == 25.0
}

/// Full window with `leaving = None` falls back to `previous_mean`, identical
/// to the old `sma` body: `(2*15 + 30 - 15) / 2 = 22.5` (migration locked).
pub fn sma_mean_full_window_missing_leaving_falls_back_test() {
  assert sma.sma_mean(sma.SmaMeanInput(
      window_size: 2,
      held: 2,
      previous_mean: Some(15.0),
      arriving: 30.0,
      leaving: None,
    ))
    == 22.5
}
