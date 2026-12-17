//// The three branches of the O(1) SMA recurrence, on the PURE step.
////
//// Owner 2026-12-11 (R96): the black-box chain (`sma.sma_stream` /
//// `sma.sma_series`) is retired — production had no caller for it, and it
//// was the only thing left keeping it alive. What remains is the one pure
//// function `sma.sma_value(..)`, and these tests pin its three branches:
////   no previous      → the arriving value IS the mean;
////   warm-up          → (held * previous_mean + arriving) / (held + 1);
////   full window      → (window * previous_mean + arriving - leaving) / window.
////
//// NOTE ON WHAT THIS FILE DOES *NOT* PROVE: these assertions exercise the
//// recurrence against itself — the expected numbers are the same arithmetic
//// the function performs. The INDEPENDENT check is
//// `test/glibe/sma_step_test.gleam`, which pins the layered
//// `timeframe.calc_sma_tiny(..)` against HAND-COMPUTED means (10 / 15 / 25).
//// Two layers of testing, two different jobs: this one pins the branch
//// logic, that one pins the wiring.

import gleam/option
import glibe/sma

pub fn sma_value_empty_settled_is_own_value_test() {
  // No previous mean → the arriving value IS the mean.
  assert sma.sma_value(5.0, option.None, 0, option.None, 3) == 5.0
}

pub fn sma_value_partial_window_averages_held_test() {
  // Warm-up: one bar held, nothing has left yet →
  // (1 * 4 + 6) / 2 = 5.0.
  assert sma.sma_value(6.0, option.Some(4.0), 1, option.None, 3) == 5.0
}

pub fn sma_value_full_window_subtracts_leaving_databar_test() {
  // Full window: the bar that left is subtracted →
  // (2 * 9 + 6 - 4) / 2 = 10.0.
  assert sma.sma_value(6.0, option.Some(9.0), 2, option.Some(4.0), 2) == 10.0
}
