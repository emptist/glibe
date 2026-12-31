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

/// Contract §5.3 (plan §1.1): `default_sma_for_bbm` is a total function over
/// the closed `Interval` set — Medium ×7, Small on 1wk, Tiny on 1mo.
pub fn default_sma_for_bbm_all_nine_intervals_test() {
  let cases = [
    #(interval.IntervalOneMinute, config.MovingAverageMedium),
    #(interval.IntervalThreeMinute, config.MovingAverageMedium),
    #(interval.IntervalFifteenMinute, config.MovingAverageMedium),
    #(interval.IntervalThirtyMinute, config.MovingAverageMedium),
    #(interval.IntervalOneHour, config.MovingAverageMedium),
    #(interval.IntervalFourHour, config.MovingAverageMedium),
    #(interval.IntervalOneDay, config.MovingAverageMedium),
    #(interval.IntervalOneWeek, config.MovingAverageSmall),
    #(interval.IntervalOneMonth, config.MovingAverageTiny),
  ]
  assert list.length(cases) == 9
  list.each(cases, fn(pair) {
    let #(iv, expected) = pair
    assert config.default_sma_for_bbm(iv) == expected
  })
  Nil
}

/// Contract §5.3: `default_branch_exit_leaf_size` is total — 40 down to 1d,
/// 8 on 1wk, 2 on 1mo (glib `config.gleam:259-274`).
pub fn default_branch_exit_leaf_size_all_nine_intervals_test() {
  let cases = [
    #(interval.IntervalOneMinute, 40),
    #(interval.IntervalThreeMinute, 40),
    #(interval.IntervalFifteenMinute, 40),
    #(interval.IntervalThirtyMinute, 40),
    #(interval.IntervalOneHour, 40),
    #(interval.IntervalFourHour, 40),
    #(interval.IntervalOneDay, 40),
    #(interval.IntervalOneWeek, 8),
    #(interval.IntervalOneMonth, 2),
  ]
  list.each(cases, fn(pair) {
    let #(iv, expected) = pair
    assert config.default_branch_exit_leaf_size(iv) == expected
  })
  Nil
}

/// `settings_for` assembles all four slice families with resolved window
/// numbers (not unresolved series lookups at the leaf step).
pub fn settings_for_assembles_resolved_slices_test() {
  let one_hour = config.settings_for(interval.IntervalOneHour)
  assert one_hour.sma_tiny
    == config.SmaWindowSettings(config.MovingAverageTiny, 7)
  assert one_hour.sma_small
    == config.SmaWindowSettings(config.MovingAverageSmall, 70)
  assert one_hour.sma_medium
    == config.SmaWindowSettings(config.MovingAverageMedium, 140)
  assert one_hour.sma_large
    == config.SmaWindowSettings(config.MovingAverageLarge, 252)
  assert one_hour.sma_huge
    == config.SmaWindowSettings(config.MovingAverageHuge, 504)
  assert one_hour.bollinger
    == config.BollingerSettings(config.MovingAverageMedium, 1.99, 140)
  assert one_hour.kdj == config.KdjSettings(7, 3, 10)
  assert one_hour.branch == config.BranchSettings(40)

  let one_week = config.settings_for(interval.IntervalOneWeek)
  assert one_week.bollinger
    == config.BollingerSettings(config.MovingAverageSmall, 1.99, 70)
  assert one_week.branch == config.BranchSettings(8)

  let one_month = config.settings_for(interval.IntervalOneMonth)
  assert one_month.bollinger
    == config.BollingerSettings(config.MovingAverageTiny, 1.99, 7)
  assert one_month.branch == config.BranchSettings(2)
  Nil
}
