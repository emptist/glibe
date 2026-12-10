//// GDLTDD RED — the `calc_sma_tiny` layering pilot (owner 2026-12-08):
////   * `calc_xxx(Timeframe, args)` is defined in timeframe.gleam, one pipe step.
////   * it calls a pure fn in its OWN module passing only the parameters the
////     computation actually needs — the pure fn does not know Timeframe,
////     working_databar, DataBar or Dict.
////   * the update is done on the timeframe side, after the result is obtained.
////
//// This test pins THREE promises before any body exists:
////   1. the pure fn's signature is raw values in, one Float out;
////   2. the calc step's signature is fn(Timeframe, Int) -> Timeframe;
////   3. the new layered form produces EXACTLY the sma_tiny the old
////      `sma.sma_series` produced, across all three O(1) warm-up/full/no-prev
////      branches. Sameness of result is the whole point — this pilot is a
////      LAYERING correction, not a performance change.
////
//// The three arithmetic branches are hand-computable with window = 2:
////   no previous  -> mean = arriving;
////   warm-up      -> mean = (held * prev_mean + arriving) / (held + 1);
////   full window  -> mean = (size * prev_mean + arriving - leaving) / size.

import fixture
import gleam/dict
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/time/timestamp
import gleeunit
import glibe/config
import glibe/databar.{type DataBar, DataBar}
import glibe/sma
import glibe/timeframe
import glibe/trading/signal

pub fn main() {
  gleeunit.main()
}

/// Promise 1: the pure computation takes only the raw values the O(1) SMA
/// recurrence needs, and returns one Float. No DataBar / Dict / Timeframe in
/// the signature — the compiler enforces this binding.
pub fn sma_tiny_value_signature_test() {
  let _pure: fn(Float, Option(Float), Int, Option(Float), Int) -> Float =
    sma.sma_value
  Nil
}

/// Promise 2: the calc step lives in timeframe, takes the window as its one
/// extra pipe argument, and returns a Timeframe.
pub fn calc_sma_tiny_shape_test() {
  let _step: fn(timeframe.Timeframe, Int) -> timeframe.Timeframe =
    timeframe.calc_sma_tiny
  Nil
}

/// A bar with a chosen idx / close / carried sma_tiny; every other field is
/// neutral so each test states only what it relies on.
fn bar(idx: Int, close: Float, sma_tiny: Float) -> DataBar {
  DataBar(
    idx: idx,
    timestamp: timestamp.from_unix_seconds(1_499_040_000 + idx),
    open: close,
    high: close,
    low: close,
    close: close,
    volume: 0,
    signal: signal.SignalNoSignal,
    sma_tiny: sma_tiny,
    sma_small: 0.0,
    sma_medium: 0.0,
    sma_large: 0.0,
    sma_huge: 0.0,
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

/// The old computation, for the on-the-fly comparison. Its tiny window is the
/// only field the comparison reads; the rest are neutral.
fn tiny_numbers(window: Int) -> config.IndicatorNumbers {
  config.IndicatorNumbers(
    sma_tiny_window_size: window,
    sma_small_window_size: 70,
    sma_medium_window_size: 2,
    sma_large_window_size: 252,
    sma_huge_window_size: 504,
    kdj_window_size: 7,
    kdj_k_period: 3,
    kdj_d_period: 2,
    kdj_m_period: 10,
    bb_multiplier: 1.99,
    sma_for_bbm: config.SmaMedium,
  )
}

fn assert_layered_matches_old(
  working: DataBar,
  settled: List(DataBar),
  window: Int,
) {
  let settled_dict =
    dict.from_list(list.map(settled, fn(databar) { #(databar.idx, databar) }))
  // Owner 2026-12-11 (R94 §1.1): the previous bar is handed IN to the
  // indicator, not looked up inside it. It is the bar at `working.idx - 1` —
  // found by idx, NOT by the list head (this list is idx-ascending, so the
  // head is the OLDEST bar).
  let previous = case dict.get(settled_dict, working.idx - 1) {
    Ok(bar) -> Some(bar)
    Error(_) -> None
  }
  let expected =
    sma.sma_series(
      working,
      previous,
      dict.size(settled_dict),
      settled_dict,
      tiny_numbers(window),
      config.SmaTiny,
    ).sma_tiny
  let timeframe = fixture.timeframe_with(Some(working), settled)
  let updated = timeframe.calc_sma_tiny(timeframe, window)
  let assert Some(new_bar) = updated.working_databar
  assert new_bar.sma_tiny == expected
    as "layered calc_sma_tiny must produce exactly the old sma_series result"
  Nil
}

/// Branch 1: nothing settled — the mean is the arriving close itself.
pub fn calc_sma_tiny_no_previous_test() {
  assert_layered_matches_old(bar(0, 10.0, 0.0), [], 2)
}

/// Branch 2: warm-up — fewer settled bars than the window, no leaving value.
pub fn calc_sma_tiny_warm_up_test() {
  assert_layered_matches_old(bar(1, 20.0, 0.0), [bar(0, 10.0, 10.0)], 2)
}

/// Branch 3: full window — add arriving, subtract the bar that left.
pub fn calc_sma_tiny_full_window_test() {
  assert_layered_matches_old(
    bar(2, 30.0, 0.0),
    [bar(0, 10.0, 10.0), bar(1, 20.0, 15.0)],
    2,
  )
}
