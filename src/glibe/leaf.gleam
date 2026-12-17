//// The leaves — `YinLeaf` / `YangLeaf` and every function that builds or
//// reads one. Implements
//// `.planning/phases/02-domain-stream/02-02-PLAN.md`.
////
//// This module owns `DataLeaf` and the leaf's measurements: a function here
//// constructs a leaf, reads one of its three bars, or computes a value that
//// `timeframe.leaves(..)` writes onto `working_databar`.
//// `timeframe.leaves(..)` reads the
//// `Timeframe.growing_yin_leaf` / `growing_yang_leaf` fields, calls these
//// functions, and writes `yin_leaf_settled` / `yang_leaf_settled` and both
//// growing fields back onto the record. `timeframe.branches(..)` then reads
//// those two settled fields (R40 / R41). This module is upstream of
//// `glibe/timeframe` and never imports it (R50).
////
//// R1 (owner, verbatim): *"a structure doesn't have an end_bar unless it is
//// ended"* — `end_bar` is `Option(DataBar)`, `None` while the leaf grows.
//// R4 (owner, verbatim) names `growing_yin_leaf.start_bar.idx` as the one
//// comparison that recognises a `YangBranch`; `start_bar` is the bar this
//// module writes and `timeframe.branches(..)` reads. R6 (owner, verbatim):
//// *"closing is a length test, never a price test"* — `leaf_size(..)` counts
//// bars, it never compares two prices.
////
//// WHO READS THESE FUNCTIONS: `timeframe.leaves(..)` calls `next_yin_leaf(..)` /
//// `next_yang_leaf(..)` and writes the settled leaf into a field; `timeframe.branches(..)`
//// calls `leaf_size(..)` / `leaf_depth(..)` / `leaf_cma(..)` and `cma_value` to
//// measure the growing leaf and to write its numbers onto the
//// `working_databar` (R39). `timeframe.strategy(..)` reads the corner bar. Each
//// `todo as "..."` says what its body has to write (R19);
//// `gleam build --warnings-as-errors` reports each one until it is written.
////
//// R19 status (2026-11-23; updated 2026-12-09): 9 bodies filled —
//// `born_yin/born_yang`, `start_bar/end_bar/corner_bar` (DELETED 2026-12-05:
//// these were field wrappers, fields are read directly — see note below),
//// `leaf_size(..)` (R6 idx arithmetic), `cma_value` (R3 forward step),
//// `leaf_depth(..)` (the DEPTH of a leaf — corner to top; see its own note: the
//// SHARE form of it is an AI's choice, NOT owner's), and `leaf_cma(..)` (2026-11-23: the twin-mean fields `yin_leaf_cma` /
//// `yang_leaf_cma` now live on `DataBar`, so it reads them off the head; ported
//// from frozen glib `leaf.gleam:147-159`). Two remain: `next_yin_leaf(..)` /
//// `next_yang_leaf(..)` need the leaf-death/turn criterion that this skeleton's
//// `///` does not specify — a registered open point in
//// `docs/PENDING_DECISIONS.md` R.5, NOT invented here.
////
//// OWNER 2026-12-09 (R93 §3.3): this module no longer touches the dict at
//// all — `cma_recurrence` is GONE (it became a one-line wrapper around
//// `cma_value` once the previous mean arrived as an argument; two functions
//// with one job is the disease R88 names for field accessors) and `leaf_cma(..)`
//// takes the previous bar as an argument. The N_old = idx - start_idx
//// arithmetic (R3) is unchanged.

import gleam/int
import gleam/option.{type Option, None, Some}
import glibe/databar.{type DataBar, DataBar}

/// The three bars a leaf is: the bar it opened on, the last bar that
/// belonged to it (`None` until it has ended, R1), and the extreme that moves
/// while it grows. `timeframe.leaves(..)` writes all three; `timeframe.branches(..)`
/// reads `start_bar` for recognition (R4) and `corner_bar` for the branch's
/// own `start_bar` (R4 / R5).
pub type DataLeaf {
  /// A yin leaf. `timeframe.leaves(..)` holds it in `growing_yin_leaf`.
  YinLeaf(start_bar: DataBar, end_bar: Option(DataBar), corner_bar: DataBar)
  /// A yang leaf. `timeframe.leaves(..)` holds it in `growing_yang_leaf`.
  YangLeaf(start_bar: DataBar, end_bar: Option(DataBar), corner_bar: DataBar)
}

/// A yin leaf born on this bar. `timeframe.leaves(..)` calls it when
/// `growing_yin_leaf` is `None` and writes the result into that field. The
/// leaf starts and corners on that one whole bar and has no `end_bar` (R1).
pub fn born_yin(databar: DataBar) -> DataLeaf {
  YinLeaf(start_bar: databar, end_bar: None, corner_bar: databar)
}

/// A yang leaf born on this bar — the mirror of `born_yin(..)`.
/// `timeframe.leaves(..)` writes it into `growing_yang_leaf` (R1 / R2).
pub fn born_yang(databar: DataBar) -> DataLeaf {
  YangLeaf(start_bar: databar, end_bar: None, corner_bar: databar)
}

// The four bars of a DataLeaf (start_bar / end_bar / corner_bar) are FIELDS,
// read directly as `leaf.start_bar` etc. (owner 2026-12-05: they are fields,
// never accessor functions). Gleam allows field access on a multi-variant
// custom type when every variant carries that field; verified by gleam check.
// No accessor wrappers: a function that only returns a field is not Gleam.

/// How many bars this leaf spans. `timeframe.branches(..)` passes the bar in
/// hand because a growing leaf has no `end_bar` (R1), and compares this
/// count with `branch_exit_leaf_size` to close a branch (R5 / R6).
/// No price is read here.
pub fn leaf_size(leaf: DataLeaf, databar: DataBar) -> Int {
  // R6: a length test, never a price test; two idx subtracted, both ends
  // included. A growing leaf has no end_bar (R1), so the bar in hand is its
  // last bar. No walk of databar_dict.
  let DataBar(idx: start_idx, ..) = leaf.start_bar
  let end_bar_idx = case leaf.end_bar {
    Some(end_databar) -> {
      let DataBar(idx: end_idx, ..) = end_databar
      end_idx
    }
    None -> databar.idx
  }
  end_bar_idx - start_idx + 1
}

/// The leaf's own magnitude, read off `start_bar` and `corner_bar` — corner to
/// top. Owner's question for it: *"how 'deep' they are? (corner to top)"*
/// (glib `leaf.gleam:53` quotes it, [user 2026-10-02]); which end is the top
/// follows from leaf law 3 — a yin leaf's top is its start (the corner is the
/// low), a yang leaf's top is its corner.
///
/// **It is a FUNCTION, not a field** (owner 2026-12-16: *"如果说的是叶子自身的幅度，
/// 并且如果是function而不是field，就可以保留"*). Checked against glib: there is
/// no `depth` field on `DataBar` there either, and `glib/census.gleam:15` says
/// it outright — *"number below is a Gleam call: `leaf.leaf_depth(..)`,
/// `branch.branch_size(..)`"* ⇒ the depth is computed from the leaf's two bars, not
/// carried on a bar.
///
/// **The SHARE form (a fraction of the top) is not the owner's** — glib gives a
/// reason for it but no quotation, and glibe's earlier note called it "R3
/// (owner verbatim)", which was wrong: R3 (`docs/RULINGS.md:34`) is *"CMA 当然
/// 同样是选定均线的均值呀"* — about the CMA, not the depth. Owner 2026-12-16:
/// *"leaf_depth 是什么，他不在我设计之中."* ⇒ **the form is UNDECIDED**; see
/// `docs/ISSUE-2026-12-15-metric-layer-detour.md` §8.6.
///
/// **The application layer that would read it is MISSING** (owner 2026-12-16:
/// *"暂时无应用，说明本来有，但是后来重写遗漏了应用"*) — glib had a web/dashboard
/// layer that read these measurements; glibe is a rewrite whose application
/// layer was left out ⇒ the reader exists in the design but not yet in the tree.
pub fn leaf_depth(leaf: DataLeaf) -> Float {
  // R3: the top of a yin leaf is its start (the corner is the low); a yang
  // leaf mirrors it. Both are read off the two bars the leaf already names,
  // so nothing walks a series. A share, not a difference, so a 100-dollar
  // leaf sits next to a 60,000-dollar one.
  case leaf {
    YinLeaf(start_bar:, corner_bar:, ..) -> {
      let DataBar(sma_tiny: start_sma_tiny, ..) = start_bar
      let DataBar(sma_tiny: corner_sma_tiny, ..) = corner_bar
      { start_sma_tiny -. corner_sma_tiny } /. start_sma_tiny
    }
    YangLeaf(start_bar:, corner_bar:, ..) -> {
      let DataBar(sma_tiny: start_sma_tiny, ..) = start_bar
      let DataBar(sma_tiny: corner_sma_tiny, ..) = corner_bar
      { corner_sma_tiny -. start_sma_tiny } /. corner_sma_tiny
    }
  }
}

/// One step of a leaf's running mean (R3). Owner 2026-12-09 (R93 §3.3): the
/// history is prepared by the caller (`timeframe`), so this function takes the
/// previous bar's mean AS A VALUE and never looks in the dict.
///
/// **The former `cma_recurrence` is gone** (owner 2026-12-09): after the
/// previous mean became an argument, it was a one-line wrapper around
/// `cma_value` — two functions with one job is the same disease R88 names for
/// field accessors. `leaf_cma(..)` calls `cma_value` directly.
///
/// A leaf born on this bar returns that bar's own raw value, never a zero
/// sentinel (R3).
/// The leaf's running mean on this bar, of the selected moving average and
/// NOT of the price (R3, owner, verbatim: *"CMA 当然同样是选定均线的均值
/// 呀"*). `timeframe.leaves(..)` calls it for both growing twins and writes
/// the result onto `working_databar` (R39).
///
/// Owner 2026-12-09 (R93 §3.3): the previous bar comes in AS AN ARGUMENT —
/// this module does not look in the dict. `previous_databar` is the bar before
/// the one in hand (`None` when there is none).
pub fn leaf_cma(
  databar: DataBar,
  archived_databar: Option(DataBar),
  leaf: DataLeaf,
) -> Float {
  // R3: the twin of the SAME polarity carries the previous mean; the raw
  // value averaged is the selected MA (sma_tiny), never the price. Ported from
  // the frozen glib leaf.gleam:147-159. A leaf born this bar returns its own MA.
  //
  // Owner 2026-12-15 (R101): the arithmetic that used to sit in `cma_value`
  // is HERE — it was a layer that took the bar apart into three numbers, did
  // the mean, and handed the number back for the caller to put into a bar.
  //
  // The PARAMETER is `archived_databar` because that IS what it is: the bar
  // `Timeframe.archived_databar` holds (owner 2026-12-13). The RETURN is the
  // mean itself — the timeframe step writes it onto the bar, because R41 says
  // a pipe step's shape is `fn(Timeframe) -> Timeframe` and the bar is the
  // `working_databar` FIELD (never a bar passed along the pipe).
  let cma_of_previous_bar: fn(DataBar) -> Float = case leaf {
    YinLeaf(_, _, _) -> fn(databar: DataBar) { databar.yin_leaf_cma }
    YangLeaf(_, _, _) -> fn(databar: DataBar) { databar.yang_leaf_cma }
  }
  let previous_mean = case archived_databar {
    Some(archived_bar) -> Some(cma_of_previous_bar(archived_bar))
    None -> None
  }
  let DataBar(idx: idx, ..) = databar
  let held = idx - leaf.start_bar.idx
  case held {
    0 -> databar.sma_tiny
    _ ->
      case previous_mean {
        None -> databar.sma_tiny
        Some(previous) -> {
          let numerator = previous *. int.to_float(held) +. databar.sma_tiny
          let denominator = int.to_float(held + 1)
          numerator /. denominator
        }
      }
  }
}

/// One bar of a yin leaf's life. `timeframe.leaves(..)` reads
/// `growing_yin_leaf` and `working_databar`, then writes both returned
/// values back: `yin_leaf_settled` into `yin_leaf_settled`, `growing_yin_leaf`
/// into `growing_yin_leaf`. `yin_leaf_settled` is `Some` only on the bar the
/// leaf dies; `previous_databar` is the last bar that belonged to the old
/// leaf, because the killing bar belongs to the newborn (R1 / R5).
pub fn next_yin_leaf(
  databar: DataBar,
  leaf: DataLeaf,
  previous_databar: DataBar,
) -> #(Option(DataLeaf), DataLeaf) {
  // Frozen glib `leaf.gleam:212-223` (leaf law 3): a yin leaf dies on a new
  // HIGH sma_tiny above its OWN start (the threshold is read off the bar the
  // leaf holds, no list walked). It settles ending at `previous_databar` —
  // the killing bar belongs to the newborn, which starts and corners on it.
  case databar.sma_tiny >. leaf.start_bar.sma_tiny {
    True -> #(
      Some(YinLeaf(leaf.start_bar, Some(previous_databar), leaf.corner_bar)),
      YinLeaf(databar, None, databar),
    )
    // Otherwise the leaf lives on: a new LOW moves the corner, else the corner
    // is held. Start never moves while the leaf is alive.
    False ->
      case databar.sma_tiny <. leaf.corner_bar.sma_tiny {
        True -> #(None, YinLeaf(leaf.start_bar, None, databar))
        False -> #(None, YinLeaf(leaf.start_bar, None, leaf.corner_bar))
      }
  }
}

/// The mirror of `next_yin_leaf(..)` for a yang leaf. `timeframe.leaves(..)` writes
/// the two returned values into `yang_leaf_settled` / `growing_yang_leaf`
/// (R2); `previous_databar` has the same owner as there (R1 / R5).
pub fn next_yang_leaf(
  databar: DataBar,
  leaf: DataLeaf,
  previous_databar: DataBar,
) -> #(Option(DataLeaf), DataLeaf) {
  // Frozen glib `leaf.gleam:236-246` — the polarity mirror: a yang leaf dies
  // on a new LOW sma_tiny below its own start and corners on a new HIGH.
  case databar.sma_tiny <. leaf.start_bar.sma_tiny {
    True -> #(
      Some(YangLeaf(leaf.start_bar, Some(previous_databar), leaf.corner_bar)),
      YangLeaf(databar, None, databar),
    )
    False ->
      case databar.sma_tiny >. leaf.corner_bar.sma_tiny {
        True -> #(None, YangLeaf(leaf.start_bar, None, databar))
        False -> #(None, YangLeaf(leaf.start_bar, None, leaf.corner_bar))
      }
  }
}
