//// RED (batch 2 of R101) — the KDJ's ONE entrance.
////
//// Owner 2026-12-15: *"本来极其简单的计算，弄得非常绕，弄了n个helper function
//// 还没计算出来"* — ONE entrance now: it takes the bar, the previous bar and
//// the settled bars, and hands back the finished bar.
////
//// glib's shape is one function: `kdj(working, databar_list, settings) -> DataBar`
//// (`glib/src/glib/kdj.gleam:15-72`) — it takes the bar and the history, and it
//// hands back the finished bar. glibe changes only the CARRIER (list → dict,
//// and the previous bar handed in as `archived_databar`).
////
//// This file is the CHARACTERISATION that makes the collapse safe: every
//// assertion goes through `kdj.kdj_stream` — the one entrance that must
//// survive — and the numbers are hand-checkable.

import fixture
import gleam/dict
import gleam/float
import gleam/option.{None, Some}
import gleam/time/timestamp
import gleeunit
import glibe/api/sourcebar
import glibe/config.{type IndicatorNumbers, SmaMedium}
import glibe/databar.{type DataBar, DataBar}
import glibe/kdj

pub fn main() {
  gleeunit.main()
}

/// A bar built by the PRODUCTION constructor (`sourcebar.to_databar`) and
/// updated field by field — no test file spells out the whole record again.
fn a_bar(
  idx: Int,
  open: Float,
  high: Float,
  low: Float,
  close: Float,
) -> DataBar {
  let qualified =
    sourcebar.SourceBarOneMinute(
      timestamp: timestamp.from_unix_seconds(1_499_040_000 + idx),
      open: open,
      high: high,
      low: low,
      close: close,
      volume: 0,
      closed: None,
    )
  sourcebar.to_databar(qualified, idx)
}

/// The indicator numbers — the eleven fields live in `test/fixture.gleam`, the
/// one place that list lives (owner 2026-12-12: the duplication in the test
/// tree is a real defect).
fn indicator_numbers() -> IndicatorNumbers {
  fixture.indicator_numbers_with_centre(SmaMedium)
}

/// A flat window — the bar in hand is its own whole window (there is no
/// archived bar), and its high IS its low, so the quotient is undefined and
/// the RSV takes the conventional neutral 50 (idib's defined value).
///
/// With no previous bar, K and D are seeded at 50, so K stays 50, D stays 50
/// and J = 3·50 − 2·50 = 50.
pub fn a_flat_window_gives_the_neutral_fifty_test() {
  let computed_databar =
    kdj.kdj_stream(
      a_bar(0, 10.0, 10.0, 10.0, 10.0),
      None,
      dict.new(),
      indicator_numbers(),
    )
  assert computed_databar.rsv == 50.0
  assert computed_databar.k == 50.0
  assert computed_databar.d == 50.0
  assert computed_databar.j == 50.0
}

/// A window that is very nearly flat but NOT flat: the quotient IS defined, so
/// the formula stands. Under the old `0.0001` threshold this came out as 50.0
/// too — that was the defect.
///
/// The numbers are ordinary decimal ones and the comparison is the one the
/// official docs point at: `gleam/float` says *"To handle Floating Point
/// Imprecision you may use loosely_compare instead"*. On the Erlang target the
/// arithmetic is IEEE 754 double precision, so `0.0000125 / 0.00005` is
/// 0.2500000000088818 (each operand is rounded, then the quotient is rounded
/// again) — that is the exact answer, not a defect, and the test says so
/// rather than picking numbers that happen to divide exactly.
pub fn a_nearly_flat_window_still_divides_test() {
  let computed_databar =
    kdj.kdj_stream(
      a_bar(0, 10.0, 10.00005, 10.0, 10.0000125),
      None,
      dict.new(),
      indicator_numbers(),
    )
  assert float.loosely_equals(computed_databar.rsv, 25.0, 0.0001)
}

/// The ordinary case: (11 − 9) / (12 − 9) · 100 = 66.666…
///
/// K = (1 − α)·50 + α·RSV with α = 1/3 ⇒ 55.555…
/// D = (1 − α)·50 + α·K            ⇒ 51.851…
/// J = 3·K − 2·D                    ⇒ 62.962…
pub fn the_oscillator_follows_the_formula_test() {
  let computed_databar =
    kdj.kdj_stream(
      a_bar(0, 10.0, 12.0, 9.0, 11.0),
      None,
      dict.new(),
      indicator_numbers(),
    )
  assert float.loosely_equals(computed_databar.rsv, 66.66666666666667, 0.0001)
  assert float.loosely_equals(computed_databar.k, 55.55555555555556, 0.0001)
  assert float.loosely_equals(computed_databar.d, 51.851851851851855, 0.0001)
  assert float.loosely_equals(computed_databar.j, 62.96296296296297, 0.0001)
}

/// The previous bar is HANDED IN (owner 2026-12-11, R94 §1.1) — the archived
/// bar's K and D are what the recurrence continues from, so handing in a
/// different one must change the result. This is what proves the previous
/// bar is really read, not merely accepted.
pub fn the_archived_bar_carries_the_recurrence_test() {
  // The archived bar carries its OWN window's extremes — in production every
  // archived bar does, because the KDJ step wrote them. Without them the
  // cached extremes would be 0.0 and the window would be wrong; that is a state
  // production never produces.
  let archived_databar =
    DataBar(
      ..a_bar(0, 10.0, 12.0, 9.0, 11.0),
      k: 40.0,
      d: 30.0,
      kdj_h: 12.0,
      kdj_l: 9.0,
    )
  let computed_databar =
    kdj.kdj_stream(
      a_bar(1, 10.0, 12.0, 9.0, 11.0),
      Some(archived_databar),
      dict.new(),
      indicator_numbers(),
    )
  // RSV is unchanged (the window is this bar alone); K = (2/3)·40 + (1/3)·RSV
  // with RSV = 66.666… ⇒ 48.888…
  assert float.loosely_equals(computed_databar.k, 48.888888888888886, 0.0001)
  // D = (2/3)·30 + (1/3)·K ⇒ 36.296…
  assert float.loosely_equals(computed_databar.d, 36.29629629629629, 0.0001)
}

/// The window's extremes land on the bar: the cached highest / lowest and the
/// idx each was seen at.
pub fn the_window_extrema_land_on_the_bar_test() {
  let computed_databar =
    kdj.kdj_stream(
      a_bar(3, 10.0, 12.0, 9.0, 11.0),
      None,
      dict.new(),
      indicator_numbers(),
    )
  assert computed_databar.kdj_h == 12.0
  assert computed_databar.kdj_l == 9.0
  assert computed_databar.kdj_h_idx == 3
  assert computed_databar.kdj_l_idx == 3
}

/// 22-07: `KdjHelper` and `KdjWindow` replace the unnamed 4-tuple and the loose
/// window parameters — fields are addressed by name (R103 `Kdj ⇒ KdjHelper`,
/// R107 record instead of split parameters).
pub fn kdj_helper_and_window_record_shape_test() {
  let extrema =
    kdj.KdjHelper(kdj_h: 12.0, kdj_h_idx: 3, kdj_l: 8.0, kdj_l_idx: 4)
  assert extrema.kdj_h == 12.0
  assert extrema.kdj_h_idx == 3
  assert extrema.kdj_l == 8.0
  assert extrema.kdj_l_idx == 4

  let window =
    kdj.KdjWindow(
      databar_dict: dict.from_list([#(3, a_bar(3, 10.0, 12.0, 8.0, 11.0))]),
      start_idx: 3,
      end_idx: 3,
    )
  assert window.start_idx == 3
  assert window.end_idx == 3
  let assert Ok(found) = dict.get(window.databar_dict, 3)
  assert found.high == 12.0
}

/// Scenario A (size = 7, working idx = 7 ⇒ leaving idx = 0): cached extremes are
/// deliberately poisoned (`999.0`/`1.0` pointing at idx 0) so the ONLY way to get
/// the right answer is to rescan dict idx `1..6` plus the bar in hand — never read
/// the stale cache. Hand arithmetic:
/// window high = 25 (idx 3), low = 8 (idx 4); RSV = (14−8)/(25−8)·100 = 35.2941…;
/// alpha = 1/3, prev k = 60, prev d = 50 ⇒ K = 51.7647…, D = 50.5882…, J = 54.1176….
pub fn kdj_rescan_after_extreme_leaves_hand_calculated_test() {
  let bars =
    dict.from_list([
      #(1, a_bar(1, 17.0, 20.0, 15.0, 17.0)),
      #(2, a_bar(2, 15.0, 18.0, 12.0, 15.0)),
      #(3, a_bar(3, 20.0, 25.0, 14.0, 20.0)),
      #(4, a_bar(4, 14.0, 19.0, 8.0, 14.0)),
      #(5, a_bar(5, 15.0, 21.0, 10.0, 15.0)),
      #(6, a_bar(6, 17.0, 23.0, 11.0, 17.0)),
    ])
  let archived_databar =
    DataBar(
      ..a_bar(6, 17.0, 23.0, 11.0, 17.0),
      k: 60.0,
      d: 50.0,
      kdj_h: 999.0,
      kdj_h_idx: 0,
      kdj_l: 1.0,
      kdj_l_idx: 0,
    )
  let computed_databar =
    kdj.kdj_stream(
      a_bar(7, 14.0, 16.0, 12.0, 14.0),
      Some(archived_databar),
      bars,
      indicator_numbers(),
    )
  assert computed_databar.kdj_h == 25.0
  assert computed_databar.kdj_h_idx == 3
  assert computed_databar.kdj_l == 8.0
  assert computed_databar.kdj_l_idx == 4
  assert float.loosely_equals(
    computed_databar.rsv,
    35.294117647058826,
    0.000001,
  )
  assert float.loosely_equals(computed_databar.k, 51.764705882352942, 0.000001)
  assert float.loosely_equals(computed_databar.d, 50.588235294117638, 0.000001)
  assert float.loosely_equals(computed_databar.j, 54.117647058823565, 0.000001)
}

/// Scenario B: ONLY the cached HIGH idx equals the leaving idx (`kdj_l_idx = 5`
/// does not) — pins the left arm of `||`. The leaving bar idx = 0 is present in
/// the dict with `high = 100` / `low = 1`: folding it by mistake (window range
/// off by one) would immediately pull `kdj_h` to 100 and `kdj_l` to 1.
/// Expected window over idx `1..6` + bar 7 (`h 20, l 12, c 15`):
/// high = 23 at idx 6, low = 11 at idx 4, RSV = (15−11)/(23−11)·100 = 33.3333…
pub fn kdj_rescan_excludes_leaving_bar_test() {
  let bars =
    dict.from_list([
      #(0, a_bar(0, 50.0, 100.0, 1.0, 50.0)),
      #(1, a_bar(1, 17.0, 20.0, 15.0, 17.0)),
      #(2, a_bar(2, 15.0, 18.0, 13.0, 15.0)),
      #(3, a_bar(3, 18.0, 22.0, 14.0, 18.0)),
      #(4, a_bar(4, 14.0, 19.0, 11.0, 14.0)),
      #(5, a_bar(5, 16.0, 21.0, 12.0, 16.0)),
      #(6, a_bar(6, 19.0, 23.0, 13.0, 19.0)),
    ])
  let archived_databar =
    DataBar(
      ..a_bar(6, 19.0, 23.0, 13.0, 19.0),
      k: 30.0,
      d: 40.0,
      kdj_h: 100.0,
      kdj_h_idx: 0,
      kdj_l: 12.0,
      kdj_l_idx: 5,
    )
  let computed_databar =
    kdj.kdj_stream(
      a_bar(7, 14.0, 20.0, 12.0, 15.0),
      Some(archived_databar),
      bars,
      indicator_numbers(),
    )
  assert computed_databar.kdj_h == 23.0
  assert computed_databar.kdj_h_idx == 6
  assert computed_databar.kdj_l == 11.0
  assert computed_databar.kdj_l_idx == 4
  assert float.loosely_equals(computed_databar.rsv, 33.33333333333333, 0.000001)
  assert float.loosely_equals(computed_databar.k, 31.11111111111111, 0.000001)
  assert float.loosely_equals(computed_databar.d, 37.037037037037035, 0.000001)
}

/// Scenario C: ONLY the cached LOW idx equals the leaving idx (`kdj_l_idx = 0`,
/// `kdj_h_idx = 5`) — pins the right arm of `||` on its own. Equal highs at
/// idx 2 and idx 4 (`25.0`) and equal lows at idx 3 and idx 4 (`9.0`) must keep
/// the EARLIER idx (strict `>` / `<`), because fold walks idx ascending from
/// `start_idx` to `end_idx`.
pub fn kdj_rescan_tie_keeps_earliest_idx_test() {
  let bars =
    dict.from_list([
      #(0, a_bar(0, 20.0, 50.0, 1.0, 20.0)),
      #(1, a_bar(1, 16.0, 22.0, 14.0, 16.0)),
      #(2, a_bar(2, 20.0, 25.0, 13.0, 20.0)),
      #(3, a_bar(3, 14.0, 21.0, 9.0, 14.0)),
      #(4, a_bar(4, 17.0, 25.0, 9.0, 17.0)),
      #(5, a_bar(5, 17.0, 24.0, 10.0, 17.0)),
      #(6, a_bar(6, 18.0, 22.0, 11.0, 18.0)),
    ])
  let archived_databar =
    DataBar(
      ..a_bar(6, 18.0, 22.0, 11.0, 18.0),
      k: 42.0,
      d: 36.0,
      kdj_h: 777.0,
      kdj_h_idx: 5,
      kdj_l: -999.0,
      kdj_l_idx: 0,
    )
  let computed_databar =
    kdj.kdj_stream(
      a_bar(7, 15.0, 20.0, 12.0, 17.0),
      Some(archived_databar),
      bars,
      indicator_numbers(),
    )
  assert computed_databar.kdj_h == 25.0
  assert computed_databar.kdj_h_idx == 2
  assert computed_databar.kdj_l == 9.0
  assert computed_databar.kdj_l_idx == 3
  assert float.loosely_equals(computed_databar.rsv, 50.0, 0.000001)
  assert float.loosely_equals(computed_databar.k, 44.666666666666664, 0.000001)
  assert float.loosely_equals(computed_databar.d, 38.888888888888886, 0.000001)
}
