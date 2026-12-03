//// The `Timeframe` type and ALL of its functions, in ONE module. Implements
//// `.planning/phases/02-domain-stream/02-01-PLAN.md`.
////
//// R42 (owner, verbatim): *"timeframe.gleam 定义 Timeframe type以及相关的
//// fn，你那个是什么鬼东西"* — a separate `engine.gleam` was an invented
//// mechanism module; there is none here. This file holds the record and
//// every transition of it.
////
//// READS: `SourceBar`, `SourceBarRejection`, `DataBar`, `DataLeaf`,
//// `DataBranch`. (No `Interval` param since the 2026-11-21 二选一 — the
//// closed `SourceBar` variant is the interval's one type source.)
//// WRITES: `Timeframe` — the working databar, the archived bars, and the
//// intermediate facts that keep the pipeline a straight line.
////
//// R37: there is NO `interval`, NO `symbol` and NO `market_type` field —
//// the interval is the KEY in `Instrument.timeframes`, and a timeframe
//// does not know its own name. R23: no composite string keys, no second
//// dictionary, no `list.find`.
////
//// R46 (owner, verbatim): *"TimeframeSettings 是AI搞出来的东西，我不知道是
//// 什么玩意"*, *"问题是他做什么，谁用他，为什么存在"*. There is NO
//// settings type, NO settings field and NO birth function taking one.
//// An `indicator_settings.gleam` module existed here and is deleted. When
//// a calculation needs a parameter, that parameter becomes a field of the
//// type that really owns it, added when its real consumer appears
//// (R26 / R32 / R34) — not a placeholder bag invented in advance.
////
//// R39 (owner, verbatim): *"数据来到我们的系统，合格的sourcebar变成working
//// databar，从头到尾所有运算处理决策都在这个databar working中完成，之后他
//// 就被working databar archieved，这就是整个的系统，没有任何旁门左道。"*
//// Four steps, one straight line, no side doors. `working_databar` has three
//// states — `None` → `Some(working_databar)` → `None`; a `SourceBar` that has not closed
//// is ignored and held NOWHERE. There is no `SourceBar` accumulator.
////
//// BEFORE THIS FILE: what arrives at the system is already a standard
//// `SourceBar`, never a data source's own bar (`binance/kline.BinanceKline`
//// or `ib/sourcebar.IbSourceBar`). Owner 2026-11-30: "只有标准SourceBar的
//// 变体可以进入instrument和timeframe等内部部门". Each provider transforms
//// its own bar in ITS OWN module by `to_sourcebar` (R28). Binance serves all
//// nine intervals and maps one-to-one with `kline.to_sourcebar`; IB's
//// realtime stream serves only five seconds, so `ib/sourcebar` composes
//// five-second IB bars into IB's OWN larger variants (`five_second_to_*`)
//// and transforms the result with its own `to_sourcebar`. Both composition
//// and transformation stay inside the data-source module (R50); no provider
//// type reaches `instrument` or this module. `sourcebar.validate` refuses
//// the closed `SourceBar` if unqualified
//// (R8). The closed bar's variant is the ONE type source of its interval
//// (owner 2026-11-21 二选一): `sourcebar_gate` takes only the `SourceBar`,
//// not a second `interval` argument. No bar and no `Timeframe` stores an
//// interval or a key, and NO period is ever changed here.
//// Nothing in this module decodes a provider or invents a bar type —
//// that boundary is upstream of the `Timeframe`.
////
//// R40 / R40-A / R41: the body of `databar_processing` is
//// `timeframe |> f1(settings) |> f2 ... |> fN |> working_databar_archived`.
//// Each step is `fn(Timeframe, ...extra) -> Timeframe` (any number of extra
//// args, but the subject is FIRST and is what comes back). `indicator` and
//// `branches` take `IntervalSettings` as a pipe-call argument (R46: never a
//// `Timeframe` field); `leaves` / `strategy` need no parameter. NO step takes
//// a bar as an argument: the bar is the `working_databar` field. R41: the
//// pipe is a SHAPE constraint enforced by the compiler, not a formatting
//// preference; it stops an AI from inventing parameter order and return
//// types. A fact that must reach a later step is a FIELD, never a tuple on
//// the side.
////
//// R38: one stream, no second path — history and live data are the SAME
//// straight line (R33): a batch is just this same pair of entry points run
//// n times. R33: no actor, scheduler, clock, poll or heartbeat.
////
//// R19 status: filled — `bars_listed` (owner 2026-11-15; Phase 10 reads
//// `dict.size` instead of the list head, same contiguous idx),
//// `sourcebar_gate` (the ONE door: validate -> born whole into
//// working_databar), `working_databar_archived` (insert by `working_databar.idx`
//// into `databar_dict`, clear `working_databar`), and `databar_processing`
//// (the single pipe shape, R40/R41).
//// Four remain: `indicator` / `leaves` / `branches` / `strategy` — every one
//// needs a value the current skeleton holds back (a measurement series on
//// DataBar, the leaf-death criterion, the branch_exit_leaf_size, the decision
//// rule), all recorded in `docs/PENDING_DECISIONS.md` R.5. None invented.
////
//// PHASE 10 / S1 (owner 2026-11-28; `docs/DICT-REFACTOR-ANALYSIS-2026-11-28.md:48-67`,
//// `docs/HANDOFF.md:131-133`, `.planning/phases/10-dict-model/10-00-PLAN.md` §2):
//// `databar_list` is now `databar_dict: Dict(Int, DataBar)`. The key is
//// `DataBar.idx`; `working_databar_archived` inserts at `working_databar.idx`.
//// `bars_listed(dict) = dict.size(dict)` is O(1) (`maps:size`) and replaces the
//// list's `head.idx + 1` — both count the archived bars and agree only because
//// idx starts at 0 and is continuous with no gaps. No parallel counter is added.
//// A settled predecessor is read at `working_databar.idx - 1`; the databar leaving
//// a window of `size` is at `working_databar.idx - size`. Those idx expressions
//// are unchanged from the list form: only the carrier changed (analysis §2.1).

import gleam/dict.{type Dict}
import gleam/option.{type Option, None, Some}
import glibe/api/sourcebar.{type SourceBar, type SourceBarRejection} as sb
import glibe/branch.{type DataBranch}
import glibe/config.{type IntervalSettings}
import glibe/databar.{type DataBar}
import glibe/indicator
import glibe/leaf.{type DataLeaf}
import glibe/trading/signal

/// One symbol at one interval — but it stores NEITHER as a name.
/// `working_databar` is the bar being dealt with; `databar_dict` holds the
/// settled bars keyed by their own `idx` (Phase 10 S1, `DICT-REFACTOR-ANALYSIS:48-67`).
/// R46: no settings field — a parameter arrives only with its real consumer
/// (R26 / R32).
///
/// `growing_target_sourcebar` is the ONE bar being composed from a finer
/// source stream (owner 2026-11-13): `None → Some(bar) → None`, the same
/// three states as `working_databar`. It is an `Option(SourceBar)`, so its
/// target interval IS the bar's variant — this `Timeframe` still does not
/// know its own name (R37). It holds only standard `SourceBar`; as of
/// 2026-11-30 the IB five-second composition that used to feed it happens
/// inside `ib/sourcebar` (which produces IB variants and transforms them),
/// and `instrument` no longer has a compose dispatch. This module never
/// composes and never reads an `Interval` here. A `SourceBar` that has not
/// closed is never passed to `sourcebar_gate` (R39).
///
/// The four growing twins are the owner's "four twins" (R1); `YinBranch` /
/// `YangBranch` are his words (R2), and R4 names `growing_yang_branch` and
/// `growing_yin_leaf` literally in the one-line recognition rule. A
/// settled leaf is a FIELD, never a tuple or a parameter handed to the
/// next step (R40 / R42), so every step still takes and returns only
/// `Timeframe`. These are persistent structures across bars, not a second
/// place where one bar is worked on: R39 keeps all of a bar's computation
/// IN `working_databar`. Their inner shapes arrive one field at a time
/// when a real consumer exists (R26 / R32); this skeleton fixes the
/// relations, not the maths.
pub type Timeframe {
  Timeframe(
    growing_target_sourcebar: Option(SourceBar),
    working_databar: Option(DataBar),
    /// Settled databars, keyed by `DataBar.idx`. Phase 10 S1: the key is the
    /// bar's own idx, continuous from 0 (DICT-REFACTOR-ANALYSIS:49-58).
    databar_dict: Dict(Int, DataBar),
    growing_yin_leaf: Option(DataLeaf),
    growing_yang_leaf: Option(DataLeaf),
    /// Every settled YinLeaf of `leaf_size >= 2`, newest first (R68; frozen
    /// glib's historical `yin_leaf_list`, restored for traceability research).
    /// A RECORD, not a mechanism: `branches` does NOT read it and must not
    /// (glib `timeframe.gleam:120-127` measured that reading a branch off a
    /// leaf list drops branches). WRITER: `leaves`. READER: research (a test
    /// today). Single-bar leaves are never listed (glib leaf law 4).
    yin_leaf_list: List(DataLeaf),
    /// The settled YangLeaf mirror of `yin_leaf_list` (R68). WRITER `leaves`,
    /// READER research; `branches` must not read it.
    yang_leaf_list: List(DataLeaf),
    /// Settled YinLeaves whose `leaf_size >= settings.branch_exit_leaf_size`,
    /// newest first (R68; glib `signif_yin_leaf_list`). A record for research,
    /// not the source of a branch's start (that is `yin_leaf_settled`, R66 §1).
    /// WRITER: `leaves`. READER: research (a test today).
    signif_yin_leaf_list: List(DataLeaf),
    /// The settled YangLeaf mirror of `signif_yin_leaf_list` (R68). WRITER
    /// `leaves`, READER research.
    signif_yang_leaf_list: List(DataLeaf),
    growing_yin_branch: Option(DataBranch),
    growing_yang_branch: Option(DataBranch),
    yin_branch_list: List(DataBranch),
    yang_branch_list: List(DataBranch),
    /// The leaf that settled **ON THIS BAR** — `Some` only on the bar the
    /// leaf dies, `None` on every other bar (glib `timeframe.gleam:133-141`:
    /// *"the leaf that just settled is a fact about this bar"*).
    ///
    /// It is **NOT "the last leaf"**: nothing here remembers the most recent
    /// settled leaf, and this field must not become it. WRITER: `leaves`
    /// (every bar). READER: `branches` — the RETIRED leaf whose corner opens
    /// the new branch (glib `timeframe.gleam:398-412`). A sticky value would
    /// hand `branches` a stale leaf on a bar where only the opposite polarity
    /// settled, so the retired corner would be the wrong one (R63 §2).
    yin_leaf_settled: Option(DataLeaf),
    /// The leaf that settled **ON THIS BAR**, opposite polarity — same
    /// contract as `yin_leaf_settled`: `Some` only on the bar the leaf dies,
    /// `None` otherwise; WRITER `leaves`, READER `branches` (R63 §2).
    yang_leaf_settled: Option(DataLeaf),
  )
}

/// The price checker's sourcebar_gate: ONE arriving standard `SourceBar`, already
/// normalised from a data source's external bar and already qualified
/// (R28 / R8). It is born whole as `working_databar`; an unqualified one
/// is refused with a typed reason; a `SourceBar` that has not closed is
/// ignored and held nowhere (R39).
///
/// The closed `SourceBar` carries its own interval as a variant, read by
/// `sourcebar.interval(of:)`; that variant is the ONE type source of the
/// interval — no separate `interval` argument (owner 2026-11-21 二选一: pass the
/// sourcebar type OR the interval type, never both; the interval argument was
/// a dead param and a second encoding of the same fact). A `Timeframe` does
/// not know its own name, and no bar carries a period field. Composition
/// ended upstream, so this sourcebar_gate receives ONE closed `SourceBar` and never
/// accumulates one: owner 2026-11-13 *"等到了 databar_processing 你按到手的
/// 都是弄好的 databar"*. `bars_listed` supplies the index of the next bar
/// from `databar_dict` — `dict.size`, O(1), equal to the old list's head.idx+1
/// because idx is continuous (Phase 10 S1; DICT-REFACTOR-ANALYSIS:53-58).
pub fn sourcebar_gate(
  timeframe: Timeframe,
  sourcebar: SourceBar,
) -> Result(Timeframe, SourceBarRejection) {
  // R8 / R39: the ONE door. validate rejects (never repairs); a qualified bar
  // is born whole as working_databar with idx from bars_listed. Phase 10 S1:
  // bars_listed reads dict.size (O(1)); in the list carrier it read head.idx+1.
  // Both count archived bars and agree under the continuous-idx invariant;
  // no parallel counter is introduced (DICT-REFACTOR-ANALYSIS:53-58,97-98).
  // The ONE interval is carried by the bar's closed variant (2026-11-21 二选一):
  // no separate `interval` argument — that was a dead param (WAE Unused) and a
  // second encoding of the same fact.
  case sb.validate(sourcebar) {
    Error(rejection) -> Error(rejection)
    Ok(qualified) -> {
      let working_databar =
        sb.to_databar(qualified, bars_listed(timeframe.databar_dict))
      Ok(Timeframe(..timeframe, working_databar: Some(working_databar)))
    }
  }
}

/// The whole straight line. Its body is a single pipe of steps, each subject
/// first and returning `Timeframe`, ending at `working_databar_archived`
/// (R40 / R40-A / R41). `settings` is the one interval's numbers, read by the
/// caller off the closed `SourceBar` variant (R39 / R46); it is a pipe-call
/// argument to the steps that need numbers, never a `Timeframe` field.
/// Infinitely extensible: adding a step is adding one `|>`.
pub fn databar_processing(
  timeframe: Timeframe,
  settings: IntervalSettings,
) -> Timeframe {
  // R40 / R40-A / R41: ONE pipe shape — every step takes and returns a
  // Timeframe, so adding a step is adding one `|>` and no step invents its
  // own argument order. indicator / branches take `settings` at the pipe
  // call site; leaves / strategy need no parameter. Each step's body is
  // filled independently; this is only the straight line they sit on (R39).
  timeframe
  |> indicator(settings)
  |> bar_admitted
  |> leaves(settings)
  |> branches(settings)
  |> strategy
  |> working_databar_archived
}

/// Step: UC-60 admission test on the bar `indicator` just computed (frozen glib
/// `timeframe.gleam:380-386, 394, 470-485`). Immediately after the computation
/// and before any consumer, `indicator.single_bar_test` checks the seven bands
/// are strictly ordered. A bar it refuses is **not admitted**: its
/// `working_databar` goes back to `None` — the state between two bars — so every
/// downstream step (`leaves` / `branches` / `strategy` / `working_databar_archived`)
/// is a no-op and the bar never reaches a leaf, a branch, a signal, an order, a
/// chart point or the history list. An accepted bar passes through unchanged.
/// `indicator.single_bar_test` supplies the `BarError` that names the broken
/// bands; this pure domain step carries no IO (R33) and does not itself print.
pub fn bar_admitted(timeframe: Timeframe) -> Timeframe {
  case timeframe.working_databar {
    None -> timeframe
    Some(working_databar) ->
      case indicator.single_bar_test(working_databar) {
        Ok(_) -> timeframe
        // A refused bar leaves nothing in flight — the state between two bars,
        // exactly glib's Error(bad) arm (timeframe.gleam:473-485). No leaf,
        // branch, signal, chart point or history entry can come from it.
        Error(_) -> Timeframe(..timeframe, working_databar: None)
      }
  }
}

/// Step: indicators, computed IN the working databar. `settings` supplies the
/// window sizes / KDJ periods / band multiplier from `config.gleam` (R46: a
/// pipe-call argument, not a field on this record).
///
/// This is the pipeline's THIN ADAPTER; the arithmetic lives in
/// `indicator.gleam` — the module that owns it (owner 2026-11-23: *"他的补充
/// 完全是敷衍，所以全部塞进不应该塞进去的模块，而不去新建应该用的模块"*;
/// frozen glib `indicator.gleam` is its own file and glib's `timeframe.gleam`
/// calls it the same way, `glib/timeframe.gleam:369-379`).
///
/// The step keeps the pipeline shape `fn(Timeframe, ...extra) -> Timeframe`
/// (R40 / R40-A / R41, owner 逐字 2026-11-12 — *"整个流程的在databar
/// processing 内部的主体就是一个简单的gleam经典：timeframe |> function1 |>
/// function2 …"*), so the shape stays compiler-enforced; the pure computation
/// stays in a module that never names the record (glib `indicator.gleam:9-13`:
/// *"a function that names the record cannot leave the record"*).
///
/// The COMPLETE frozen-glib indicator set (owner 2026-11-23: *"所有技术指标，
/// glib有的，你不能残缺不全"*), in the exact order of glib
/// `indicator.gleam:35-54` — see `indicator.gleam` for the list and for the
/// O(1) argument of each recurrence.
pub fn indicator(
  timeframe: Timeframe,
  settings: IntervalSettings,
) -> Timeframe {
  case timeframe.working_databar {
    None -> timeframe
    Some(working_databar) ->
      Timeframe(
        ..timeframe,
        working_databar: Some(indicator.compute_bar(
          working_databar,
          timeframe.databar_dict,
          settings,
        )),
      )
  }
}

/// Step: `YinLeaf` / `YangLeaf` recognition; a settled leaf is written into
/// a FIELD so the next step needs no extra argument (R40 / R41). It also
/// records settled leaves into four lists (R68): two complete (`leaf_size >= 2`)
/// and two significant (`leaf_size >= settings.branch_exit_leaf_size`). Those
/// lists are research records, NOT a mechanism: `branches` reads the settled
/// FIELD, never a list. `settings` is a pipe-call argument (R40-A / R46): the
/// significance threshold is the branch's own number, never a Timeframe field.
pub fn leaves(timeframe: Timeframe, settings: IntervalSettings) -> Timeframe {
  case timeframe.working_databar {
    None -> timeframe
    Some(working_databar) -> {
      // Frozen glib timeframe.gleam:515-535: born on this bar when the growing
      // twin is None; otherwise next_*_leaf settles / reborns. Phase 10 S1:
      // the previous databar is at key `working_databar.idx - 1` — the same
      // bar the list head held (DICT-REFACTOR-ANALYSIS:60). A growing leaf
      // implies a prior bar; match explicitly (core §7) and carry the leaf
      // unchanged if it is absent.
      let previous_databar =
        dict.get(timeframe.databar_dict, working_databar.idx - 1)
      let #(yin_leaf_settled, growing_yin_leaf) = case
        timeframe.growing_yin_leaf
      {
        None -> #(None, leaf.born_yin(working_databar))
        Some(growing_yin_leaf) ->
          case previous_databar {
            Ok(databar) ->
              leaf.next_yin_leaf(working_databar, growing_yin_leaf, databar)
            Error(_) -> #(None, growing_yin_leaf)
          }
      }
      let #(yang_leaf_settled, growing_yang_leaf) = case
        timeframe.growing_yang_leaf
      {
        None -> #(None, leaf.born_yang(working_databar))
        Some(growing_yang_leaf) ->
          case previous_databar {
            Ok(databar) ->
              leaf.next_yang_leaf(working_databar, growing_yang_leaf, databar)
            Error(_) -> #(None, growing_yang_leaf)
          }
      }
      // Frozen glib timeframe.gleam:542-545: the CMA is written onto the bar
      // carried by the GROWING twin after this bar's growth (on a death bar,
      // the newborn). leaf_cma reads the previous twin's CMA at
      // `working_databar.idx - 1` (O(log n) dict lookup); a bar born this bar
      // returns its own sma_tiny.
      let computed_databar =
        databar.DataBar(
          ..working_databar,
          yin_leaf_cma: leaf.leaf_cma(
            working_databar,
            timeframe.databar_dict,
            growing_yin_leaf,
          ),
          yang_leaf_cma: leaf.leaf_cma(
            working_databar,
            timeframe.databar_dict,
            growing_yang_leaf,
          ),
        )
      // R68: record the settled leaves. The complete list takes a leaf of
      // size >= 2 (a one-bar leaf is never listed, glib leaf law 4); the
      // significant list takes one that also reached the branch's own number.
      // Both cons onto the head (newest first, O(1)). These are research
      // RECORDS — `branches` reads the settled FIELD above, never these lists
      // (glib timeframe.gleam:120-127 measured that reading a branch off a
      // list drops branches).
      let branch_exit_leaf_size = settings.branch_exit_leaf_size
      let yin_leaf_list =
        cons_if_listed(
          yin_leaf_settled,
          computed_databar,
          timeframe.yin_leaf_list,
        )
      let yang_leaf_list =
        cons_if_listed(
          yang_leaf_settled,
          computed_databar,
          timeframe.yang_leaf_list,
        )
      let signif_yin_leaf_list =
        cons_if_significant(
          yin_leaf_settled,
          computed_databar,
          branch_exit_leaf_size,
          timeframe.signif_yin_leaf_list,
        )
      let signif_yang_leaf_list =
        cons_if_significant(
          yang_leaf_settled,
          computed_databar,
          branch_exit_leaf_size,
          timeframe.signif_yang_leaf_list,
        )
      // R40/R42: settled leaves are FIELDS, not a tuple handed to branches;
      // every step takes and returns only Timeframe.
      Timeframe(
        ..timeframe,
        working_databar: Some(computed_databar),
        growing_yin_leaf: Some(growing_yin_leaf),
        growing_yang_leaf: Some(growing_yang_leaf),
        yin_leaf_settled: yin_leaf_settled,
        yang_leaf_settled: yang_leaf_settled,
        yin_leaf_list: yin_leaf_list,
        yang_leaf_list: yang_leaf_list,
        signif_yin_leaf_list: signif_yin_leaf_list,
        signif_yang_leaf_list: signif_yang_leaf_list,
      )
    }
  }
}

/// R68: prepend a settled leaf to the complete list iff it spans >= 2 bars
/// (frozen glib `listed_leaf`, timeframe.gleam:457-469). "Settled" is what
/// happened to the leaf; "listed" is only whether it goes in the record. A
/// one-bar leaf settles and is not listed. No price is read — this is the
/// same idx arithmetic as `leaf.leaf_size` (R6).
fn cons_if_listed(
  data_leaf_settled: Option(DataLeaf),
  working_databar: DataBar,
  data_leaf_list: List(DataLeaf),
) -> List(DataLeaf) {
  case data_leaf_settled {
    Some(data_leaf) ->
      case leaf.leaf_size(data_leaf, working_databar) >= 2 {
        True -> [data_leaf, ..data_leaf_list]
        False -> data_leaf_list
      }
    None -> data_leaf_list
  }
}

/// R68: prepend a settled leaf to the significant list iff it reached the
/// branch's own closing number (frozen glib `significant_leaf`,
/// timeframe.gleam:574-593). That number belongs to the branch (UC-51), so it
/// arrives from `settings`, not from the leaf. Separate from `cons_if_listed`:
/// one is the list's own rule, the other a branch number (glib's own reason for
/// keeping two functions).
fn cons_if_significant(
  data_leaf_settled: Option(DataLeaf),
  working_databar: DataBar,
  branch_exit_leaf_size: Int,
  data_leaf_list: List(DataLeaf),
) -> List(DataLeaf) {
  case data_leaf_settled {
    Some(data_leaf) ->
      case leaf.leaf_size(data_leaf, working_databar) >= branch_exit_leaf_size {
        True -> [data_leaf, ..data_leaf_list]
        False -> data_leaf_list
      }
    None -> data_leaf_list
  }
}

/// Step: branches; reads the settled leaf fields off the record and the
/// `branch_exit_leaf_size` for this interval out of `settings` (the branch's
/// OWN closing count, glib `config.gleam:259-274`) to hand to
/// `branch.next_yang_branch` / `next_yin_branch`. It arrives as a pipe-call
/// argument (R40-A / R50), never as a `Timeframe` field (R46).
pub fn branches(timeframe: Timeframe, settings: IntervalSettings) -> Timeframe {
  case timeframe.working_databar {
    None -> timeframe
    Some(working_databar) -> {
      // Frozen glib timeframe.gleam:638-702. The exit count is THIS interval's
      // branch rule, read from settings (R40-A: a pipe-call argument, never a
      // Timeframe field, R46). The old no-arg branch.branch_exit_leaf_size()
      // was deleted — this settings value is its one real consumer.
      let branch_exit_leaf_size = settings.branch_exit_leaf_size
      // glib: yin leaves settle -> feed the YANG branch (the opposite polarity
      // rides them, R2); the settled leaf's corner becomes its start_bar (R4/R5).
      let yin_leaf_settled = timeframe.yin_leaf_settled
      let yang_leaf_settled = timeframe.yang_leaf_settled
      // A branch is recognised on the bar a leaf of the opposite class STARTS
      // (R4): the growing twin's start_bar.idx == this bar. A growing twin
      // implies `leaves` ran, so both are Some; match explicitly (core §7).
      let yang_recognised = case timeframe.growing_yin_leaf {
        Some(growing_yin_leaf) ->
          start_idx_of_leaf(growing_yin_leaf) == working_databar.idx
        None -> False
      }
      let yin_recognised = case timeframe.growing_yang_leaf {
        Some(growing_yang_leaf) ->
          start_idx_of_leaf(growing_yang_leaf) == working_databar.idx
        None -> False
      }
      // glib: next_yang_branch rides the growing yin leaf; next_yin_branch
      // rides the growing yang leaf. Both helpers are filled (02-02).
      let #(yang_exited, growing_yang_branch) = case
        timeframe.growing_yin_leaf
      {
        Some(growing_yin_leaf) ->
          branch.next_yang_branch(
            timeframe.growing_yang_branch,
            working_databar,
            yin_leaf_settled,
            growing_yin_leaf,
            yang_recognised,
            branch_exit_leaf_size,
          )
        None -> #(None, timeframe.growing_yang_branch)
      }
      let #(yin_exited, growing_yin_branch) = case timeframe.growing_yang_leaf {
        Some(growing_yang_leaf) ->
          branch.next_yin_branch(
            timeframe.growing_yin_branch,
            working_databar,
            yang_leaf_settled,
            growing_yang_leaf,
            yin_recognised,
            branch_exit_leaf_size,
          )
        None -> #(None, timeframe.growing_yin_branch)
      }
      // An exited branch is prepended newest-first, O(1) (R39); none leaves
      // the list unchanged. Growing branches are carried, never rebuilt.
      let yang_branch_list = case yang_exited {
        Some(exited_branch) -> [exited_branch, ..timeframe.yang_branch_list]
        None -> timeframe.yang_branch_list
      }
      let yin_branch_list = case yin_exited {
        Some(exited_branch) -> [exited_branch, ..timeframe.yin_branch_list]
        None -> timeframe.yin_branch_list
      }
      Timeframe(
        ..timeframe,
        growing_yang_branch: growing_yang_branch,
        growing_yin_branch: growing_yin_branch,
        yang_branch_list: yang_branch_list,
        yin_branch_list: yin_branch_list,
      )
    }
  }
}

/// The idx of a leaf's `start_bar` — R4's one recognition comparison. Reads
/// one field off the bar the leaf already holds; no list walk (R39).
fn start_idx_of_leaf(data_leaf: DataLeaf) -> Int {
  leaf.start_bar(data_leaf).idx
}

/// Step: the strategy decision, written as a `Signal` ON the `working_databar`
/// (R39). No `manual_enter` / `manual_exit` provisional fields.
pub fn strategy(timeframe: Timeframe) -> Timeframe {
  case timeframe.working_databar {
    None -> timeframe
    Some(working_databar) -> {
      // Frozen glib timeframe.gleam:738-754 + manual_signal (UC-62). The
      // manual strategy trades ONLY the YangBranch: a yin branch's death is a
      // branch-observer fact, not an action (a second strategy would be short
      // selling, which UC-62 rules out). Recognition = its enter_bar is this
      // bar; exit = the newest ended yang branch (list head) was found dead on
      // this bar. Both readers are head/O(1), never a list search (R39).
      let recognised_yang =
        branch.recognised_this_bar(
          timeframe.growing_yang_branch,
          working_databar.idx,
        )
      let exited_yang =
        option.is_some(branch.exited_branch(
          timeframe.yang_branch_list,
          working_databar.idx,
        ))
      let signal = manual_signal(recognised_yang, exited_yang)
      // R39/R41: the signal is written onto the `working_databar` — a databar
      // is what gets archived and published; a signal left on Timeframe no
      // chart can draw. No provisional manual_enter / manual_exit fields
      // (owner 10-31).
      Timeframe(
        ..timeframe,
        working_databar: Some(
          databar.DataBar(..working_databar, signal: signal),
        ),
      )
    }
  }
}

/// The manual strategy's one output (UC-62, frozen glib `manual_signal`):
/// recognised yang -> buy, exited yang -> sell, else no signal. A `databar`
/// carries one signal; recognition and exit cannot collide (recognising a yang death
/// births the opposite branch, never another yang).
fn manual_signal(recognised_yang: Bool, exited_yang: Bool) -> signal.Signal {
  case recognised_yang, exited_yang {
    True, _ -> signal.SignalBuy
    _, True -> signal.SignalSell
    _, _ -> signal.SignalNoSignal
  }
}

/// Archive the working databar into `databar_dict`. Takes NO bar argument:
/// the bar archived is the one in the field (R39 / R41).
pub fn working_databar_archived(timeframe: Timeframe) -> Timeframe {
  // R39 / R41: take the ONE databar in the field (no argument). Phase 10 S1:
  // key it by THAT bar's own idx — working_databar is the single source of
  // truth, no `dict.size - 1` / max-idx guessing — and clear the field back
  // to None (DICT-REFACTOR-ANALYSIS:50-51; 10-00-PLAN §2).
  case timeframe.working_databar {
    None -> timeframe
    Some(working_databar) ->
      Timeframe(
        ..timeframe,
        working_databar: None,
        databar_dict: dict.insert(
          timeframe.databar_dict,
          working_databar.idx,
          working_databar,
        ),
      )
  }
}

/// The number of bars listed. R39 fixes this name — *"`bars_accepted` 不是
/// `bars_listed`"* — and R43 traced it to `glib/src/glib/timeframe.gleam:827`.
///
/// Phase 10 S1: READS the size of `databar_dict`; WRITES that `Int` as the idx
/// of the next bar, handed to `sourcebar.to_databar`.
///
/// WHY NOT `working_databar.idx`: this function is called INSIDE `sourcebar_gate`,
/// before the arriving `SourceBar` becomes `working_databar`. At that moment
/// the field is `None` — the between-bars state of R39 — so its idx does not
/// exist yet. Keeping a `last_idx` would add the parallel counter owner ruled
/// out on 2026-11-28.
///
/// `dict.size` is O(1) (`maps:size` on BEAM): the same constant-time cost as
/// the list's O(1) `head.idx + 1`. What R39 banned was `list.length`, an O(n)
/// walk. The two values agree because idx starts at 0 and is continuous with
/// no gaps (DICT-REFACTOR-ANALYSIS:53-58,97-98; HANDOFF:131-133).
pub fn bars_listed(databar_dict: Dict(Int, DataBar)) -> Int {
  dict.size(databar_dict)
}
