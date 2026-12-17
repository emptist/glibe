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
//// <**human:kdj计算你对比过glib吗？指出几个问题：
//// 1）没有利用 archived_databar 
//// 2) databar 有没有存 rsv？应该存，glib如果按照我要求做的，就必定存了 
//// 3) 其他计算过程我没细看, 只要记住不需要分别查询最高、最低，因为可以一次性递归解决
//// 
//// 没有利用 archived_databar 这个问题，在计算其他指标时，是否同样存在？
//// **>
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
import gleam/option.{type Option, None, Some}
import glibe/config.{type IndicatorNumbers}
import glibe/databar.{type DataBar, DataBar}
import glibe/sma

/// KDJ on the working databar, ported from glib `kdj.gleam:15-72`: RSV from
/// cached extremes (amortised O(1); the window is fetched once only when the
/// leaving databar WAS an extreme), then K/D/J rolling with one alpha seeded
/// at 50, then M: the O(1) rolling mean of this bar's freshly computed K over
/// `kdj_m_period`.
///
/// Owner 2026-12-09 (R93 §3.3): the previous bar's K / D come in as VALUES
/// (the caller prepares them); the arithmetic is the pure `kdj_value(..)` and the
/// pure `sma.sma_value(..)`. The window's extremes are still computed here, because
/// the amortised rescan needs the whole idx RANGE (R93 §3.1.1 class C) —
/// that one is the algorithm's own requirement, not a convenience lookup.
pub fn kdj_stream(
  working_databar: DataBar,
  previous_databar: Option(DataBar),
  databar_dict: Dict(Int, DataBar),
  settings: IndicatorNumbers,
) -> DataBar {
  kdj_stream_with(
    working_databar,
    previous_databar,
    databar_dict,
    settings,
    previous_kdj(previous_databar),
  )
}

/// The previous bar's K and D. Owner 2026-12-11 (R94 §1.1): the previous bar
/// is HANDED IN (the `timeframe` layer holds it in `archived_databar`) — this
/// function does not look it up. `None` when there is no previous bar — the
/// oscillator then seeds K and D at 50.
fn previous_kdj(
  previous_databar: Option(DataBar),
) -> #(Option(Float), Option(Float)) {
  case previous_databar {
    Some(databar) -> #(Some(databar.k), Some(databar.d))
    None -> #(None, None)
  }
}

/// The oscillator, given the previous bar's K and D.
pub fn kdj_stream_with(
  working_databar: DataBar,
  previous_databar: Option(DataBar),
  databar_dict: Dict(Int, DataBar),
  settings: IndicatorNumbers,
  previous: #(Option(Float), Option(Float)),
) -> DataBar {
  let #(kdj_h, kdj_h_idx, kdj_l, kdj_l_idx) =
    rsv_extrema(
      working_databar,
      previous_databar,
      databar_dict,
      settings.kdj_window_size,
    )
  let alpha = 1.0 /. int.to_float(settings.kdj_k_period)
  let #(rsv, k, d, j) =
    kdj_value(
      working_databar.close,
      kdj_h,
      kdj_l,
      previous.0,
      previous.1,
      alpha,
    )
  // K/D/J/RSV are written BEFORE M, because M reads this bar's freshly
  // computed K (glib kdj.gleam:46-63). M is the rolling mean of K over
  // kdj_m_period, the same O(1) `sma.sma_value(..)` recurrence — no array mean, no
  // window walk.
  //
  // The LEAVING bar (the K that drops out of a full M window) is the one
  // thing this still reads from the dict (R93 §3.1.1 class B — it is further
  // back than the previous bar, and the window's own definition needs it).
  let leaving_k = case
    dict.get(databar_dict, working_databar.idx - settings.kdj_m_period)
  {
    Ok(leaving_databar) -> Some(leaving_databar.k)
    Error(_) -> None
  }
  let m =
    sma.sma_value(
      k,
      case previous_databar {
        Some(previous) -> Some(previous.m)
        None -> None
      },
      working_databar.idx,
      leaving_k,
      settings.kdj_m_period,
    )
  let kdj_databar = DataBar(..working_databar, k: k, d: d, j: j, rsv: rsv, m: m)
  DataBar(
    ..kdj_databar,
    kdj_h: kdj_h,
    kdj_h_idx: kdj_h_idx,
    kdj_l: kdj_l,
    kdj_l_idx: kdj_l_idx,
  )
}

/// THE PURE STEP of the KDJ oscillator (owner 2026-12-09, R93 §3.3): the
/// arithmetic takes the values it needs as ARGUMENTS and never looks in the
/// dict. The window's extremes are prepared by the caller (`timeframe`), which
/// is the one layer that knows about history.
///
///   `high`      — this bar's high;
///   `close`     — this bar's close;
///   `kdj_h`     — the window's highest high (prepared by the caller);
///   `kdj_l`     — the window's lowest low (prepared by the caller);
///   `previous_k`— the previous bar's K, `None` when nothing is settled;
///   `previous_d`— the previous bar's D, `None` when nothing is settled;
///   `alpha`     — the smoothing factor `1 / kdj_k_period`.
///
/// This bar's own `high` / `low` are NOT arguments: the window's extremes
/// already carry what RSV needs (the extremes are the max/min over the window,
/// which includes this bar). Passing them again would be a dead argument
/// (R93 §3.3: no dead parameters).
///
/// Returns RSV, K, D and J. M is NOT here: M is a moving mean of K, which is
/// the O(1) `sma.sma_value(..)` recurrence — the caller runs it with this bar's K.
///
/// **RSV is returned, not discarded** (owner 2026-12-11, R94 §1.2): *"databar
/// 有没有存 rsv？应该存，glib如果按照我要求做的，就必定存了"* — the RSV is a
/// measurement the model owns, so it goes onto the bar.
pub fn kdj_value(
  close: Float,
  kdj_h: Float,
  kdj_l: Float,
  previous_k: Option(Float),
  previous_d: Option(Float),
  alpha: Float,
) -> #(Float, Float, Float, Float) {
  // A flat window is not an error — RSV is the conventional neutral 50 (glib
  // `kdj.gleam:29`).
  //
  // Owner 2026-12-16: the guard used to be `kdj_h -. kdj_l <=. 0.0001` — an
  // ABSOLUTE threshold, so it treated "very nearly flat" as "flat" and
  // silently replaced a quotient that IS defined with the neutral 50; and it
  // does not scale (0.0001 is 1% of a 0.01-priced asset, 0.00001% of a
  // 1000-priced one).
  //
  // Gleam answers the real question: division by zero is not an error in Gleam
  // (it yields 0.0 — the `gleam/float` docs, "Division by zero"), and
  // `float.divide` returns a `Result`, so the only thing to ask is whether
  // the quotient is DEFINED.
  //
  // The plain formula is safe however small the denominator gets: `close` is
  // always inside `[kdj_l, kdj_h]` (they are the window's min and max, and the
  // window includes the bar in hand), so the quotient stays in [0, 1] and the
  // RSV in [0, 100].
  //
  // glib is frozen and got this wrong; owner 2026-12-16: *"已经冻结的项目glib也
  // 可以犯错，所以你按照正确的去做就对了。"*
  let rsv = case float.divide(close -. kdj_l, kdj_h -. kdj_l) {
    Ok(quotient) -> quotient *. 100.0
    Error(_) -> 50.0
  }
  let previous_k_value = case previous_k {
    Some(value) -> value
    None -> 50.0
  }
  let previous_d_value = case previous_d {
    Some(value) -> value
    None -> 50.0
  }
  let k = { 1.0 -. alpha } *. previous_k_value +. alpha *. rsv
  let d = { 1.0 -. alpha } *. previous_d_value +. alpha *. k
  let j = 3.0 *. k -. 2.0 *. d
  #(rsv, k, d, j)
}

/// The cached highest-high / lowest-low of the window ending at
/// `working_databar` and the idx of each (glib `kdj.gleam:79-114`). If the bar
/// leaving the window is not a cached extreme, only the new databar is folded
/// in; if it is, the window is fetched once with `batch_window(..)`.
///
/// Owner 2026-12-11 (R94 §1.1): the PREVIOUS bar comes in as an argument
/// (`archived_databar`, held by the `timeframe` layer) — this function does
/// not look it up. The dict is still needed for ONE thing only: the window
/// RESCAN needs the whole idx RANGE (R93 §3.1.1 class C — that is the
/// algorithm's own requirement, not a convenience lookup).
fn rsv_extrema(
  working_databar: DataBar,
  previous_databar: Option(DataBar),
  databar_dict: Dict(Int, DataBar),
  kdj_window_size: Int,
) -> #(Float, Int, Float, Int) {
  // The cached state is the previous bar's.
  let #(cached_kdj_h, cached_kdj_h_idx, cached_kdj_l, cached_kdj_l_idx) = case
    previous_databar
  {
    Some(databar) -> #(
      databar.kdj_h,
      databar.kdj_h_idx,
      databar.kdj_l,
      databar.kdj_l_idx,
    )
    None -> #(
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
/// settled databars before it (glib `kdj.gleam:119-139`, `batch_window(..)`).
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
