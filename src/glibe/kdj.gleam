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
//// state is read from `archived_databar` (R110); the leaving databar that
//// forces a window refresh is at `working_databar.idx - kdj_window_size`
//// (the window's far end, class B); the refresh visits idx
//// `working_databar.idx - size + 1` through `working_databar.idx - 1`.
//// Amortised O(1) holds: the window is revisited only when a cached extreme
//// leaves, never per bar.

import gleam/dict.{type Dict}
import gleam/float
import gleam/int
import gleam/option.{type Option, None, Some}
import glibe/config.{type IndicatorNumbers}
import glibe/databar.{type DataBar, DataBar}
import glibe/sma

/// KDJ's intermediate window-extrema state (R103 `Kdj ⇒ KdjHelper`, R114 定名,
/// R21 构造子全名). Replaces the former four-element float/int 4-tuple:
/// named fields instead of positional `.0/.1/.2/.3` slots.
/// READS: `rsv_extrema` (cached previous state), `fold_extrema` (fold step).
/// WRITES: built and folded ONLY inside `kdj` module, then its four fields are
/// written back onto `DataBar`'s `kdj_h`/`kdj_h_idx`/`kdj_l`/`kdj_l_idx`.
pub type KdjHelper {
  KdjHelper(kdj_h: Float, kdj_h_idx: Int, kdj_l: Float, kdj_l_idx: Int)
}

/// The class C window-rescan range and its source dict (R93 §3.1.1 class C,
/// R107 record instead of separate dict/start/end arguments).
/// Used ONLY on the amortised rescan path when a cached extreme leaves.
pub type KdjWindow {
  KdjWindow(databar_dict: Dict(Int, DataBar), start_idx: Int, end_idx: Int)
}

/// KDJ on the working databar, ported from glib `kdj.gleam:15-72`: RSV from
/// the cached extremes (amortised O(1); the window is fetched once only when
/// the leaving databar WAS an extreme), then K / D / J rolling with one alpha
/// seeded at 50, then M: the O(1) rolling mean of this bar's freshly computed K
/// over `kdj_m_period`.
///
/// **ONE entrance** (owner 2026-12-15, R101 batch 2): `kdj_stream(..)` takes
/// the bar in hand, the previous bar and the settled bars, and hands back the
/// FINISHED bar — no bar taken apart into numbers on the way, and no
/// half-finished oscillator passed around.
///
/// glib's shape is one function: `kdj(working, databar_list, settings)` hands
/// back the FINISHED bar (`glib/src/glib/kdj.gleam:15-72`). glibe changes only
/// the CARRIER: the previous bar is handed in as `archived_databar` (owner
/// 2026-12-11, R94 §1.1) instead of being dug out of a list, and the settled
/// bars are a `Dict` keyed by idx.
///
/// The dict is still needed for ONE thing: the window RESCAN needs the whole
/// idx RANGE (R93 §3.1.1 class C — the algorithm's own requirement, not a
/// convenience lookup). The LEAVING bar of the M window is read from it too
/// (class B — it is further back than the previous bar).
pub fn kdj_stream(
  working_databar: DataBar,
  archived_databar: Option(DataBar),
  databar_dict: Dict(Int, DataBar),
  settings: IndicatorNumbers,
) -> DataBar {
  let extrema =
    rsv_extrema(
      working_databar,
      archived_databar,
      databar_dict,
      settings.kdj_window_size,
    )
  let alpha = 1.0 /. int.to_float(settings.kdj_k_period)
  // RSV: the quotient of the window's range. A flat window is not an error —
  // RSV is the conventional neutral 50, the DEFINED value of an undefined
  // quotient (idib), not an invented default.
  //
  // Owner 2026-12-16: the guard used to be `kdj_h -. kdj_l <=. 0.0001` — an
  // ABSOLUTE threshold, so it treated "very nearly flat" as "flat" and
  // silently replaced a quotient that IS defined with the neutral 50; and it
  // does not scale (0.0001 is 1% of a 0.01-priced asset and 0.00001% of a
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
  let rsv = case
    float.divide(
      working_databar.close -. extrema.kdj_l,
      extrema.kdj_h -. extrema.kdj_l,
    )
  {
    Ok(quotient) -> quotient *. 100.0
    Error(_) -> 50.0
  }
  // K and D: one alpha, seeded at the neutral 50. idib wins over ibOptions: D
  // is smoothed with the SAME alpha as K, not a separate 1/2 (glib
  // `kdj.gleam:37-45`). The previous bar's K / D are read off the archived
  // bar — the one that carries them.
  let k =
    { 1.0 -. alpha }
    *. {
      case archived_databar {
        Some(bar) -> bar.k
        None -> 50.0
      }
    }
    +. alpha
    *. rsv
  let d =
    { 1.0 -. alpha }
    *. {
      case archived_databar {
        Some(bar) -> bar.d
        None -> 50.0
      }
    }
    +. alpha
    *. k
  let j = 3.0 *. k -. 2.0 *. d
  // M: the plain mean of the last `kdj_m_period` K values, carried as `m` by
  // the general SMA recurrence over `k` — add the arriving `k`, subtract the
  // one that left. No mean of an array (UC-64). The previous bar's `m` is the
  // carried mean; the window is the bar in hand plus the `kdj_m_period - 1`
  // before it, exactly as the SMA series.
  //
  // The recurrence is `sma.sma(..)` — the SAME one the five series run, over
  // `k` this time (glib `kdj.gleam:56` calls `sma.sma(..)` the same way).
  // The bar LEAVING the window is read from the dict inside it (R93 §3.1.1
  // class B — further back than the previous bar, and the window's own
  // definition needs it).
  let computed_databar =
    DataBar(
      ..working_databar,
      k: k,
      d: d,
      j: j,
      rsv: rsv,
      kdj_h: extrema.kdj_h,
      kdj_h_idx: extrema.kdj_h_idx,
      kdj_l: extrema.kdj_l,
      kdj_l_idx: extrema.kdj_l_idx,
    )
  sma.sma(
    computed_databar,
    archived_databar,
    databar_dict,
    settings.kdj_m_period,
    fn(databar) { databar.k },
    fn(databar) { databar.m },
    fn(databar, value) { DataBar(..databar, m: value) },
  )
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
  archived_databar: Option(DataBar),
  databar_dict: Dict(Int, DataBar),
  kdj_window_size: Int,
) -> KdjHelper {
  // The cached state is the previous bar's (read off DataBar's own fields).
  let cached = case archived_databar {
    Some(databar) ->
      KdjHelper(
        kdj_h: databar.kdj_h,
        kdj_h_idx: databar.kdj_h_idx,
        kdj_l: databar.kdj_l,
        kdj_l_idx: databar.kdj_l_idx,
      )
    None ->
      KdjHelper(
        kdj_h: working_databar.high,
        kdj_h_idx: working_databar.idx,
        kdj_l: working_databar.low,
        kdj_l_idx: working_databar.idx,
      )
  }
  // Phase 10 S1: same idx as the list version; only the carrier changed
  // (DICT-REFACTOR-ANALYSIS:62).
  let leaving_databar_idx = working_databar.idx - kdj_window_size
  case
    leaving_databar_idx == cached.kdj_h_idx
    || leaving_databar_idx == cached.kdj_l_idx
  {
    True ->
      batch_window(
        working_databar,
        KdjWindow(
          databar_dict: databar_dict,
          start_idx: working_databar.idx - kdj_window_size + 1,
          end_idx: working_databar.idx - 1,
        ),
      )
    False -> {
      let kdj_h_idx = case working_databar.high >. cached.kdj_h {
        True -> working_databar.idx
        False -> cached.kdj_h_idx
      }
      let kdj_l_idx = case working_databar.low <. cached.kdj_l {
        True -> working_databar.idx
        False -> cached.kdj_l_idx
      }
      KdjHelper(
        kdj_h: float.max(cached.kdj_h, working_databar.high),
        kdj_h_idx: kdj_h_idx,
        kdj_l: float.min(cached.kdj_l, working_databar.low),
        kdj_l_idx: kdj_l_idx,
      )
    }
  }
}

/// The window's extrema: the databar in hand plus the `kdj_window_size - 1`
/// settled databars before it (glib `kdj.gleam:119-139`, `batch_window(..)`).
/// The idx range is already carried by `window` (`start_idx`..`end_idx`,
/// assembled in `rsv_extrema`). Amortised O(kdj_window_size) only when a
/// cached extreme left the window — never a per-bar full recompute.
fn batch_window(working_databar: DataBar, window: KdjWindow) -> KdjHelper {
  fold_window(
    window,
    KdjHelper(
      kdj_h: working_databar.high,
      kdj_h_idx: working_databar.idx,
      kdj_l: working_databar.low,
      kdj_l_idx: working_databar.idx,
    ),
  )
}

/// Walk `window` once from `start_idx` to `end_idx`, folding each databar into
/// the extrema. The `Error` arm is unreachable while idx starts at 0 and every
/// archived bar is keyed by its own idx; skipping a missing key keeps the
/// function total instead of panicking. Tail-recursive with record update.
fn fold_window(window: KdjWindow, extrema: KdjHelper) -> KdjHelper {
  case window.start_idx > window.end_idx {
    True -> extrema
    False -> {
      let folded = case dict.get(window.databar_dict, window.start_idx) {
        Ok(databar) -> fold_extrema(extrema, databar)
        Error(_) -> extrema
      }
      fold_window(KdjWindow(..window, start_idx: window.start_idx + 1), folded)
    }
  }
}

/// One databar folded into the running high/low and their idx (the body of
/// glib's `list.fold` lambda, unchanged arithmetic; named record fields).
fn fold_extrema(extrema: KdjHelper, databar: DataBar) -> KdjHelper {
  let kdj_h_idx = case databar.high >. extrema.kdj_h {
    True -> databar.idx
    False -> extrema.kdj_h_idx
  }
  let kdj_l_idx = case databar.low <. extrema.kdj_l {
    True -> databar.idx
    False -> extrema.kdj_l_idx
  }
  KdjHelper(
    kdj_h: float.max(extrema.kdj_h, databar.high),
    kdj_h_idx: kdj_h_idx,
    kdj_l: float.min(extrema.kdj_l, databar.low),
    kdj_l_idx: kdj_l_idx,
  )
}
