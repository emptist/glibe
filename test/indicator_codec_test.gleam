//// Behavior test for the refusal text. Implements `.planning/BRIEF.md`.
//// The codec of a `BarError` to a printable line — last unmapped pub fn in
//// `indicator.gleam`, zero coverage before this test (TEST-AUDIT 2026-11-27).

import gleam/string
import glibe/indicator

pub fn bar_error_text_names_bands_and_idx_test() {
  let bar_error = indicator.BandOutOfOrder(lower: 2.0, upper: 1.0, idx: 7)
  let error_text = indicator.bar_error_text(bar_error)
  assert error_text == "bands out of order on bar 7: 2.0 should be at most 1.0"
  assert string.contains(error_text, "bar 7")
}
