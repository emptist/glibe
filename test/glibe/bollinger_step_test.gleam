//// RED — the Bollinger step: ONE entrance, the bar in and the bar out.
////
//// Owner 2026-12-25 (verbatim): *"计算一个布林线哪有那么多复杂的玩意？gleam type
//// 不过是 records，records 不整个拿来用，去拆分掉，才会导致这一堆狗屎"* — so this
//// file pins the SIMPLE shape and nothing else:
////   * ONE function computes the band and hands back the finished bar;
////   * the Welford state travels as a WHOLE record (never as bare numbers);
////   * the settings travel as a WHOLE record (never split into three scalars);
////   * the centre is the SMA the config selects — read off the bar.
////
//// Four disciplines (owner 2026-12-12/15, R101.1):
////   1. only the ENTRANCE is called (`bollinger.band(..)`);
////   2. bars are built by the PRODUCTION constructor (`sourcebar.to_databar`)
////      and updated field by field — no test file spells out the whole record;
////   3. the assertions are about the BARS' fields, never about bare numbers;
////   4. the test data satisfies the production invariants — an archived bar
////      carries its OWN `sigma_n` / `sigma_mean` / `sigma_m2`, because the
////      Bollinger step wrote them before the bar was archived.
////
//// The floating-point comparisons use `float.loosely_equals` — the official
//// answer for IEEE 754 doubles (R104.1). The inputs are NOT chosen to divide
//// exactly: 0.618·12 is not a binary fraction, and hiding that would hide the
//// real behaviour.
////
//// The FIRST test (the centre follows the config) is the one that was already
//// here (owner 2026-12-12): *"其实不就是 config里面用enum设置了bbm用什么吗？"* —
//// it still holds; only the helper that built the settings changed (the eleven
//// fields now live in `test/fixture.gleam`, the one place that list lives).

import fixture
import gleam/dict
import gleam/float
import gleam/option.{type Option, None, Some}
import gleam/time/timestamp
import gleeunit
import glibe/api/sourcebar.{SourceBarOneMinute}
import glibe/bollinger
import glibe/config.{
  type BollingerSettings, BollingerSettings, MovingAverageHuge,
  MovingAverageMedium, MovingAverageSmall, MovingAverageTiny,
}
import glibe/databar.{type DataBar, DataBar}
import glibe/timeframe

pub fn main() {
  gleeunit.main()
}

/// A bar built by the PRODUCTION constructor (`sourcebar.to_databar`) with a
/// chosen idx / close / carried medium SMA — the SMA the centre is read from.
fn a_bar(idx: Int, close: Float, sma_medium: Float) -> DataBar {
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
  DataBar(..sourcebar.to_databar(qualified, idx), sma_medium: sma_medium)
}

/// A bar whose five moving averages are all DIFFERENT, so "which line is the
/// centre" is observable.
fn bar_with_five_smas(
  tiny: Float,
  small: Float,
  medium: Float,
  large: Float,
  huge: Float,
) -> DataBar {
  DataBar(
    ..a_bar(0, 11.0, medium),
    sma_tiny: tiny,
    sma_small: small,
    sma_large: large,
    sma_huge: huge,
  )
}

/// The indicator numbers with the Bollinger centre on the MEDIUM line — the
/// canonical ones (the eleven fields live in `fixture`, not in this file).
fn centre_on_medium() -> BollingerSettings {
  BollingerSettings(
    sma_for_bbm: MovingAverageMedium,
    bb_multiplier: 2.0,
    window_size: 140,
  )
}

fn timeframe_with(bar: DataBar) -> timeframe.Timeframe {
  // The FIXTURE builds the record — this file does not spell out the whole
  // 20-field Timeframe again (owner 2026-12-12: the duplication in the test
  // tree is a real defect; `test/fixture.gleam` is the one place the field
  // list lives).
  fixture.timeframe_with(Some(bar), [])
}

fn bb_m_of(timeframe: timeframe.Timeframe) -> Float {
  case timeframe.working_databar {
    Some(bar) -> bar.bb_m
    None -> -1.0
  }
}

/// The BB centre IS the moving average the config selects: select the small
/// line and the centre is its value; select the huge line and the centre
/// moves to that one.
pub fn calc_bb_centre_follows_the_configured_line_test() {
  let bar = bar_with_five_smas(1.0, 2.0, 3.0, 4.0, 5.0)

  let centre_from_small_line =
    timeframe.calc_bb(
      timeframe_with(bar),
      BollingerSettings(
        sma_for_bbm: MovingAverageSmall,
        bb_multiplier: 2.0,
        window_size: 70,
      ),
    )
  assert bb_m_of(centre_from_small_line) == 2.0
    as "the config selected the SMALL line, so the centre is its value"

  let centre_from_huge_line =
    timeframe.calc_bb(
      timeframe_with(bar),
      BollingerSettings(
        sma_for_bbm: MovingAverageHuge,
        bb_multiplier: 2.0,
        window_size: 504,
      ),
    )
  assert bb_m_of(centre_from_huge_line) == 5.0
    as "the config selected the HUGE line, so the centre is ITS value"

  let centre_from_tiny_line =
    timeframe.calc_bb(
      timeframe_with(bar),
      BollingerSettings(
        sma_for_bbm: MovingAverageTiny,
        bb_multiplier: 2.0,
        window_size: 7,
      ),
    )
  assert bb_m_of(centre_from_tiny_line) == 1.0
    as "the config selected the TINY line, so the centre is its value"
}

/// The SHAPE, at the type level: the one entrance takes the bar, the previous
/// bar, the settled bars and the settings, and hands back a `DataBar` — not a
/// tuple of numbers, not a half-finished band.
pub fn the_band_is_computed_by_one_entrance_test() {
  let _band: fn(
    DataBar,
    Option(DataBar),
    dict.Dict(Int, DataBar),
    BollingerSettings,
  ) -> DataBar = bollinger.band
  Nil
}

/// The Welford state lands ON THE BAR: `sigma_n` / `sigma_mean` / `sigma_m2`.
///
/// Three bars, closes 2 / 4 / 6, the centre on the medium line (window 140, so
/// nothing has left the window yet — the state only grows):
///   bar 1: n=1, mean=2.0, m2=0.0
///   bar 2: n=2, mean=3.0, m2=(4−3)·(4−2)=2.0
///   bar 3: n=3, mean=4.0, m2=2+(6−4)·(6−3)=8.0
/// The hand-computed mean of 2 / 4 / 6 is 4.0 and the hand-computed sum of
/// squared deviations is 4+0+4 = 8 — the recurrence agrees with the plain
/// computation, which is the point of the check.
pub fn the_welford_state_lands_on_the_bar_test() {
  let settings = centre_on_medium()

  let first = bollinger.band(a_bar(0, 2.0, 2.0), None, dict.new(), settings)
  assert first.sigma_n == 1
  assert first.sigma_mean == 2.0
  assert first.sigma_m2 == 0.0

  let second =
    bollinger.band(
      a_bar(1, 4.0, 3.0),
      Some(first),
      dict.from_list([#(0, first)]),
      settings,
    )
  assert second.sigma_n == 2
  assert second.sigma_mean == 3.0
  assert second.sigma_m2 == 2.0

  let third =
    bollinger.band(
      a_bar(2, 6.0, 4.0),
      Some(second),
      dict.from_list([#(0, first), #(1, second)]),
      settings,
    )
  assert third.sigma_n == 3
  assert third.sigma_mean == 4.0
  assert third.sigma_m2 == 8.0
}

/// Welford's removal is the exact inverse of its addition: the bar that
/// LEAVES the window is subtracted, so the state comes back to where it was.
///
/// The window is ONE bar (the medium series' window is set to 1 for this
/// test), two bars, both closing at 10.0:
///   bar 1: n=1, mean=10.0, m2=0.0
///   bar 2: add 10.0 → n=2, mean=10.0, m2=0.0; then the bar that left (the
///           first one, close 10.0) is removed → n=1, mean=10.0, m2=0.0
/// ⇒ the state is exactly what it was before the addition.
pub fn adding_then_removing_returns_to_the_original_state_test() {
  let settings = BollingerSettings(..centre_on_medium(), window_size: 1)

  let first = bollinger.band(a_bar(0, 10.0, 10.0), None, dict.new(), settings)
  assert first.sigma_n == 1
  assert first.sigma_mean == 10.0
  assert first.sigma_m2 == 0.0

  let second =
    bollinger.band(
      a_bar(1, 10.0, 10.0),
      Some(first),
      dict.from_list([#(0, first)]),
      settings,
    )
  assert second.sigma_n == 1
  assert second.sigma_mean == 10.0
  assert second.sigma_m2 == 0.0
}

/// The SEVEN lines land on the bar.
///
/// One bar ⇒ one observation ⇒ σ = 0 ⇒ every line collapses onto the centre:
/// the centre is 10.0 (the medium SMA) and the width is 2.0, so
///   u3 = 10 + 2·0 = 10, l3 = 10 − 2·0 = 10,
///   and the four inner lines are blends of two tens ⇒ 10.
pub fn the_seven_lines_land_on_the_bar_test() {
  let computed =
    bollinger.band(a_bar(0, 10.0, 10.0), None, dict.new(), centre_on_medium())
  assert float.loosely_equals(computed.bb_m, 10.0, 0.0001)
  assert float.loosely_equals(computed.bb_u3, 10.0, 0.0001)
  assert float.loosely_equals(computed.bb_l3, 10.0, 0.0001)
  assert float.loosely_equals(computed.bb_u2, 10.0, 0.0001)
  assert float.loosely_equals(computed.bb_u1, 10.0, 0.0001)
  assert float.loosely_equals(computed.bb_l1, 10.0, 0.0001)
  assert float.loosely_equals(computed.bb_l2, 10.0, 0.0001)
}

/// The lower edge is floored BEFORE the interpolation: when the raw edge falls
/// to or below zero it becomes a tiny positive FRACTION of the centre.
///
/// Closes 8 / 12 ⇒ mean 10, m2 = 8, n = 2 ⇒ σ = √(8/2) = 2. The centre is
/// 1.0 and the width is 1.0, so the raw lower edge is 1.0 − 1.0·2 = −1 ⇒ the
/// floored edge is 1.0 · 1e−6.
pub fn the_lower_edge_is_floored_test() {
  let settings = BollingerSettings(..centre_on_medium(), bb_multiplier: 1.0)

  let first = bollinger.band(a_bar(0, 8.0, 1.0), None, dict.new(), settings)
  let second =
    bollinger.band(
      a_bar(1, 12.0, 1.0),
      Some(first),
      dict.from_list([#(0, first)]),
      settings,
    )
  assert float.loosely_equals(
    second.bb_l3,
    1.0 *. bollinger.band_floor_ratio,
    0.0001,
  )
}

/// The two inner lines are blends of the centre and one edge, at the two fixed
/// weights 0.382 and 0.618 — nothing else.
///
/// Same σ = 2 (closes 8 / 12), the centre is 10.0 and the width is 1.0:
///   u3 = 10 + 1·2 = 12, l3 = 10 − 1·2 = 8,
///   u2 = 0.618·12 + 0.382·10 = 11.236,
///   u1 = 0.382·12 + 0.618·10 = 10.764,
///   l1 = 0.382·8  + 0.618·10 = 9.236,
///   l2 = 0.618·8  + 0.382·10 = 8.764.
pub fn the_inner_lines_blend_at_382_and_618_test() {
  let settings = BollingerSettings(..centre_on_medium(), bb_multiplier: 1.0)

  let first = bollinger.band(a_bar(0, 8.0, 10.0), None, dict.new(), settings)
  let second =
    bollinger.band(
      a_bar(1, 12.0, 10.0),
      Some(first),
      dict.from_list([#(0, first)]),
      settings,
    )
  assert float.loosely_equals(second.bb_m, 10.0, 0.0001)
  assert float.loosely_equals(second.bb_u3, 12.0, 0.0001)
  assert float.loosely_equals(second.bb_l3, 8.0, 0.0001)
  assert float.loosely_equals(second.bb_u2, 11.236, 0.0001)
  assert float.loosely_equals(second.bb_u1, 10.764, 0.0001)
  assert float.loosely_equals(second.bb_l1, 9.236, 0.0001)
  assert float.loosely_equals(second.bb_l2, 8.764, 0.0001)
}
