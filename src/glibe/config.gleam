//// The settings file. Gleam IS the config: no external data file, no parser.
////
//// Implements `.planning/phases/22-top-down-rebuild/22-08-PLAN.md` §1.1 and
//// `.planning/phases/22-top-down-rebuild/22-05-TIMEFRAME-CONTRACT.md` §2 and §5.3.
////
//// Each inner-pipe leaf step receives ONLY the settings slice its body reads
//// (`SmaWindowSettings`, `BollingerSettings`, `KdjSettings`, `BranchSettings`).
//// `databar_processing` reads the interval from its own `sourcebar_list` head
//// (owner 2026-12-07: *"this timeframe has sourcebar_list so it knows what the
//// interval is"*), derives `IntervalSettings` via `settings_for(interval)`, and
//// hands each step its one slice — never a shared multi-owner bag, never a bare
//// `Int`. Settings are pipe arguments only: `Timeframe` carries no settings
//// field (R46).
////
//// Values that vary by `Interval` (`sma_for_bbm` and `branch_exit_leaf_size`)
//// are stated once as total `case` functions over the closed `Interval` type,
//// so a missing variant is a compile error instead of a missing Dict key.
////
//// OWNERSHIP (R50): every number is stated once under the type that owns it.
//// This module imports `glibe/api/interval` only — no engine module.

import glibe/api/interval.{
  type Interval, IntervalFifteenMinute, IntervalFourHour, IntervalOneDay,
  IntervalOneHour, IntervalOneMinute, IntervalOneMonth, IntervalOneWeek,
  IntervalThirtyMinute, IntervalThreeMinute,
}

/// Which of the five simple moving averages a setting names — a closed set
/// (R13) with R21 constructors carrying the `MovingAverage` prefix
/// (R114 decision; contract `22-05-TIMEFRAME-CONTRACT.md` §2.2).
pub type MovingAverage {
  MovingAverageTiny
  MovingAverageSmall
  MovingAverageMedium
  MovingAverageLarge
  MovingAverageHuge
}

/// The indicator constants shared by every interval. `sma_for_bbm` varies by
/// interval and is read via `default_sma_for_bbm`; `kdj_d_period` is absent
/// because K and D share one `alpha` from `kdj_k_period`.
pub type IndicatorSettings {
  IndicatorSettings(
    sma_tiny_window_size: Int,
    sma_small_window_size: Int,
    sma_medium_window_size: Int,
    sma_large_window_size: Int,
    sma_huge_window_size: Int,
    kdj_window_size: Int,
    kdj_k_period: Int,
    kdj_m_period: Int,
    bb_multiplier: Float,
  )
}

/// The slice one SMA step reads: which series it writes and its resolved
/// window size. READER: `timeframe.calc_sma_series` → `sma.sma_series`.
pub type SmaWindowSettings {
  SmaWindowSettings(series: MovingAverage, window_size: Int)
}

/// The slice the Bollinger step reads: selected centre series, its resolved
/// window size, and the band width multiplier. READER: `timeframe.calc_bb`
/// → `bollinger.band`.
pub type BollingerSettings {
  BollingerSettings(
    sma_for_bbm: MovingAverage,
    bb_multiplier: Float,
    window_size: Int,
  )
}

/// The slice the KDJ step reads: window size and K/D shared smoothing period
/// and M period (no `kdj_d_period`). READER: `timeframe.calc_kdj`
/// → `kdj.kdj_stream`.
pub type KdjSettings {
  KdjSettings(kdj_window_size: Int, kdj_k_period: Int, kdj_m_period: Int)
}

/// The slice `leaves` and `branches` read: the leaf count at which a branch's
/// `exit_idx` is written. READERS: `timeframe.leaves` and `timeframe.branches`.
pub type BranchSettings {
  BranchSettings(branch_exit_leaf_size: Int)
}

/// The interval's assembled slices, held locally inside `databar_processing`
/// and split into its fields there — never passed whole to a leaf step and
/// never stored on `Timeframe` (R46). WRITER: `settings_for`.
pub type IntervalSettings {
  IntervalSettings(
    sma_tiny: SmaWindowSettings,
    sma_small: SmaWindowSettings,
    sma_medium: SmaWindowSettings,
    sma_large: SmaWindowSettings,
    sma_huge: SmaWindowSettings,
    bollinger: BollingerSettings,
    kdj: KdjSettings,
    branch: BranchSettings,
  )
}

/// The constant indicator numbers, stated once as Gleam literals (glib
/// `config.gleam:218-238` values: SMA 7/70/140/252/504, KDJ 7/3/10, bb 1.99).
/// READER: `settings_for` builds each interval's slices from these numbers.
pub fn default_settings() -> IndicatorSettings {
  IndicatorSettings(
    sma_tiny_window_size: 7,
    sma_small_window_size: 70,
    sma_medium_window_size: 140,
    sma_large_window_size: 252,
    sma_huge_window_size: 504,
    kdj_window_size: 7,
    kdj_k_period: 3,
    kdj_m_period: 10,
    bb_multiplier: 1.99,
  )
}

/// The SMA series selected as the Bollinger centre for this interval — total
/// over the closed `Interval` set (values from glib `config.gleam:239-255`).
/// READER: `settings_for` (into `BollingerSettings.sma_for_bbm`).
pub fn default_sma_for_bbm(interval: Interval) -> MovingAverage {
  case interval {
    IntervalOneMinute -> MovingAverageMedium
    IntervalThreeMinute -> MovingAverageMedium
    IntervalFifteenMinute -> MovingAverageMedium
    IntervalThirtyMinute -> MovingAverageMedium
    IntervalOneHour -> MovingAverageMedium
    IntervalFourHour -> MovingAverageMedium
    IntervalOneDay -> MovingAverageMedium
    IntervalOneWeek -> MovingAverageSmall
    IntervalOneMonth -> MovingAverageTiny
  }
}

/// The leaf size at which a branch's `exit_idx` is written for this interval —
/// total over the closed `Interval` set (glib `config.gleam:259-274`: 40 down to
/// one day, 8 one week, 2 one month). READER: `settings_for`.
pub fn default_branch_exit_leaf_size(interval: Interval) -> Int {
  case interval {
    IntervalOneMinute -> 40
    IntervalThreeMinute -> 40
    IntervalFifteenMinute -> 40
    IntervalThirtyMinute -> 40
    IntervalOneHour -> 40
    IntervalFourHour -> 40
    IntervalOneDay -> 40
    IntervalOneWeek -> 8
    IntervalOneMonth -> 2
  }
}

/// Resolve a series' window size from the indicator constant block.
/// READS: `IndicatorSettings` window fields; WRITES: one `Int` window size.
fn window_size_of(series: MovingAverage, constants: IndicatorSettings) -> Int {
  case series {
    MovingAverageTiny -> constants.sma_tiny_window_size
    MovingAverageSmall -> constants.sma_small_window_size
    MovingAverageMedium -> constants.sma_medium_window_size
    MovingAverageLarge -> constants.sma_large_window_size
    MovingAverageHuge -> constants.sma_huge_window_size
  }
}

/// The interval's slices, total by construction (`Interval` closed set +
/// `default_settings` constants). `Timeframe` never stores this record; the
/// pipe head derives it and passes only each step's slice (owner 2026-12-07).
/// READS: `interval` (`Interval` value); WRITES: returns one `IntervalSettings`.
pub fn settings_for(interval: Interval) -> IntervalSettings {
  let constants = default_settings()
  let centre = default_sma_for_bbm(interval)
  IntervalSettings(
    sma_tiny: SmaWindowSettings(
      series: MovingAverageTiny,
      window_size: constants.sma_tiny_window_size,
    ),
    sma_small: SmaWindowSettings(
      series: MovingAverageSmall,
      window_size: constants.sma_small_window_size,
    ),
    sma_medium: SmaWindowSettings(
      series: MovingAverageMedium,
      window_size: constants.sma_medium_window_size,
    ),
    sma_large: SmaWindowSettings(
      series: MovingAverageLarge,
      window_size: constants.sma_large_window_size,
    ),
    sma_huge: SmaWindowSettings(
      series: MovingAverageHuge,
      window_size: constants.sma_huge_window_size,
    ),
    bollinger: BollingerSettings(
      sma_for_bbm: centre,
      bb_multiplier: constants.bb_multiplier,
      window_size: window_size_of(centre, constants),
    ),
    kdj: KdjSettings(
      kdj_window_size: constants.kdj_window_size,
      kdj_k_period: constants.kdj_k_period,
      kdj_m_period: constants.kdj_m_period,
    ),
    branch: BranchSettings(branch_exit_leaf_size: default_branch_exit_leaf_size(
      interval,
    )),
  )
}
