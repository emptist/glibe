//// The bar's computed values, in one order. Implements
//// `.planning/phases/02-domain-stream/02-02-PLAN.md` Task 3.
////
//// WHY THIS IS ITS OWN MODULE (owner 2026-11-23: *"他的补充完全是敷衍，所以
//// 全部塞进不应该塞进去的模块，而不去新建应该用的模块"*): frozen glib has
//// `indicator.gleam` as a separate file (143 lines) and this content — the
//// indicator step, the runtime bar test and its error type — was sitting
//// inside `timeframe.gleam`. NAMING.md 1.19 / 1.20 (one class, one module)
//// and R50 (one module, one ownership relation) put the computation with the
//// values it writes.
////
//// **It computes bar → bar and never names the `Timeframe`.** Frozen glib
//// says why, and glibe adopts it: glib `indicator.gleam:9-13` — *"It takes the
//// settled bars and the settings, **not the `Timeframe`**. The whole point of
//// `indicator.gleam` is bar → bar, and importing `timeframe.gleam` just to
//// reach two fields it already owns would put the state record above the value
//// computed on it. It is also what makes the step movable: a function that
//// names the record cannot leave the record, and this one did (2026-10-03)."*
////
//// The pipeline shape is unchanged: `timeframe.databar_processing(..)` keeps a
//// step of `fn(Timeframe, ...extra) -> Timeframe` (R40 / R40-A / R41, owner
//// 逐字 2026-11-12), and that step is the THIN ADAPTER here — it takes the
//// `working_databar` and the settled databars out of the record, calls
//// `indicator.compute_bar`, and writes the result back. glib does exactly
//// this (`glib/timeframe.gleam:369-379`).
////
//// R19 status: bodies moved verbatim from `timeframe.gleam` (2026-11-23) —
//// the arithmetic is unchanged, only the module and the shape changed.
////
//// PHASE 10 / S1 (owner 2026-11-28, `DICT-REFACTOR-ANALYSIS:60-65`): the
//// settled bars arrive as `Dict(Int, DataBar)` keyed by `DataBar.idx`, not a
//// newest-first List. No arithmetic changes: the five SMA series, Welford σ
//// and KDJ still read the previous bar at `working_databar.idx - 1` and the
//// bar leaving a window of `size` at `working_databar.idx - size`.
//// WHY THERE IS NO `compute_bar` HERE ANYMORE (owner 2026-12-08):
//// *"databar_processing 用来拆分，你又把它混合起来"*. The black box that
//// called all five SMA series + σ + band + KDJ in one function body was the
//// exact "混杂庞杂 function" the owner ruled out. The computation now lives
//// as the `indicator` INNER PIPE in `timeframe.gleam` — one `calc_xxx` step
//// per indicator, each calling the pure function in its own module. This
//// file keeps only the bar-admission test (`single_bar_test(..)`), which is a
//// separate concern: it validates the bar the pipe produced, it does not
//// compute indicators.

import gleam/float
import gleam/int
import gleam/list
import glibe/databar.{type DataBar}

/// Why `single_bar_test(..)` refused a bar — glib `indicator.gleam:80-82`. Names
/// the two bands that broke the strict order and the bar they broke it on, so
/// a failure points at a bar to inspect.
pub type BarError {
  BandOutOfOrder(lower: Float, upper: Float, idx: Int)
}

/// The runtime check on the bar the indicator produced (glib
/// `indicator.gleam:84-103`, UC-60): the seven bands are strictly ordered
/// l3 ≤ l2 ≤ l1 ≤ m ≤ u1 ≤ u2 ≤ u3. A sign bug in σ or an interpolation error
/// breaks one of the six adjacent pairs; so does a NaN (every comparison
/// against NaN is false). Returns the first broken pair instead of crashing,
/// so one bad bar cannot abort a whole run.
pub fn single_bar_test(databar: DataBar) -> Result(Nil, BarError) {
  let pairs = [
    #(databar.bb_l3, databar.bb_l2),
    #(databar.bb_l2, databar.bb_l1),
    #(databar.bb_l1, databar.bb_m),
    #(databar.bb_m, databar.bb_u1),
    #(databar.bb_u1, databar.bb_u2),
    #(databar.bb_u2, databar.bb_u3),
  ]
  case list.find(pairs, fn(pair) { !ordered(pair.0, pair.1) }) {
    Ok(pair) -> Error(BandOutOfOrder(pair.0, pair.1, databar.idx))
    Error(_) -> Ok(Nil)
  }
}

/// The printed form of a refusal — glib `indicator.gleam:106-116`.
pub fn bar_error_text(error: BarError) -> String {
  case error {
    BandOutOfOrder(lower, upper, idx) ->
      "bands out of order on bar "
      <> int.to_string(idx)
      <> ": "
      <> float.to_string(lower)
      <> " should be at most "
      <> float.to_string(upper)
  }
}

/// Band ordering tolerant of float representation, not of a bug (glib
/// `indicator.gleam:132-135`). Bands mathematically equal can differ by one
/// unit in the last place and land on the wrong side of `<=.`; the slack is
/// one part in a billion of the band's own size, so a whole-sigma inversion
/// still fails.
fn ordered(lower: Float, upper: Float) -> Bool {
  let slack = float_max(float.absolute_value(upper) *. 1.0e-9, 1.0e-12)
  lower <=. upper +. slack
}

/// `gleam/float` has no `max` — glib `indicator.gleam:138-143`.
fn float_max(a: Float, b: Float) -> Float {
  case a >=. b {
    True -> a
    False -> b
  }
}
