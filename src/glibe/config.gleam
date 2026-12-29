//// The settings file. Gleam IS the config: no external data file, no parser,
//// no `panic` on an unknown spelling.
////
//// PHASE 22 CONTRACT (22-05; implements `.planning/phases/22-top-down-rebuild/22-00-MASTER-PLAN.md`):
//// target per-step settings slices (`SmaWindowSettings`, `BollingerSettings`,
//// `KdjSettings`, `BranchSettings`) and the restructured `IntervalSettings` (each
//// leaf step gets ONLY the slice its own body reads, never a shared multi-owner
//// bag and never a bare `Int`) are specified in
//// `.planning/phases/22-top-down-rebuild/22-05-TIMEFRAME-CONTRACT.md` §2. `per_interval`
//// returning an unnamed tuple is removed in 22-08; whether the per-interval Dict
//// tables plus `interval.all()` are replaced by two exhaustive `case` functions is
//// Checkpoint B decision B-1 (the `interval.gleam` owner annotation). Bodies and
//// types below are intentionally unchanged in 22-05 until that decision lands.
//// Implements the plan in
//// `.planning/phases/02-domain-stream/02-01-PLAN.md` (doc-first; written
//// before this code) and the 2026-11-20 correction to `docs/RULINGS.md` R46
//// (owner verbatim: *"R46 作废了 settings 容器，这是错的，config.gleam is a
//// must, see glib for some of the use case"*). The O(n²) ban the parameters
//// feed into is carried by the same plan, sourced to `glib/docs/DESIGN.md:1427`.
////
//// WHAT THIS IS (against the R46 misreading): `config.gleam` is the settings
//// file itself. It holds the indicator numbers as Gleam literals, each under
//// the type that owns it, and assembles one interval's values into
//// `IntervalSettings`. That record is passed as a PARAMETER to the indicator
//// computation — `glib/indicator.gleam:35-39`: `compute_bar(databar,
//// databar_list, settings)`. It is NOT a field stuffed into `Timeframe`. R46
//// deleted the AI-invented empty shell `TimeframeSettings` + `Timeframe.settings`
//// + `new()` (owner: *"我不知道是什么玩意"*); it did NOT delete this file. The
//// two coexist in glib, where config is imported by sma / bollinger / kdj /
//// indicator (`glib/sma.gleam:11`, `bollinger.gleam:47`, `kdj.gleam:11`,
//// `indicator.gleam:24`).
////
//// OWNERSHIP (glib `config.gleam:1-51`): every number stated once, under its
//// owner; the two per-interval tables (`sma_for_bbm`, `branch_exit_leaf_size`)
//// are keyed by `Interval` because that is what they vary by. A number or a
//// mapping the system needs belongs in the module that owns it (sma / bollinger
//// / kdj / leaf / branch / timeframe / sourcebar), NOT here. This module imports
//// no engine module — only stdlib and `glibe/api/interval`. `validate(..)` checks
//// COMPLETENESS (every interval present), never truth.
////
//// SCOPE (R26 / R32): this file carries the indicator + structure parameters —
//// the use case owner pointed at. The market / broker / provider catalogues of
//// glib's `Settings` need domain types not yet present in glibe's active `src/`;
//// they are a different consumer and are NOT invented here.
////
//// 2026-12-07 OWNER ANNOTATION (`.planning/phases/17-assignment-fixes/17-01-PLAN.md`,
//// overrides the older R91 reading): *"this function should not accept this
//// IntervalSettings argument"*; *"this timeframe has sourcebar_list so it knows
//// what the interval is … why send this big thing to each one?"* Therefore
//// `databar_processing(..)` takes NO settings bag: it reads the interval off the
//// closed SourceBar at the head of `Timeframe.sourcebar_list`, obtains this
//// interval's numbers here, and hands each step ONLY what its body reads —
//// `IndicatorNumbers` to the indicator chain, one `Int` to leaves/branches.
//// `config.gleam` itself stays (R46); R91's "settings == interval" no longer
//// licenses passing the 12-field record down the whole pipe.
////
//// R19 gdltdd: `////` → types → `///` + annotated signatures → `todo` → tests
//// RED → one body at a time to GREEN. Every code file follows this protocol.

import gleam/dict.{type Dict}
import gleam/list
import gleam/result
import gleam/string
import glibe/api/interval.{
  type Interval, IntervalFifteenMinute, IntervalFourHour, IntervalOneDay,
  IntervalOneHour, IntervalOneMinute, IntervalOneMonth, IntervalOneWeek,
  IntervalThirtyMinute, IntervalThreeMinute,
}

/// Which of the five simple moving averages a setting or a bar names. A closed
/// set (R13): adding a series makes every incomplete `case` a compile error.
/// Mirrors glib `config.gleam:91-97`; the constructors carry the type name (R21).
pub type SmaSeries {
  SmaTiny
  SmaSmall
  SmaMedium
  SmaLarge
  SmaHuge
}

/// The indicator's own numbers — one block for every interval and market. The
/// five SMA windows, the four KDJ numbers, the Bollinger multiplier, and the
/// one indicator setting that varies by interval (`sma_for_bbm`, keyed by
/// `Interval`). Mirrors glib `config.gleam:109-130`; values are sourced there
/// (owner's idib/seib), not invented.
pub type IndicatorSettings {
  IndicatorSettings(
    sma_tiny_window_size: Int,
    sma_small_window_size: Int,
    sma_medium_window_size: Int,
    sma_large_window_size: Int,
    sma_huge_window_size: Int,
    kdj_window_size: Int,
    kdj_k_period: Int,
    kdj_d_period: Int,
    kdj_m_period: Int,
    bb_multiplier: Float,
    sma_for_bbm: Dict(Interval, SmaSeries),
  )
}

/// The numbers owned by structures, not by any indicator or interval. One item
/// today: the leaf size at which a branch's `exit_idx` is written (glib
/// `config.gleam:136-144`), keyed by `Interval` because it varies there.
pub type StructureSettings {
  StructureSettings(branch_exit_leaf_size: Dict(Interval, Int))
}

/// The numbers the INDICATOR chain reads, with `sma_for_bbm` already resolved
/// to this interval's one series. Ownership: `indicator` / `sma` / `kdj`, not
/// leaves or branches — those two never see this type (17-01, R50/R80).
/// A closed set of eleven numbers, not a bag for the whole pipe.
pub type IndicatorNumbers {
  IndicatorNumbers(
    sma_tiny_window_size: Int,
    sma_small_window_size: Int,
    sma_medium_window_size: Int,
    sma_large_window_size: Int,
    sma_huge_window_size: Int,
    kdj_window_size: Int,
    kdj_k_period: Int,
    kdj_d_period: Int,
    kdj_m_period: Int,
    bb_multiplier: Float,
    sma_for_bbm: SmaSeries,
  )
}

/// What `config` hands to the pipe head: the indicator's numbers and the
/// branch's ONE number, each kept under its own ownership. `databar_processing(..)`
/// derives this from `sourcebar_list` and passes the two fields to their own
/// consumers only (owner 2026-12-07, 17-01). It is never a `Timeframe` field
/// (R46) and never a parameter of the whole line (new annotation, overrides R91).
pub type IntervalSettings {
  IntervalSettings(indicators: IndicatorNumbers, branch_exit_leaf_size: Int)
}

/// A per-interval table that misses an interval, or a lookup at an absent key.
/// Domain errors carry context (core §6), never `Error(String)`.
pub type SettingsError {
  IncompleteTable(String, List(Interval))
  UnknownInterval(Interval, String, List(Interval))
}

/// Top-level settings value: the indicator block and the structure block.
/// It sits beside `SettingsError` and before every function that reads it
/// (R19 doc-first: types → signatures → bodies; glib `config.gleam:192-215`).
pub type Settings {
  Settings(indicators: IndicatorSettings, structures: StructureSettings)
}

/// The whole settings, written once as values. Numbers mirror glib
/// `config.gleam:216-294`: SMA 7/70/140/252/504, KDJ 7/3/2/10, bb 1.99;
/// `sma_for_bbm` medium for sub-monthly, small for week, tiny for month;
/// `branch_exit_leaf_size` 40 down to day, 8 week, 2 month. Interval keys are
/// glibe's nine full names (R21), not glib's wire-code constructors.
pub fn default_settings() -> Settings {
  let indicators =
    IndicatorSettings(
      sma_tiny_window_size: 7,
      sma_small_window_size: 70,
      sma_medium_window_size: 140,
      sma_large_window_size: 252,
      sma_huge_window_size: 504,
      kdj_window_size: 7,
      kdj_k_period: 3,
      kdj_d_period: 2,
      kdj_m_period: 10,
      bb_multiplier: 1.99,
      // The family rule (glib config.gleam:239-255) and the branch's closing
      // count (glib config.gleam:259-274) are stated ONCE, in `per_interval(..)`;
      // both the tables below and the total `settings_for(..)` read that one fact.
      sma_for_bbm: dict.from_list(
        list.map(interval.all(), fn(each) {
          let #(series, _) = per_interval(each)
          #(each, series)
        }),
      ),
    )
  let structures =
    StructureSettings(
      branch_exit_leaf_size: dict.from_list(
        list.map(interval.all(), fn(each) {
          let #(_, size) = per_interval(each)
          #(each, size)
        }),
      ),
    )
  Settings(indicators: indicators, structures: structures)
}

/// The only two numbers that vary by interval, stated once. A case over the
/// closed set is TOTAL (core §0): adding a tenth interval is a compile error,
/// so there is no missing key, no fallback and no `Result` at this point.
/// Both `default_settings(..)`' tables and `settings_for(..)` read this one source.
fn per_interval(interval: Interval) -> #(SmaSeries, Int) {
  case interval {
    IntervalOneMinute -> #(SmaMedium, 40)
    IntervalThreeMinute -> #(SmaMedium, 40)
    IntervalFifteenMinute -> #(SmaMedium, 40)
    IntervalThirtyMinute -> #(SmaMedium, 40)
    IntervalOneHour -> #(SmaMedium, 40)
    IntervalFourHour -> #(SmaMedium, 40)
    IntervalOneDay -> #(SmaMedium, 40)
    IntervalOneWeek -> #(SmaSmall, 8)
    IntervalOneMonth -> #(SmaTiny, 2)
  }
}

/// The interval's numbers, obtained WITHOUT a settings argument on the pipe:
/// `databar_processing(..)` reads the closed SourceBar's variant and calls this.
/// Total by construction, so the line never needs a `Result` or an invented
/// default (owner 2026-12-07, 17-01).
pub fn settings_for(interval: Interval) -> IntervalSettings {
  let default_indicators = default_settings().indicators
  let #(series, size) = per_interval(interval)
  IntervalSettings(
    indicators: IndicatorNumbers(
      sma_tiny_window_size: default_indicators.sma_tiny_window_size,
      sma_small_window_size: default_indicators.sma_small_window_size,
      sma_medium_window_size: default_indicators.sma_medium_window_size,
      sma_large_window_size: default_indicators.sma_large_window_size,
      sma_huge_window_size: default_indicators.sma_huge_window_size,
      kdj_window_size: default_indicators.kdj_window_size,
      kdj_k_period: default_indicators.kdj_k_period,
      kdj_d_period: default_indicators.kdj_d_period,
      kdj_m_period: default_indicators.kdj_m_period,
      bb_multiplier: default_indicators.bb_multiplier,
      sma_for_bbm: series,
    ),
    branch_exit_leaf_size: size,
  )
}

// Module note (not an item doc): this tree has no `is_product_version` flag —
// R33 retired the runtime test steps that flag gated in glib
// (`config.gleam:62-86`). Recorded here only so its absence is not mistaken for
// an omission. Kept as `//` so `gleam docs` does not attach it to `for_interval(..)`.
/// One interval's settings, read from a caller-supplied `Settings`. The only
/// way to obtain `IntervalSettings` from a `Settings`; no fabricated fallback.
pub fn for_interval(
  settings: Settings,
  interval: Interval,
) -> Result(IntervalSettings, SettingsError) {
  use sma_for_bbm <- result.try(at_interval(
    settings.indicators.sma_for_bbm,
    interval,
    "indicators.sma_for_bbm",
  ))
  use branch_exit_leaf_size <- result.try(at_interval(
    settings.structures.branch_exit_leaf_size,
    interval,
    "structures.branch_exit_leaf_size",
  ))
  let settings_indicators = settings.indicators
  Ok(IntervalSettings(
    indicators: IndicatorNumbers(
      sma_tiny_window_size: settings_indicators.sma_tiny_window_size,
      sma_small_window_size: settings_indicators.sma_small_window_size,
      sma_medium_window_size: settings_indicators.sma_medium_window_size,
      sma_large_window_size: settings_indicators.sma_large_window_size,
      sma_huge_window_size: settings_indicators.sma_huge_window_size,
      kdj_window_size: settings_indicators.kdj_window_size,
      kdj_k_period: settings_indicators.kdj_k_period,
      kdj_d_period: settings_indicators.kdj_d_period,
      kdj_m_period: settings_indicators.kdj_m_period,
      bb_multiplier: settings_indicators.bb_multiplier,
      sma_for_bbm: sma_for_bbm,
    ),
    branch_exit_leaf_size: branch_exit_leaf_size,
  ))
}

/// The file-free entry point: read one interval's settings from the literals.
pub fn for_interval_default(
  interval: Interval,
) -> Result(IntervalSettings, SettingsError) {
  for_interval(default_settings(), interval)
}

/// Read one key out of one per-interval table; a miss names the table and the
/// intervals it does have.
fn at_interval(
  table: Dict(Interval, value),
  interval: Interval,
  item: String,
) -> Result(value, SettingsError) {
  case dict.get(table, interval) {
    Error(_) ->
      Error(UnknownInterval(
        interval,
        item,
        list.filter(interval.all(), present(table)),
      ))
    Ok(value) -> Ok(value)
  }
}

/// The present interval keys in `Interval`'s constructor order, not the dict's hash order.
fn present(table: Dict(Interval, value)) -> fn(Interval) -> Bool {
  fn(interval) { dict.get(table, interval) |> result.is_ok }
}

/// A table over intervals is total or it is wrong — the closed type says which
/// intervals exist. Load-time check (called from a test), completeness only.
pub fn validate(settings: Settings) -> Result(Nil, SettingsError) {
  use _ <- result.try(covers_all(
    settings.indicators.sma_for_bbm,
    "indicators.sma_for_bbm",
  ))
  use _ <- result.try(covers_all(
    settings.structures.branch_exit_leaf_size,
    "structures.branch_exit_leaf_size",
  ))
  Ok(Nil)
}

/// A table over intervals is total or it is wrong; this is what makes the check
/// happen at `validate(..)`.
fn covers_all(
  table: Dict(Interval, value),
  item: String,
) -> Result(Nil, SettingsError) {
  let missing_intervals =
    list.filter(interval.all(), fn(interval) {
      dict.get(table, interval) |> result.is_error
    })
  case missing_intervals {
    [] -> Ok(Nil)
    _ -> Error(IncompleteTable(item, missing_intervals))
  }
}

/// What a caller prints when a table is incomplete or a lookup misses.
pub fn describe_error(error: SettingsError) -> String {
  case error {
    IncompleteTable(item, missing) ->
      "\""
      <> item
      <> "\" does not cover every interval. Missing: "
      <> string.join(list.map(missing, interval.to_string), ", ")
    UnknownInterval(interval, item, known) ->
      "no \""
      <> interval.to_string(interval)
      <> "\" under \""
      <> item
      <> "\". Known: "
      <> string.join(list.map(known, interval.to_string), ", ")
  }
}
