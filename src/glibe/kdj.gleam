//// The KDJ oscillator — K, D, J and M. Implements
//// `.planning/phases/02-domain-stream/02-02-PLAN.md` Task 3.
////
//// WHY THIS IS ITS OWN MODULE (owner 2026-11-23: *"他的补充完全是敷衍，所以
//// 全部塞进不应该塞进去的模块，而不去新建应该用的模块"*): frozen glib has
//// `kdj.gleam` as a separate file and this content was sitting inside
//// `timeframe.gleam`. NAMING.md 1.19 / 1.20 (one class, one module) and R50
//// (one module, one ownership relation) put the oscillator with the four
//// lines it writes and the cached extremes it carries.
////
//// It reads `DataBar`'s KDJ fields and writes them back; it depends on
//// `databar.gleam` and `sma.gleam` only — M is the same O(1) streaming mean
//// the SMA series use, so the recurrence is shared, not copied.
////
//// R19 status: bodies moved verbatim from `timeframe.gleam` (2026-11-23) —
//// the arithmetic is unchanged, only the module changed.
////
//// PHASE 10 / S1 (owner 2026-11-28, `DICT-REFACTOR-ANALYSIS:60-65`): the
//// settled bars are `Dict(Int, DataBar)` keyed by `DataBar.idx`. Cached K/D/J
//// state is read at `working_databar.idx - 1`; the leaving databar that
//// forces a window refresh is at `working_databar.idx - kdj_window_size`;
//// the refresh visits idx `working_databar.idx - size + 1` through
//// `working_databar.idx - 1`. Amortised O(1) still holds: the window is
//// fetched only when a cached extreme leaves, never per bar.

import gleam/dict.{type Dict}
import gleam/float
import gleam/int
import glibe/config.{type IndicatorNumbers}
import glibe/databar.{type DataBar, DataBar}
import glibe/sma

/// KDJ on the working databar, ported from glib `kdj.gleam:15-72`: RSV from
/// cached extremes (amortised O(1); the window is fetched once only when the
/// leaving databar WAS an extreme), then K/D/J rolling with one alpha seeded
/// at 50, then M: the O(1) rolling mean of this bar's freshly computed K over
/// `kdj_m_period`.
/// Phase 10 S1: `databar_dict` is keyed by idx; cached extremes come from
/// `working_databar.idx - 1` (the old list head), K's streaming mean from the
/// same dict via `sma.sma_stream` (DICT-REFACTOR-ANALYSIS:60,62).
pub fn kdj_stream(
  working_databar: DataBar,
  databar_dict: Dict(Int, DataBar),
  settings: IndicatorNumbers,
) -> DataBar {
  let #(kdj_h, kdj_h_idx, kdj_l, kdj_l_idx) =
    rsv_extrema(working_databar, databar_dict, settings.kdj_window_size)
  let rsv = case kdj_h -. kdj_l <=. 0.0001 {
    True -> 50.0
    False -> { working_databar.close -. kdj_l } /. { kdj_h -. kdj_l } *. 100.0
  }
  let alpha = 1.0 /. int.to_float(settings.kdj_k_period)
  let #(kdj_k, kdj_d) = case dict.get(databar_dict, working_databar.idx - 1) {
    Ok(databar) -> #(databar.k, databar.d)
    Error(_) -> #(50.0, 50.0)
  }
  let k = { 1.0 -. alpha } *. kdj_k +. alpha *. rsv
  let d = { 1.0 -. alpha } *. kdj_d +. alpha *. k
  let j = 3.0 *. k -. 2.0 *. d
  // K/D/J are written BEFORE M, because M reads this bar's freshly computed K
  // (glib kdj.gleam:46-63). M is the rolling mean of K over kdj_m_period, the
  // same O(1) sma_stream recurrence — no array mean, no window walk.
  let kdj_databar =
    DataBar(..working_databar, k: k, d: d, j: j)
    |> sma.sma_stream(
      databar_dict,
      settings.kdj_m_period,
      fn(databar) { databar.k },
      fn(databar) { databar.m },
      fn(databar, mean_value) { DataBar(..databar, m: mean_value) },
    )
  DataBar(
    ..kdj_databar,
    kdj_h: kdj_h,
    kdj_h_idx: kdj_h_idx,
    kdj_l: kdj_l,
    kdj_l_idx: kdj_l_idx,
  )
}

/// The cached highest-high / lowest-low of the window ending at
/// `working_databar` and the idx of each (glib `kdj.gleam:79-114`). If the bar
/// leaving the window is not a cached extreme, only the new databar is folded
/// in; if it is, the window is fetched once with `batch_window`.
fn rsv_extrema(
  working_databar: DataBar,
  databar_dict: Dict(Int, DataBar),
  kdj_window_size: Int,
) -> #(Float, Int, Float, Int) {
  // Phase 10 S1: the cached state is the previous bar at idx - 1.
  let #(cached_kdj_h, cached_kdj_h_idx, cached_kdj_l, cached_kdj_l_idx) = case
    dict.get(databar_dict, working_databar.idx - 1)
  {
    Ok(databar) -> #(
      databar.kdj_h,
      databar.kdj_h_idx,
      databar.kdj_l,
      databar.kdj_l_idx,
    )
    Error(_) -> #(
      working_databar.high,
      working_databar.idx,
      working_databar.low,
      working_databar.idx,
    )
  }
  // Phase 10 S1: same idx as the list version; only the carrier changed
  // (DICT-REFACTOR-ANALYSIS:62).
  let leaving_databar_idx = working_databar.idx - kdj_window_size
  case
    leaving_databar_idx == cached_kdj_h_idx
    || leaving_databar_idx == cached_kdj_l_idx
  {
    True -> batch_window(working_databar, databar_dict, kdj_window_size)
    False -> {
      let kdj_h_idx = case working_databar.high >. cached_kdj_h {
        True -> working_databar.idx
        False -> cached_kdj_h_idx
      }
      let kdj_l_idx = case working_databar.low <. cached_kdj_l {
        True -> working_databar.idx
        False -> cached_kdj_l_idx
      }
      #(
        float.max(cached_kdj_h, working_databar.high),
        kdj_h_idx,
        float.min(cached_kdj_l, working_databar.low),
        kdj_l_idx,
      )
    }
  }
}

/// The window's extrema: the databar in hand plus the `kdj_window_size - 1`
/// settled databars before it (glib `kdj.gleam:119-139`, `batch_window`).
/// Phase 10 S1: the old `list.take(..., size - 1)` becomes the contiguous idx
/// range `working_databar.idx - size + 1 .. working_databar.idx - 1`
/// (DICT-REFACTOR-ANALYSIS:64-65). O(kdj_window_size) only when a cached
/// extreme left the window — the amortised path, not a per-bar full recompute.
fn batch_window(
  working_databar: DataBar,
  databar_dict: Dict(Int, DataBar),
  kdj_window_size: Int,
) -> #(Float, Int, Float, Int) {
  fold_window(
    databar_dict,
    working_databar.idx - kdj_window_size + 1,
    working_databar.idx - 1,
    #(
      working_databar.high,
      working_databar.idx,
      working_databar.low,
      working_databar.idx,
    ),
  )
}

/// Walk the contiguous idx range once, folding each databar into the extrema.
/// The `Error` arm is unreachable while idx starts at 0 and every archived bar
/// is keyed by its own idx; skipping a missing key keeps the function total
/// (core §7) instead of panicking.
fn fold_window(
  databar_dict: Dict(Int, DataBar),
  idx: Int,
  end_idx: Int,
  extrema: #(Float, Int, Float, Int),
) -> #(Float, Int, Float, Int) {
  case idx > end_idx {
    True -> extrema
    False -> {
      let folded = case dict.get(databar_dict, idx) {
        Ok(databar) -> fold_extrema(extrema, databar)
        Error(_) -> extrema
      }
      fold_window(databar_dict, idx + 1, end_idx, folded)
    }
  }
}

/// One databar folded into the running high/low and their idx (the body of
/// glib's `list.fold` lambda, unchanged).
fn fold_extrema(
  extrema: #(Float, Int, Float, Int),
  databar: DataBar,
) -> #(Float, Int, Float, Int) {
  let kdj_h_idx = case databar.high >. extrema.0 {
    True -> databar.idx
    False -> extrema.1
  }
  let kdj_l_idx = case databar.low <. extrema.2 {
    True -> databar.idx
    False -> extrema.3
  }
  #(
    float.max(extrema.0, databar.high),
    kdj_h_idx,
    float.min(extrema.2, databar.low),
    kdj_l_idx,
  )
}
