//// Config tests — sourced settings constants and the interval wire codec.
//// Numbers asserted here are the sourced values from glib `config.gleam:216-294`
//// (owner's idib/seib). Per-step slices and the two per-interval choices are
//// pinned by behaviour tests in Step C (22-08).

import gleam/list
import glibe/api/interval
import glibe/config

/// The nine intervals round-trip through the wire codec. The list here is a
/// test-local literal (the interval type itself is the closed set; adding a
/// tenth constructor makes `to_string`/`from_string` non-exhaustive).
pub fn all_intervals_round_trip_test() {
  let nine = [
    interval.IntervalOneMinute,
    interval.IntervalThreeMinute,
    interval.IntervalFifteenMinute,
    interval.IntervalThirtyMinute,
    interval.IntervalOneHour,
    interval.IntervalFourHour,
    interval.IntervalOneDay,
    interval.IntervalOneWeek,
    interval.IntervalOneMonth,
  ]
  assert list.length(nine) == 9
  list.each(nine, fn(each) {
    assert interval.from_string(interval.to_string(each)) == Ok(each)
  })
  Nil
}

/// default_settings carries the sourced constant window/period/width numbers,
/// not invented ones (glib config.gleam:218-238; no `kdj_d_period`).
pub fn default_settings_window_numbers_test() {
  let settings = config.default_settings()
  assert settings.sma_tiny_window_size == 7
  assert settings.sma_small_window_size == 70
  assert settings.sma_medium_window_size == 140
  assert settings.sma_large_window_size == 252
  assert settings.sma_huge_window_size == 504
  assert settings.kdj_window_size == 7
  assert settings.kdj_k_period == 3
  assert settings.kdj_m_period == 10
  assert settings.bb_multiplier == 1.99
  Nil
}
