//// RED — the RSV's denominator guard asks "is this quotient defined?"
//// instead of guessing a threshold.
////
//// Owner 2026-12-16: *"gleam允许分母为0，官方文档有"* and *"已经冻结的项目glib也可以
//// 犯错，所以你按照正确的去做就对了。"*
////
//// What was wrong: the guard was `kdj_h -. kdj_l <=. 0.0001` — an ABSOLUTE
//// threshold, so it did two wrong things at once:
////   1. it treated "very nearly flat" as "flat", silently replacing a quotient
////      that IS defined with the neutral 50;
////   2. the threshold does not scale — 0.0001 is 1% of a 0.01-priced asset and
////      0.00001% of a 1000-priced one.
////
//// Gleam itself makes the question answerable: `float.divide/2` returns a
//// `Result`, and division by zero is NOT an error in Gleam (it yields 0.0) —
//// so the only thing to ask is whether the quotient is defined.
////
//// And the plain formula is safe: `close` is always inside
//// `[lowest, highest]` (they are the window's max and min, and the window
//// includes the bar in hand), so the quotient is always in [0, 1] and the RSV
//// always in [0, 100] — however small the denominator gets.

import gleam/float
import gleam/option.{None}
import gleeunit
import glibe/kdj

pub fn main() {
  gleeunit.main()
}

fn rsv_of(close: Float, kdj_h: Float, kdj_l: Float) -> Float {
  let #(rsv, _k, _d, _j) =
    kdj.kdj_value(close, kdj_h, kdj_l, None, None, 1.0 /. 3.0)
  rsv
}

/// A flat window: the quotient is undefined, and RSV takes the conventional
/// neutral value 50 (idib's defined value, not an invented default).
pub fn a_flat_window_gives_the_neutral_fifty_test() {
  assert rsv_of(10.0, 10.0, 10.0) == 50.0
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
  assert float.loosely_equals(rsv_of(10.0000125, 10.00005, 10.0), 25.0, 0.0001)
}

/// The ordinary case is untouched: (11 - 9) / (12 - 9) * 100 = 66.666…
pub fn an_ordinary_window_is_unchanged_test() {
  let rsv = rsv_of(11.0, 12.0, 9.0)
  assert float.loosely_equals(rsv, 66.66666666666667, 0.0001)
}

/// The quotient stays inside [0, 100] however small the denominator gets,
/// because the close is always inside the window's range.
pub fn the_quotient_stays_inside_zero_to_one_hundred_test() {
  let rsv = rsv_of(10.0000125, 10.00005, 10.0)
  assert rsv >=. 0.0
  assert rsv <=. 100.0
}
