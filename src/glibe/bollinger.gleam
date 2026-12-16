//// The Bollinger band — the centre, the σ over it, and the seven lines.
//// Implements `.planning/phases/02-domain-stream/02-02-PLAN.md` Task 3.
////
//// WHY THIS IS ITS OWN MODULE (owner 2026-11-23: *"他的补充完全是敷衍，所以
//// 全部塞进不应该塞进去的模块，而不去新建应该用的模块"*): frozen glib has
//// `bollinger.gleam` as a separate file (250 lines) and this content was
//// sitting inside `timeframe.gleam`. NAMING.md 1.19 / 1.20 (one class, one
//// module) and R50 (one module, one ownership relation) put the band with the
//// lines it writes and the σ state it carries.
////
//// It reads `DataBar`'s seven band fields plus the σ state, and writes them
//// back; it depends on `databar.gleam` and `sma.gleam` only — neither of
//// which imports an engine module — so there is no cycle.
////
//// The centre line is NOT computed here: it is the SELECTED SMA series, read
//// by the caller through `sma.sma_of` (glib `indicator.gleam:45`). This module
//// takes the centre as an argument, which is what lets the week and the month
//// use their own centre (small / tiny) without a second answer.
////
//// R19 status: bodies moved verbatim from `timeframe.gleam` (2026-11-23) —
//// the arithmetic is unchanged, only the module changed.
////
//// PHASE 10 / S1 (owner 2026-11-28, `DICT-REFACTOR-ANALYSIS:60-65`): the
//// settled bars are `Dict(Int, DataBar)` keyed by `DataBar.idx`. Welford's
//// state still comes from the previous bar at `working_databar.idx - 1`, and
//// the observation removed from the window is the bar at
//// `working_databar.idx - window_size`. No σ arithmetic changed.

import gleam/dict.{type Dict}
import gleam/float
import gleam/int
import gleam/option.{type Option, None, Some}
import gleam/result
import glibe/databar.{type DataBar, DataBar}

/// Welford moving-window σ over the closes. Returns σ and the carried state
/// `(sigma_n, sigma_mean, sigma_m2)` to store on the databar for the next one
/// (glib `bollinger.gleam:160-186`). `sigma_add(..)` then the inverse
/// `sigma_remove(..)` keeps the window sliding in O(1) without materialising it
/// (UC-63).
///
/// Owner 2026-12-09 (R93 §3.3): this is the THIN ADAPTER — the arithmetic
/// lives in the pure `sigma_value(..)`; the history (the previous bar's Welford
/// state and the leaving bar's close) is read HERE, at the one layer that
/// knows about the dict, and handed over as values.
pub fn sigma_stream(
  working_databar: DataBar,
  previous_databar: Option(DataBar),
  databar_dict: Dict(Int, DataBar),
  window_size: Int,
) -> #(Float, #(Int, Float, Float)) {
  let #(sigma_n, sigma_mean, sigma_m2) = case previous_databar {
    Some(databar) -> #(databar.sigma_n, databar.sigma_mean, databar.sigma_m2)
    None -> #(0, 0.0, 0.0)
  }
  // The LEAVING bar (the one dropping out of a full window) is still read
  // from the dict: it is further back than the previous bar, and the window's
  // own definition needs it (R93 §3.1.1 class B).
  let leaving_close = case
    dict.get(databar_dict, working_databar.idx - window_size)
  {
    Ok(databar) -> Some(databar.close)
    Error(_) -> None
  }
  sigma_value(
    working_databar.close,
    sigma_n,
    sigma_mean,
    sigma_m2,
    leaving_close,
    window_size,
  )
}

/// THE PURE STEP of the Welford σ (owner 2026-12-09, R93 §3.3): this function
/// takes the values it needs as ARGUMENTS and never looks in the dict. The
/// caller (`timeframe`) prepares them, because it is the one layer that knows
/// about history.
///
///   `close`        — this bar's close (the observation being added);
///   `sigma_n`      — the previous bar's Welford count;
///   `sigma_mean`   — the previous bar's Welford mean;
///   `sigma_m2`     — the previous bar's Welford M2;
///   `leaving_close`— the close of the bar dropping out of a full window,
///                     `None` while the window is still filling;
///   `window_size`  — the window in bars.
///
/// Returns σ and the carried state `(sigma_n, sigma_mean, sigma_m2)` to write
/// onto this bar for the next one (glib `bollinger.gleam:160-186`). The window
/// slides in O(1): `sigma_add(..)` then the inverse `sigma_remove(..)` — the window is
/// never materialised (UC-63).
pub fn sigma_value(
  close: Float,
  sigma_n: Int,
  sigma_mean: Float,
  sigma_m2: Float,
  leaving_close: Option(Float),
  window_size: Int,
) -> #(Float, #(Int, Float, Float)) {
  let #(added_sigma_n, added_sigma_mean, added_sigma_m2) =
    sigma_add(sigma_n, sigma_mean, sigma_m2, close)
  let sigma_state = case sigma_n >= window_size {
    True -> {
      // The leaving bar is absent only when the invariant is broken (a gap in
      // the idx sequence). The fallback mirrors the pre-refactor behaviour
      // exactly — this bar's close stands in for the missing one — so the
      // numbers do not move (R93 §3.3: this change relocates where values
      // are READ, it must not alter what is computed).
      let leaving = case leaving_close {
        Some(value) -> value
        None -> close
      }
      sigma_remove(added_sigma_n, added_sigma_mean, added_sigma_m2, leaving)
    }
    False -> #(added_sigma_n, added_sigma_mean, added_sigma_m2)
  }
  let sigma = case sigma_state.0 {
    0 -> 0.0
    _ ->
      result.unwrap(
        float.square_root(float.max(
          0.0,
          sigma_state.2 /. int.to_float(sigma_state.0),
        )),
        0.0,
      )
  }
  #(sigma, sigma_state)
}

/// The one artificial floor on the lower edge, as a FRACTION of the centre —
/// glib `bollinger.gleam:121`. A fraction (not a fixed constant) cannot invert
/// the band order at any price: bb_l3 becomes `1e-6·bb_m`, below bb_m whatever
/// bb_m is, and the inner lines are convex blends of that edge and the basis.
pub const band_floor_ratio: Float = 0.000001

/// The seven Bollinger lines from the centre and σ (glib
/// `bollinger.gleam:199-225`). The lower edge is floored BEFORE interpolation,
/// so one floor suffices and `l3 ≤ l2 ≤ l1 ≤ m ≤ u1 ≤ u2 ≤ u3` holds by
/// construction. The inner lines blend edge and basis at 0.382 / 0.618.
pub fn band(
  bb_m: Float,
  sigma: Float,
  width: Float,
) -> #(Float, Float, Float, Float, Float, Float, Float) {
  let bb_u3 = bb_m +. width *. sigma
  let raw_l3 = bb_m -. width *. sigma
  // The floor is ordinary traffic, not a guard: the raw edge is at or below
  // zero on ~3% of glib's own bars (bollinger.gleam:205-206).
  let bb_l3 = case raw_l3 <=. 0.0 {
    True -> bb_m *. band_floor_ratio
    False -> raw_l3
  }
  #(
    bb_m,
    bb_u3,
    bb_l3,
    0.618 *. bb_u3 +. 0.382 *. bb_m,
    // bb_u2
    0.382 *. bb_u3 +. 0.618 *. bb_m,
    // bb_u1
    0.382 *. bb_l3 +. 0.618 *. bb_m,
    // bb_l1
    0.618 *. bb_l3 +. 0.382 *. bb_m,
    // bb_l2
  )
}

/// Write all seven lines plus the σ state onto the `working_databar` (glib
/// `bollinger.set_bband:232-246`).
pub fn write_band(
  databar: DataBar,
  lines: #(Float, Float, Float, Float, Float, Float, Float),
  sigma_state: #(Int, Float, Float),
) -> DataBar {
  DataBar(
    ..databar,
    bb_m: lines.0,
    bb_u3: lines.1,
    bb_l3: lines.2,
    bb_u2: lines.3,
    bb_u1: lines.4,
    bb_l1: lines.5,
    bb_l2: lines.6,
    sigma_n: sigma_state.0,
    sigma_mean: sigma_state.1,
    sigma_m2: sigma_state.2,
  )
}

/// Welford's one step: add one observation (glib `bollinger.sigma_add:123-130`).
pub fn sigma_add(
  n: Int,
  mean: Float,
  m2: Float,
  x: Float,
) -> #(Int, Float, Float) {
  let next = n + 1
  let delta = x -. mean
  let next_mean = mean +. delta /. int.to_float(next)
  let delta2 = x -. next_mean
  #(next, next_mean, m2 +. delta *. delta2)
}

/// The exact inverse of `sigma_add(..)`: remove the observation that left the
/// window (glib `bollinger.sigma_remove:132-139`).
pub fn sigma_remove(
  n: Int,
  mean: Float,
  m2: Float,
  x: Float,
) -> #(Int, Float, Float) {
  let next = n - 1
  let delta = x -. mean
  let next_mean = mean -. delta /. int.to_float(next)
  let delta2 = x -. next_mean
  #(next, next_mean, m2 -. delta *. delta2)
}
