//// RED (batch 2 of R101) — the KDJ's ONE entrance.
////
//// Owner 2026-12-15: *"本来极其简单的计算，弄得非常绕，弄了n个helper function
//// 还没计算出来"* — the KDJ was eight layers deep (`kdj_stream` → `kdj_stream_with`
//// → `previous_kdj` / `rsv_extrema` → `kdj_value` / `sma_value` → `batch_window`
//// → `fold_window` → `fold_extrema`), and the middle of it took the bar apart
//// into six bare numbers and put it back together.
////
//// glib's shape is one function: `kdj(working, databar_list, settings) -> DataBar`
//// (`glib/src/glib/kdj.gleam:15-72`) — it takes the bar and the history, and it
//// hands back the finished bar. glibe changes only the CARRIER (list → dict,
//// and the previous bar handed in as `archived_databar`).
////
//// This file is the CHARACTERISATION that makes the collapse safe: every
//// assertion goes through `kdj.kdj_stream` — the one entrance that must
//// survive — and the numbers are hand-checkable. The tests that reached into
//// `kdj.kdj_value` (the bare-number layer) are DELETED, not adjusted: they
//// tested a mechanism that is going away.

import gleam/dict
import gleam/float
import gleam/option.{None, Some}
import gleam/time/timestamp
import gleeunit
import glibe/api/sourcebar
import glibe/config.{type IndicatorNumbers, IndicatorNumbers, SmaMedium}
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

fn indicator_numbers() -> IndicatorNumbers {
  IndicatorNumbers(
    sma_tiny_window_size: 7,
    sma_small_window_size: 70,
    sma_medium_window_size: 140,
    sma_large_window_size: 252,
    sma_huge_window_size: 504,
    kdj_window_size: 7,
    kdj_k_period: 3,
    kdj_d_period: 2,
    kdj_m_period: 10,
    bb_multiplier: 2.0,
    sma_for_bbm: SmaMedium,
  )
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
