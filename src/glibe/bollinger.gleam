//// The Bollinger band — the centre, the σ over it, and the seven lines.
////
//// WHY IT LOOKS LIKE THIS (owner 2026-12-25, verbatim): *"计算一个布林线哪有那么多
//// 复杂的玩意？gleam type 不过是 records，records 不整个拿来用，去拆分掉，才会导致
//// 这一堆狗屎"*. So:
////   * ONE entrance: `band(..)` takes the bar, the previous bar, the settled
////     bars and the settings — records all the way — and hands back the
////     FINISHED bar. No tuple of numbers crosses a boundary and no
////     half-finished band is passed around.
////   * the Welford state is a RECORD and travels whole (`SigmaState`, glib's
////     shape at `glib/src/glib/bollinger.gleam:69-71`): `sigma_add(..)` and
////     `sigma_remove(..)` take it and return it, instead of four bare numbers
////     (glib `:123` / `:132`).
////   * the SETTINGS travel whole too: the centre and its window are read off
////     the bar right here, where the band is computed (owner 2026-12-12:
////     *"其实不就是 config里面用enum设置了bbm用什么吗？… 就地展开"*).
////
//// WHAT CAME BEFORE (the disease this fixes): the step was spread over five
//// functions and two number-tuples — `sigma_value(6 bare numbers)`,
//// `band(...) -> #(Float × 7)`, `write_band(databar, lines, sigma_state)`,
//// `sigma_add(4 bare numbers)`, `sigma_remove(4 bare numbers)`. The bar was
//// taken apart into numbers and put back together, and the seven lines
//// travelled as a tuple that was unpacked BY POSITION — the shape that made
//// the step unreadable (owner 2026-12-24: *"主要问题是因为参数设计错误，导致
//// type 拆了装装了拆反复做无用功"*).
////
//// WHY IT IS ITS OWN MODULE (owner 2026-11-23: *"他的补充完全是敷衍，所以全部塞进
//// 不应该塞进去的模块，而不去新建应该用的模块"*): frozen glib has
//// `bollinger.gleam` as a separate file (250 lines) and this content was
//// sitting inside `timeframe.gleam`. NAMING.md 1.19 / 1.20 (one class, one
//// module) and R50 (one module, one ownership relation) put the band with the
//// lines it writes and the σ state it carries.
////
//// The arithmetic is glib's, unchanged: the outer edges are `bb_m ± width·σ`
//// with the lower one floored BEFORE the four inner lines are blended (glib
//// `bollinger.gleam:199-225`); σ is Welford's moving-window recurrence in
//// O(1) — add the new close, subtract the one that left the window, never
//// materialise the window (glib `:160-186`, UC-63).

import gleam/dict.{type Dict}
import gleam/float
import gleam/int
import gleam/option.{type Option, None, Some}
import gleam/result
import glibe/config.{
  type IndicatorNumbers, SmaHuge, SmaLarge, SmaMedium, SmaSmall, SmaTiny,
}
import glibe/databar.{type DataBar, DataBar}

/// The Welford moving-window state — glib's `SigmaState` shape
/// (`glib/src/glib/bollinger.gleam:69-71`): `sigma_n` the number of closes in
/// the window, `sigma_mean` their running mean, `sigma_m2` the running sum of
/// squared deviations.
///
/// It is carried on `DataBar` (like `kdj_h` / `kdj_l`) and read off the
/// previous bar, so each bar is O(1) and the window is never materialised
/// (UC-63). It travels WHOLE — the recurrence adds and removes one observation
/// at a time, so the three numbers go together.
pub type SigmaState {
  SigmaState(sigma_n: Int, sigma_mean: Float, sigma_m2: Float)
}

/// The one artificial floor on the lower edge, as a FRACTION of the centre —
/// glib `bollinger.gleam:121`. A fraction (not a fixed constant) cannot invert
/// the band order at any price: the lower edge becomes `1e-6·bb_m`, below the
/// centre whatever the centre is, and the inner lines are convex blends of that
/// edge and the basis.
pub const band_floor_ratio: Float = 0.000001

/// THE BOLLLINGER STEP — one entrance, the bar in and the finished bar out.
///
///   `working_databar`  — the bar being worked;
///   `archived_databar` — the PREVIOUS bar, the one carrying the σ state this
///                       bar continues from (owner 2026-12-11, R94 §1.1);
///   `databar_dict`    — the settled bars, keyed by idx. Needed for ONE thing:
///                       the bar that LEAVES the σ window is further back than
///                       the previous bar (R93 §3.1.1 class B);
///   `settings`        — the indicator numbers, whole: which SMA is the
///                       centre, that line's window, and the width.
///
/// The centre is the SMA the config selects, read off the bar in hand, and the
/// σ window is that same line's window (glib `bollinger.gleam:165`). The seven
/// lines and the σ state are written onto the bar, which is where the next bar
/// reads them from.
pub fn band(
  working_databar: DataBar,
  archived_databar: Option(DataBar),
  databar_dict: Dict(Int, DataBar),
  settings: IndicatorNumbers,
) -> DataBar {
  // The centre and its window — TWO look-ups by the selected series, the way
  // glib does it (`sma_of(working, settings.sma_for_bbm)` +
  // `size_of(settings, settings.sma_for_bbm)`, glib `indicator.gleam:45` and
  // `bollinger.gleam:165`), but spelled out HERE instead of behind those two
  // helpers (owner 2026-12-12: *"我不可能说 sma_of, set_sma_of 这种烂名字"*).
  // No tuple: a pair of unnamed slots is the smell R103 bans.
  let bb_m = case settings.sma_for_bbm {
    SmaTiny -> working_databar.sma_tiny
    SmaSmall -> working_databar.sma_small
    SmaMedium -> working_databar.sma_medium
    SmaLarge -> working_databar.sma_large
    SmaHuge -> working_databar.sma_huge
  }
  let window_size = case settings.sma_for_bbm {
    SmaTiny -> settings.sma_tiny_window_size
    SmaSmall -> settings.sma_small_window_size
    SmaMedium -> settings.sma_medium_window_size
    SmaLarge -> settings.sma_large_window_size
    SmaHuge -> settings.sma_huge_window_size
  }
  // The carried state is the PREVIOUS bar's (glib `bollinger.gleam:166-169`).
  let previous_state = case archived_databar {
    Some(databar) ->
      SigmaState(databar.sigma_n, databar.sigma_mean, databar.sigma_m2)
    None -> SigmaState(0, 0.0, 0.0)
  }
  // The bar LEAVING the window is still read from the dict: it is further back
  // than the previous bar, and the window's own definition needs it.
  let leaving_close = case
    dict.get(databar_dict, working_databar.idx - window_size)
  {
    Ok(databar) -> Some(databar.close)
    Error(_) -> None
  }
  // Add the arriving close; when the window is full, subtract the one that left
  // (glib `bollinger.gleam:170-180`).
  let added_state = sigma_add(previous_state, working_databar.close)
  let state = case previous_state.sigma_n >= window_size {
    True -> {
      // The leaving bar is absent only when the invariant is broken (a gap in
      // the idx sequence). The fallback mirrors the pre-refactor behaviour
      // exactly — this bar's close stands in for the missing one — so the
      // numbers do not move (R93 §3.3: this change relocates where values are
      // READ, it must not alter what is computed).
      let leaving = case leaving_close {
        Some(value) -> value
        None -> working_databar.close
      }
      sigma_remove(added_state, leaving)
    }
    False -> added_state
  }
  // σ in price units over that window (glib `bollinger.gleam:181-184`). One
  // observation has no spread: the state is empty and σ is 0, so the lines
  // collapse onto the centre — the honest value, not a fallback (UC-50).
  let sigma = case state.sigma_n {
    0 -> 0.0
    _ ->
      result.unwrap(
        float.square_root(float.max(
          0.0,
          state.sigma_m2 /. int.to_float(state.sigma_n),
        )),
        0.0,
      )
  }
  // The seven lines (glib `bollinger.gleam:199-225`). The lower edge is floored
  // BEFORE the interpolation, so one floor suffices and
  // `l3 ≤ l2 ≤ l1 ≤ m ≤ u1 ≤ u2 ≤ u3` holds by construction. The inner lines
  // blend edge and basis at 0.382 / 0.618.
  let bb_u3 = bb_m +. settings.bb_multiplier *. sigma
  let raw_l3 = bb_m -. settings.bb_multiplier *. sigma
  // The floor is ordinary traffic, not a guard: the raw edge is at or below
  // zero on ~3% of glib's own bars (bollinger.gleam:205-206).
  let bb_l3 = case raw_l3 <=. 0.0 {
    True -> bb_m *. band_floor_ratio
    False -> raw_l3
  }
  DataBar(
    ..working_databar,
    bb_m: bb_m,
    bb_u3: bb_u3,
    bb_l3: bb_l3,
    bb_u2: 0.618 *. bb_u3 +. 0.382 *. bb_m,
    bb_u1: 0.382 *. bb_u3 +. 0.618 *. bb_m,
    bb_l1: 0.382 *. bb_l3 +. 0.618 *. bb_m,
    bb_l2: 0.618 *. bb_l3 +. 0.382 *. bb_m,
    sigma_n: state.sigma_n,
    sigma_mean: state.sigma_mean,
    sigma_m2: state.sigma_m2,
  )
}

/// Welford's one step: add one observation (glib `bollinger.sigma_add:123-130`).
fn sigma_add(state: SigmaState, x: Float) -> SigmaState {
  let next_n = state.sigma_n + 1
  let delta = x -. state.sigma_mean
  let next_mean = state.sigma_mean +. delta /. int.to_float(next_n)
  let delta2 = x -. next_mean
  SigmaState(next_n, next_mean, state.sigma_m2 +. delta *. delta2)
}

/// The exact inverse of `sigma_add(..)`: remove the observation that left the
/// window (glib `bollinger.sigma_remove:132-139`).
fn sigma_remove(state: SigmaState, x: Float) -> SigmaState {
  let next_n = state.sigma_n - 1
  let delta = x -. state.sigma_mean
  let next_mean = state.sigma_mean -. delta /. int.to_float(next_n)
  let delta2 = x -. next_mean
  SigmaState(next_n, next_mean, state.sigma_m2 -. delta *. delta2)
}
