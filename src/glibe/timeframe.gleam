//// The `Timeframe` type and ALL of its functions, in ONE module. Implements
//// `.planning/phases/02-domain-stream/02-01-PLAN.md`.
////
//// PHASE 22 CONTRACT (22-05; implements `.planning/phases/22-top-down-rebuild/22-00-MASTER-PLAN.md`):
//// the active top-down contract for `databar_processing` and its inner pipe is
//// `.planning/phases/22-top-down-rebuild/22-05-TIMEFRAME-CONTRACT.md` §3. The
//// strategy step `apply_manual_strategy(..)` (owner R95 verbatim) and field
//// `DataBar.action: Action` landed in 22-06 (R112 / R112 补正: `Buy`/`Sell` from
//// branch recognition/exit, else `Hold`/`Watch` from `archived_databar.action`,
//// first bar `Watch`, zero `databar_dict` lookup). Landed in 22-08: one
//// straight inner pipe inside `databar_processing` (no wrapper function),
//// each parameterized step taking its own settings slice from `settings_for`.
//// All of the owner's `human` review annotations in this file remain verbatim inputs.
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
//// its own bar in ITS OWN module by `to_sourcebar(..)` (R28). Binance serves all
//// nine intervals and maps one-to-one with `kline.to_sourcebar(..)`; IB's
//// realtime stream serves only five seconds, so `ib/sourcebar` composes
//// five-second IB bars into IB's OWN larger variants (`ib/sourcebar.accumulate(..)`)
//// and transforms the result with its own `to_sourcebar(..)`. Both composition
//// and transformation stay inside the data-source module (R50); no provider
//// type reaches `instrument` or this module. `sourcebar.validate(..)` refuses
//// the closed `SourceBar` if unqualified
//// (R8). The closed bar's variant is the ONE type source of its interval
//// (owner 2026-11-21 二选一): `sourcebar_gate(..)` takes only the `SourceBar`,
//// not a second `interval` argument. No bar and no `Timeframe` stores an
//// interval or a key, and NO period is ever changed here.
//// Nothing in this module decodes a provider or invents a bar type —
//// that boundary is upstream of the `Timeframe`.
////
//// R40 / R40-A / R41: the body of `databar_processing(..)` is the inner pipe
//// `timeframe |> f1(settings) |> ... |> fN` (single-argument `Timeframe` steps,
//// R95); archiving `working_databar_archived(..)` is the LAST step of the
//// OUTER pipe `sourcebar_ingested(..)` (`R95` / `R119`) and emits the event to
//// update view inside itself on real archive (`R119`).
//// Each step is `fn(Timeframe, slice) -> Timeframe` or `fn(Timeframe) -> Timeframe`
//// (the subject is FIRST and is what comes back). The five `calc_*` steps,
//// `leaves(..)` and `branches(..)` each take their own settings slice as a
//// pipe-call argument (R46: never a `Timeframe` field); `bar_admitted(..)` and
//// `apply_manual_strategy(..)` take no settings parameter. NO step takes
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
//// R19 status: filled — `sourcebar_gate(..)` (the ONE door for the SOURCEBAR:
//// validate and hand back the qualified bar; NO databar built, NO state held
//// — owner 2026-12-11 / R95), `sourcebar_to_databar(..)` (the HANDOVER between
//// the two eras: records the bar in `sourcebar_list` and writes the converted
//// bar into `working_databar`), `working_databar_archived(..)` (insert by
//// `working_databar.idx` into `databar_dict`, clear `working_databar`), and
//// `databar_processing(..)` (the inner pipe shape, R40/R41).
////
//// OWNER 2026-12-11 (R95) — the two pipes:
////   OUTER: `sourcebar_gate(sourcebar)` → `timeframe |> sourcebar_to_databar
////   (sourcebar) |> databar_processing |> working_databar_archived(emit)`
////   (R119: `working_databar_archived(..)` emits via `emit` inside its `Some`
////   branch right after building the quiescent `archived_timeframe`; the
////   per-bar entry point sits at the `Timeframe` level, not on `Desk`.)
////   INNER (inside `databar_processing(..)`): `5×calc_sma_series |> calc_bb |>
////   calc_kdj |> bar_admitted |> leaves |> branches |> apply_manual_strategy`
//// The conversion is the HANDOVER between the SourceBar era and the DataBar
//// era, and it sits between the two, on the outer pipe.
//// `apply_manual_strategy(..)` is the strategy step name in owner R95's pipe
//// pseudocode (22-06): writes `DataBar.action` (`Action` four-state, R112 +
//// R112 补正), reading the previous bar's action straight off
//// `archived_databar.action` without a `databar_dict` lookup (R110).
////
//// PHASE 10 / S1 (owner 2026-11-28; `docs/DICT-REFACTOR-ANALYSIS-2026-11-28.md:48-67`,
//// `docs/HANDOFF.md:131-133`, `.planning/phases/10-dict-model/10-00-PLAN.md` §2):
//// `databar_list` is now `databar_dict: Dict(Int, DataBar)`. The key is
//// `DataBar.idx`; `working_databar_archived(..)` inserts at `working_databar.idx`.
//// The next bar's idx is the ARCHIVED bar's idx plus one (owner 2026-12-15:
//// "next_idx 本身已经多余，因为已经用更好的 archived_databar 取代了他的功能")
//// — the field is gone; `sourcebar_to_databar(..)` derives it off
//// `archived_databar` outside the gate (owner 2026-12-06), and no
//// `dict.size(..)` call is needed. A settled predecessor is read at
//// `working_databar.idx - 1`; the databar leaving
//// a window of `size` is at `working_databar.idx - size`. Those idx expressions
//// are unchanged from the list form: only the carrier changed (analysis §2.1).
////
//// PHASE 10 / S2 (`10-00-PLAN.md` §S2, owner 2026-11-28): `sourcebar_list`
//// records every SourceBar that passed `sourcebar_gate(..)`, newest first. The gate
//// conses ONLY in its `Ok` arm, so a rejected bar never enters. It stays a LIST
//// — unlike the six dict tables: order is meaningful, it is never addressed by
//// idx, and its only readers are the S4 ETF exporter and offline tests. No
//// pipeline step reads it (R39). The frozen glib name `sourcebar_buffer` is a
//// banned coinage (R45 / R83): this field is `sourcebar_list`.

import gleam/dict.{type Dict}
import gleam/list
import gleam/option.{type Option, None, Some}

import glibe/action
import glibe/api/sourcebar.{type SourceBar, type SourceBarRejection}
import glibe/bollinger
import glibe/branch.{type DataBranch}
import glibe/config.{
  type BollingerSettings, type BranchSettings, type KdjSettings,
  type SmaWindowSettings,
}
import glibe/databar.{type DataBar}
import glibe/indicator
import glibe/kdj
import glibe/leaf.{type DataLeaf}
import glibe/sma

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
/// composes and never reads an `Interval` here. A `SourceBar` with
/// `closed: Some(False)` is refused by `sourcebar_gate(..)` and never reaches
/// `sourcebar_to_databar(..)` or `databar_processing(..)`.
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
    /// Every SourceBar that passed `sourcebar_gate(..)`, newest first (Phase 10
    /// S2). WRITER: `sourcebar_to_databar(..)` conses the qualified bar in
    /// (owner 2026-12-11 / R95: the gate no longer holds a Timeframe, so it
    /// cannot write this field — the handover step, which has the Timeframe
    /// as its subject, is the one writer). READERS: a future S4 ETF export and
    /// offline tests; no
    /// pipeline step reads it (R39). No reverse here: output order is not a
    /// property of the data (owner 2026-11-15 08:38), and a reader wanting
    /// oldest-first prepends as it reads (08:58). A RECORD, not a mechanism —
    /// unlike the six dict tables it is never addressed by idx, so it stays
    /// a list (owner 2026-12-05). NOT the banned glib name `sourcebar_buffer`.
    sourcebar_list: List(SourceBar),
    working_databar: Option(DataBar),
    /// The bar that was archived LAST — the one just before the bar in hand.
    /// Owner 2026-12-09 (R93 §3, verbatim): *"working_databar_archived, 将asign 一个
    /// archived_databar to hold the past working_databar,新bar到来时就方便获得idx，
    /// 也能方便某些技术指标计算以及策略分析。"*
    ///
    /// WRITER: `working_databar_archived(..)` — it assigns the bar it archives, in
    /// the same update that clears `working_databar`.
    /// READERS: `sma.sma_series(..)` (the previous bar's carried mean).
    ///
    /// **It is a convenience reference, NOT a second carrier of history**:
    /// `databar_dict` remains the one holder of every settled bar (R93 §1).
    /// The two fields answer
    /// different questions and are never merged (R93 §3).
    ///
    /// **Why it exists**: the previous bar is needed on almost every bar — by
    /// the O(1) recurrences (the carried mean of the SMA series, the KDJ K/D/M
    /// state, the leaf CMA) and by the strategy layer. Reading it from
    /// `databar_dict` at `idx - 1` is a lookup per read; here it is already in
    /// hand, together with the values that were computed on it.
    ///
    /// `None` until the first bar is archived — never a fabricated zero-valued
    /// bar pretending to be history (R46).
    archived_databar: Option(DataBar),
    /// Settled databars, keyed by `DataBar.idx`. Phase 10 S1: the key is the
    /// bar's own idx, continuous from 0 (DICT-REFACTOR-ANALYSIS:49-58).
    databar_dict: Dict(Int, DataBar),
    growing_yin_leaf: Option(DataLeaf),
    growing_yang_leaf: Option(DataLeaf),
    /// Every settled YinLeaf of `leaf_size >= 2`, keyed by its OWN
    /// `start_bar` (the whole DataBar, not its idx — owner 2026-12-05:
    /// "databar 自身做 key"; `dict.gleam:3-6` allows any key type). A RECORD,
    /// not a mechanism: `branches(..)` does NOT read it and must not (glib
    /// `timeframe.gleam:120-127`). WRITER `leaves(..)`, READER research (a test).
    /// Single-bar leaves are never inserted (glib leaf law 4).
    yin_leaf_dict: Dict(DataBar, DataLeaf),
    /// The settled YangLeaf mirror of `yin_leaf_dict` (R68).
    yang_leaf_dict: Dict(DataBar, DataLeaf),
    /// Settled YinLeaves whose `leaf_size >= settings.branch_exit_leaf_size`,
    /// keyed by `start_bar` (R68; glib `signif_yin_leaf_list`). A record for
    /// research, not the source of a branch's start (that is `yin_leaf_settled`).
    /// WRITER `leaves(..)`, READER research (a test).
    signif_yin_leaf_dict: Dict(DataBar, DataLeaf),
    /// The settled YangLeaf mirror of `signif_yin_leaf_dict` (R68).
    signif_yang_leaf_dict: Dict(DataBar, DataLeaf),
    growing_yin_branch: Option(DataBranch),
    growing_yang_branch: Option(DataBranch),
    /// Exited branches keyed by the working bar they were found dead on —
    /// `working_databar`, which IS `branch.exit_bar` (branch.gleam:326).
    /// `apply_manual_strategy(..)` looks up `dict.get(dict, working_databar)` to detect an exit
    /// on this bar (owner 2026-12-05 "读者手上有什么就用什么做 key").
    yin_branch_dict: Dict(DataBar, DataBranch),
    yang_branch_dict: Dict(DataBar, DataBranch),
    /// The leaf that settled **ON THIS BAR** — `Some` only on the bar the
    /// leaf dies, `None` on every other bar (glib `timeframe.gleam:133-141`:
    /// *"the leaf that just settled is a fact about this bar"*).
    ///
    /// It is **NOT "the last leaf"**: nothing here remembers the most recent
    /// settled leaf, and this field must not become it. WRITER: `leaves(..)`
    /// (every bar). READER: `branches(..)` — the RETIRED leaf whose corner opens
    /// the new branch (glib `timeframe.gleam:398-412`). A sticky value would
    /// hand `branches(..)` a stale leaf on a bar where only the opposite polarity
    /// settled, so the retired corner would be the wrong one (R63 §2).
    yin_leaf_settled: Option(DataLeaf),
    /// The leaf that settled **ON THIS BAR**, opposite polarity — same
    /// contract as `yin_leaf_settled`: `Some` only on the bar the leaf dies,
    /// `None` otherwise; WRITER `leaves(..)`, READER `branches(..)` (R63 §2).
    yang_leaf_settled: Option(DataLeaf),
  )
}

/// The ONE door for the `SourceBar` (R8 / R39 / R95 / R115.2): ONE arriving
/// standard `SourceBar`, already normalised from a data source's external bar
/// (R28). It checks closure first — `closed == Some(False)` (the source's own
/// API says unclosed, e.g. Binance WS `k.x = false`) is refused with
/// `SourceBarRejectionNotClosed`; `Some(True)` and `None` go on to
/// `sourcebar.validate(sourcebar)`. `None` means "this provider's API has no
/// closed flag" (owner 2026-11-30), NOT "unclosed", and is accepted because
/// closure on such channels is guaranteed by the provider boundary (IB 5s
/// delivery contract / `ib/sourcebar.accumulate` bucket boundary).
/// It builds NO databar and records NOTHING itself (owner 2026-12-06:
/// *"sourcebar_gate() as its name only return sourcebar"*); recording in
/// `sourcebar_list` and `DataBar` birth belong to the next step
/// `sourcebar_to_databar(..)` (R95). An unqualified OHLCV bar is refused with
/// `SourceBarRejectionUnqualified` (reject, never repair).
///
/// The closed `SourceBar` carries its own interval as a variant, read by
/// `sourcebar.interval(of:)`; there is no separate `interval` argument
/// (owner 2026-11-21 二选一). This gate is a stateless DOOR (R95): it takes no
/// `Timeframe`, holds no state, and touches no `idx`. An unclosed bar
/// (`closed == Some(False)`) is refused with `SourceBarRejectionNotClosed`;
/// `None` means the source API carries no closed flag (not unclosed, R115.2).
pub fn sourcebar_gate(
  sourcebar: SourceBar,
) -> Result(SourceBar, SourceBarRejection) {
  // R115.2: source's own closed flag wins; `None` = flag absent (not unclosed).
  case sourcebar.closed {
    Some(False) -> Error(sourcebar.SourceBarRejectionNotClosed)
    Some(True) | None -> sourcebar.validate(sourcebar)
  }
}

/// THE HANDOVER between the two eras (owner 2026-12-11, R95): this is the
/// step that turns a qualified `SourceBar` into the `working_databar`.
/// Owner verbatim: *"sourcebar 和 databar 分别属于两个时代，转换这一步，是两个时代的
/// 交接点…在转换之后，立即用他更新了 working_databar, return newly timeframe；
/// since sourcebar_to_databar(timeframe:,sourcebar:) also has timeframe as
/// subject…"*
///
/// The Timeframe is the subject (R40: subject first, the same subject
/// returned) and the bar is the argument. This is where R71 lands — the
/// conversion function lives in `timeframe` and may read the Timeframe's own
/// fields.
///
/// It does three things in one step:
///   1. RECORDS the qualified bar in `sourcebar_list` (Phase 10 S2 — the
///      export record; it used to be the gate's job, but the gate no longer
///      holds a Timeframe);
///   2. NUMBERS the bar with the archived bar's ordinal plus one (owner 2026-12-15);
///      *"idx 在 sourcebar 转化为 databar 前完成"*);
///   3. WRITES the result into `working_databar`.
///
/// One qualified SourceBar → one whole DataBar (R39): no fold accumulator, no
/// `dict.size(..)`, no `with_idx`.
pub fn sourcebar_to_databar(
  timeframe: Timeframe,
  sourcebar: SourceBar,
) -> Timeframe {
  // Phase 10 S2: capture the QUALIFIED bar (never a rejected one) into the
  // record, newest first. glib's `sourcebar_export.accumulate(..)` is the same
  // cons; here it is inlined — no one-line wrapper (R88). This list is a
  // record for S4 ETF export / offline tests, never read by the pipeline (R39).
  let sourcebar_list = [sourcebar, ..timeframe.sourcebar_list]
  // Owner 2026-12-15 (verbatim): *"next_idx 本身已经多余，因为已经用更好的
  // archived_databar 取代了他的功能"* — the field is gone; the archived bar
  // (written by the archive step in the same update that clears
  // `working_databar`) carries the ordinal, and the next bar's ordinal is its
  // idx plus one. At this moment the bar in hand is the one being CREATED, so
  // the archived bar is the only bar already in hand to read it from.
  let ordinal = case timeframe.archived_databar {
    Some(archived_databar) -> archived_databar.idx + 1
    None -> 0
  }
  Timeframe(
    ..timeframe,
    sourcebar_list: sourcebar_list,
    working_databar: Some(sourcebar.to_databar(sourcebar, ordinal)),
  )
}

/// The inner pipe straight line. Its body is a single pipe of steps, each
/// subject first and returning `Timeframe` (R40 / R40-A / R41); archiving
/// (`working_databar_archived(..)`) is the last step of the OUTER pipe
/// (`sourcebar_ingested(..)`). The interval comes from `sourcebar_list`'s head
/// variant and `config.settings_for` supplies each step's own settings slice
/// as a pipe-call argument, never a `Timeframe` field.
pub fn databar_processing(timeframe: Timeframe) -> Timeframe {
  // Owner 2026-12-07: no settings bag on the pipe. The closed SourceBar at
  // the head of `sourcebar_list` names the interval; derive this interval's
  // slices HERE, then hand each step only the slice its own body reads.
  // R40 / R40-A / R41: ONE pipe shape, every step takes and returns a
  // Timeframe; adding a step is adding one `|>`.
  //
  // Owner 2026-12-11 (R95): this is the INNER pipe — it works on the bar in
  // hand (`working_databar`). It does NOT archive: `working_databar_archived(..)`
  // is the LAST step of the OUTER pipe (`sourcebar_ingested(..)`), so the three
  // steps the owner gave are three separate steps, not two.
  case list.first(timeframe.sourcebar_list) {
    Error(_) -> timeframe
    Ok(qualified) -> {
      let settings = config.settings_for(sourcebar.interval(qualified))
      timeframe
      |> calc_sma_series(settings.sma_tiny)
      |> calc_sma_series(settings.sma_small)
      |> calc_sma_series(settings.sma_medium)
      |> calc_sma_series(settings.sma_large)
      |> calc_sma_series(settings.sma_huge)
      |> calc_bb(settings.bollinger)
      |> calc_kdj(settings.kdj)
      |> bar_admitted
      |> leaves(settings.branch)
      |> branches(settings.branch)
      |> apply_manual_strategy
    }
  }
}

/// THE OUTER PIPE — the handover between the two eras, end to end (owner
/// 2026-12-11, R95). Owner verbatim: *"sourcebar_gate(sourcebar:) //
/// preparing sourcebar; timeframe |> sourcebar_to_databar(sourcebar:) // timeframe
/// gets the working_databar |> databar_processing // timeframe works on
/// working_databar |> working_databar_archived // timeframe archived
/// working_databar"*
///
/// The bar must already have PASSED the gate — this function is not a door.
/// R119: per-bar processing is located at the `Timeframe` level (`Timeframe` in,
/// `Timeframe` out; one interval slot of `Instrument.timeframes` changes, the
/// upper `Desk` holder is NOT disturbed). `emit` is passed through to the last
/// step `working_databar_archived(..)` which emits inside itself on archive —
/// never externally after a `Desk` round-trip. Inner `databar_processing(..)`
/// stays single-argument pure (R95).
pub fn sourcebar_ingested(
  timeframe: Timeframe,
  sourcebar: SourceBar,
  emit: fn(Timeframe) -> Nil,
) -> Timeframe {
  timeframe
  |> sourcebar_to_databar(sourcebar)
  |> databar_processing
  |> working_databar_archived(emit)
}

/// Step: UC-60 admission test on the bar the `calc_*` steps just computed (frozen glib
/// `timeframe.gleam:380-386, 394, 470-485`). Immediately after the computation
/// and before any consumer, `indicator.single_bar_test(..)` checks the seven bands
/// are strictly ordered. A bar it refuses is **not admitted**: its
/// `working_databar` goes back to `None` — the state between two bars — so every
/// downstream step (`leaves(..)` / `branches(..)` / `apply_manual_strategy(..)` / `working_databar_archived(..)`)
/// is a no-op and the bar never reaches a leaf, a branch, an action, an order, a
/// chart point or the history list. An accepted bar passes through unchanged.
/// `indicator.single_bar_test(..)` supplies the `BarError` that names the broken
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

/// The Bollinger step: a thin adapter calling `bollinger.band(..)` in the
/// module that owns the band, handing it ONLY the `BollingerSettings` slice
/// (contract `22-05-TIMEFRAME-CONTRACT.md` §2/§3). `working_databar` is in the
/// field; `None` is a no-op.
pub fn calc_bb(timeframe: Timeframe, settings: BollingerSettings) -> Timeframe {
  case timeframe.working_databar {
    None -> timeframe
    Some(working_databar) ->
      Timeframe(
        ..timeframe,
        working_databar: Some(bollinger.band(
          working_databar,
          timeframe.archived_databar,
          timeframe.databar_dict,
          settings,
        )),
      )
  }
}

/// The KDJ step: a thin adapter calling `kdj.kdj_stream(..)` in its own module,
/// handing it ONLY the `KdjSettings` slice. `None` is a no-op.
pub fn calc_kdj(timeframe: Timeframe, settings: KdjSettings) -> Timeframe {
  case timeframe.working_databar {
    None -> timeframe
    Some(working_databar) ->
      Timeframe(
        ..timeframe,
        working_databar: Some(kdj.kdj_stream(
          working_databar,
          timeframe.archived_databar,
          timeframe.databar_dict,
          settings,
        )),
      )
  }
}

/// ONE step per SMA series: hands the bar in hand, the previous bar
/// (`archived_databar` field), the settled dict (class B leaving bar only)
/// and the `SmaWindowSettings` slice to `sma.sma_series` — the module that owns
/// the five `sma_*` fields. `series` lives inside the slice (`settings.series`).
/// Subject first, returns the same `Timeframe` (R40 / R41).
pub fn calc_sma_series(
  timeframe: Timeframe,
  settings: SmaWindowSettings,
) -> Timeframe {
  case timeframe.working_databar {
    None -> timeframe
    Some(working_databar) ->
      Timeframe(
        ..timeframe,
        working_databar: Some(sma.sma_series(
          working_databar,
          timeframe.archived_databar,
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
/// lists are research records, NOT a mechanism: `branches(..)` reads the settled
/// FIELD, never a list. `settings` is a pipe-call argument (R40-A / R46): the
/// significance threshold is the branch's own number, never a Timeframe field.
pub fn leaves(timeframe: Timeframe, settings: BranchSettings) -> Timeframe {
  case timeframe.working_databar {
    None -> timeframe
    Some(working_databar) -> {
      // Frozen glib timeframe.gleam:515-535: born on this bar when the growing
      // twin is None; otherwise next_*_leaf settles / reborns.
      // Owner 2026-12-13 / 2026-12-15: the previous bar IS the archived bar.
      // There is no third bar: `archived_databar` is already an
      // `Option(DataBar)`, so there is no second wrapper to unwrap.
      // R110 (owner 2026-12-29): read it off the FIELD with 0 cost — `None`
      // means no previous bar exists, never a dict lookup by `idx - 1`.
      let archived_databar = timeframe.archived_databar
      let #(yin_leaf_settled, growing_yin_leaf) = case
        timeframe.growing_yin_leaf
      {
        None -> #(None, leaf.born_yin(working_databar))
        Some(growing_yin_leaf) ->
          case archived_databar {
            Some(databar) ->
              leaf.next_yin_leaf(working_databar, growing_yin_leaf, databar)
            None -> #(None, growing_yin_leaf)
          }
      }
      let #(yang_leaf_settled, growing_yang_leaf) = case
        timeframe.growing_yang_leaf
      {
        None -> #(None, leaf.born_yang(working_databar))
        Some(growing_yang_leaf) ->
          case archived_databar {
            Some(databar) ->
              leaf.next_yang_leaf(working_databar, growing_yang_leaf, databar)
            None -> #(None, growing_yang_leaf)
          }
      }
      // Frozen glib timeframe.gleam:542-545: the CMA is written onto the bar
      // carried by the GROWING twin after this bar's growth (on a death bar,
      // the newborn). Owner 2026-12-09 (R93 §3.3): the previous bar comes
      // from `archived_databar` — this module no longer hands the leaf module
      // a dict to dig in. A bar born this bar returns its own sma_tiny.
      // Owner 2026-12-15 (R101): the leaf module takes the bar and the
      // ARCHIVED bar (not the previous mean as a number), and the timeframe
      // writes the mean onto the bar — R41: a pipe step's shape is
      // `fn(Timeframe) -> Timeframe`, and the bar is the `working_databar`
      // FIELD, never a bar passed along the pipe.
      //
      // Owner 2026-12-15: there is no THIRD bar. The pipe carries ONE bar —
      // the one being worked on — and when it is finished it becomes the
      // archived one. So the rebuilt bar is still `working_databar` (Gleam's
      // shadowing): there is no `computed_databar` standing beside it.
      let working_databar =
        databar.DataBar(
          ..working_databar,
          yin_leaf_cma: leaf.leaf_cma(
            working_databar,
            archived_databar,
            growing_yin_leaf,
          ),
          yang_leaf_cma: leaf.leaf_cma(
            working_databar,
            archived_databar,
            growing_yang_leaf,
          ),
        )
      // R68 + owner 2026-12-05: record settled leaves in Dicts keyed by the
      // leaf's OWN start_bar (the whole DataBar, not its idx). Complete dict
      // takes size >= 2 (glib law 4); significant dict also needs the branch's
      // count. These are research RECORDS — `branches(..)` reads the settled FIELD
      // above, never these dicts (glib timeframe.gleam:120-127).
      let yin_leaf_dict =
        insert_if_listed(
          yin_leaf_settled,
          working_databar,
          timeframe.yin_leaf_dict,
        )
      let yang_leaf_dict =
        insert_if_listed(
          yang_leaf_settled,
          working_databar,
          timeframe.yang_leaf_dict,
        )
      let signif_yin_leaf_dict =
        insert_if_significant(
          yin_leaf_settled,
          working_databar,
          settings.branch_exit_leaf_size,
          timeframe.signif_yin_leaf_dict,
        )
      let signif_yang_leaf_dict =
        insert_if_significant(
          yang_leaf_settled,
          working_databar,
          settings.branch_exit_leaf_size,
          timeframe.signif_yang_leaf_dict,
        )
      // R40/R42: settled leaves are FIELDS, not a tuple handed to branches;
      // every step takes and returns only Timeframe.
      Timeframe(
        ..timeframe,
        working_databar: Some(working_databar),
        growing_yin_leaf: Some(growing_yin_leaf),
        growing_yang_leaf: Some(growing_yang_leaf),
        yin_leaf_settled: yin_leaf_settled,
        yang_leaf_settled: yang_leaf_settled,
        yin_leaf_dict: yin_leaf_dict,
        yang_leaf_dict: yang_leaf_dict,
        signif_yin_leaf_dict: signif_yin_leaf_dict,
        signif_yang_leaf_dict: signif_yang_leaf_dict,
      )
    }
  }
}

/// R68 + owner 2026-12-05: insert a settled leaf into the complete dict iff
/// it spans >= 2 bars (frozen glib `listed_leaf`, :457-469). KEY = the leaf's
/// OWN `start_bar` (whole DataBar, read as a field — R88). A one-bar leaf
/// settles and is not inserted. `leaf.leaf_size(..)` is the same idx arithmetic (R6).
fn insert_if_listed(
  data_leaf_settled: Option(DataLeaf),
  working_databar: DataBar,
  data_leaf_dict: Dict(DataBar, DataLeaf),
) -> Dict(DataBar, DataLeaf) {
  case data_leaf_settled {
    Some(data_leaf) ->
      case leaf.leaf_size(data_leaf, working_databar) >= 2 {
        True -> dict.insert(data_leaf_dict, data_leaf.start_bar, data_leaf)
        False -> data_leaf_dict
      }
    None -> data_leaf_dict
  }
}

/// R68 + owner 2026-12-05: insert a settled leaf into the significant dict iff
/// it reached the branch's own closing number (frozen glib `significant_leaf`,
/// :574-593). That number belongs to the branch (UC-51), so it arrives from
/// `settings`. KEY = `data_leaf.start_bar`, same as the complete dict.
fn insert_if_significant(
  data_leaf_settled: Option(DataLeaf),
  working_databar: DataBar,
  branch_exit_leaf_size: Int,
  data_leaf_dict: Dict(DataBar, DataLeaf),
) -> Dict(DataBar, DataLeaf) {
  case data_leaf_settled {
    Some(data_leaf) ->
      case leaf.leaf_size(data_leaf, working_databar) >= branch_exit_leaf_size {
        True -> dict.insert(data_leaf_dict, data_leaf.start_bar, data_leaf)
        False -> data_leaf_dict
      }
    None -> data_leaf_dict
  }
}

/// Step: branches; reads the settled leaf fields off the record and the
/// `branch_exit_leaf_size` for this interval out of `settings` (the branch's
/// OWN closing count, glib `config.gleam:259-274`) to hand to
/// `branch.next_yang_branch(..)` / `next_yin_branch(..)`. It arrives as a pipe-call
/// argument (R40-A / R50), never as a `Timeframe` field (R46).
pub fn branches(timeframe: Timeframe, settings: BranchSettings) -> Timeframe {
  case timeframe.working_databar {
    None -> timeframe
    Some(working_databar) -> {
      // Frozen glib timeframe.gleam:638-702. The exit count is THIS interval's
      // branch rule, passed as a pipe-call argument (R40-A / R50), never a
      // Timeframe field (R46). The old no-arg branch.branch_exit_leaf_size()
      // was deleted — this value is its one real consumer.
      // glib: yin leaves settle -> feed the YANG branch (the opposite polarity
      // rides them, R2); the settled leaf's corner becomes its start_bar (R4/R5).
      let yin_leaf_settled = timeframe.yin_leaf_settled
      let yang_leaf_settled = timeframe.yang_leaf_settled
      // A branch is recognised on the bar a leaf of the opposite class STARTS
      // (R4): the growing twin's start_bar.idx == this bar. A growing twin
      // implies `leaves(..)` ran, so both are Some; match explicitly (core §7).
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
            settings.branch_exit_leaf_size,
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
            settings.branch_exit_leaf_size,
          )
        None -> #(None, timeframe.growing_yin_branch)
      }
      // Owner 2026-12-05: an exited branch is inserted keyed by the working
      // bar it was found dead on — `working_databar`, which IS `exit_bar`
      // (branch.gleam:326). Growing branches are carried, never rebuilt.
      let yang_branch_dict = case yang_exited {
        Some(exited_branch) ->
          dict.insert(
            timeframe.yang_branch_dict,
            working_databar,
            exited_branch,
          )
        None -> timeframe.yang_branch_dict
      }
      let yin_branch_dict = case yin_exited {
        Some(exited_branch) ->
          dict.insert(timeframe.yin_branch_dict, working_databar, exited_branch)
        None -> timeframe.yin_branch_dict
      }
      Timeframe(
        ..timeframe,
        growing_yang_branch: growing_yang_branch,
        growing_yin_branch: growing_yin_branch,
        yang_branch_dict: yang_branch_dict,
        yin_branch_dict: yin_branch_dict,
      )
    }
  }
}

/// The idx of a leaf's `start_bar` — R4's one recognition comparison. Reads
/// one field off the bar the leaf already holds; no list walk (R39).
fn start_idx_of_leaf(data_leaf: DataLeaf) -> Int {
  data_leaf.start_bar.idx
}

/// Step: `apply_manual_strategy` (owner R95 pipe step name), writing an
/// `Action` on the `working_databar` field (`DataBar.action`, R39 / R112).
/// Implements `.planning/phases/22-top-down-rebuild/22-06-PLAN.md` §1.
/// Rules (R112 + R112 补正, owner verbatim 22:27: *"上一根 action 是 Buy/Hold
/// ⇒ Hold；不是 Buy/Hold ⇒ Watch （所以，第一根是Watch，不变）"*):
/// recognised yang -> `Buy`; exited yang -> `Sell`; otherwise read
/// `archived_databar.action` (previous archived bar, O(1) field read, no
/// `databar_dict` lookup per R110): `Buy`/`Hold` -> `Hold`, else `Watch`; no
/// archived bar (first bar) -> `Watch`. `working_databar == None` -> unchanged.
/// READS: `working_databar`, `growing_yang_branch`, `yang_branch_dict`,
/// `archived_databar`. WRITES: `working_databar.action` only.
pub fn apply_manual_strategy(timeframe: Timeframe) -> Timeframe {
  case timeframe.working_databar {
    None -> timeframe
    Some(working_databar) -> {
      // Manual strategy trades ONLY the YangBranch (UC-62). Recognition = its
      // enter_bar is this bar; exit = yang branch found dead keyed by THIS bar
      // in `yang_branch_dict` (O(1) dict.get, never `databar_dict`).
      let recognised_yang =
        branch.recognised_this_bar(
          timeframe.growing_yang_branch,
          working_databar.idx,
        )
      let exited_yang = case
        dict.get(timeframe.yang_branch_dict, working_databar)
      {
        Ok(_) -> True
        Error(_) -> False
      }
      let bar_action = case recognised_yang, exited_yang {
        True, _ -> action.Buy
        _, True -> action.Sell
        False, False ->
          // R112 补正: previous action Buy/Hold -> Hold, else Watch; first bar
          // (archived_databar None) -> Watch. Reads `archived_databar.action`
          // directly (R110: `archived_databar` IS the last archived bar, held in
          // O(1) field reach — zero dict lookup, no duplicate Timeframe field).
          case timeframe.archived_databar {
            Some(previous_bar) ->
              case previous_bar.action {
                action.Buy | action.Hold -> action.Hold
                action.Sell | action.Watch -> action.Watch
              }
            None -> action.Watch
          }
      }
      Timeframe(
        ..timeframe,
        working_databar: Some(
          databar.DataBar(..working_databar, action: bar_action),
        ),
      )
    }
  }
}

/// Archive the working databar into `databar_dict`. Takes NO bar argument:
/// the bar archived is the one in the field (R39 / R41).
/// R119 (owner 2027-01-01 19:38, verbatim): *"可以直接放在 working_databar_archived()
/// 里面去调用或者用通俗说法，所谓 emit event"*. The control trigger from model to
/// view lives INSIDE this step, right after the new `Timeframe` record is built:
/// in `Some(working_databar)` it first builds `archived_timeframe` (so the passed
/// value already has `working_databar: None`, the new `archived_databar` and the
/// updated `databar_dict` — the quiescent instant before the next bar arrives,
/// R118 §2), then calls `emit(archived_timeframe)` once and returns
/// `archived_timeframe`. The `None` branch returns `timeframe` unchanged and
/// NEVER calls `emit` — no archive means no UI update by construction (R58).
/// `emit` is a closure baked at the wiring site (R40-A, R58: channel captured
/// in closure, never stored as a field on `Timeframe` or `DataBar`); this module
/// imports no UI and names no View (R60).
pub fn working_databar_archived(
  timeframe: Timeframe,
  emit: fn(Timeframe) -> Nil,
) -> Timeframe {
  // R39 / R41: take the ONE databar in the field (no bar argument). Phase 10 S1:
  // key it by THAT bar's own idx — working_databar is the single source of
  // truth, no `dict.size(..) - 1` / max-idx guessing — and clear the field back
  // to None (DICT-REFACTOR-ANALYSIS:50-51; 10-00-PLAN §2).
  case timeframe.working_databar {
    None -> timeframe
    Some(working_databar) -> {
      let archived_timeframe =
        Timeframe(
          ..timeframe,
          working_databar: None,
          // Owner 2026-12-09 (R93 §3): the archived bar is HELD, not just
          // stored. The next bar then has its predecessor at hand — its idx and
          // the values computed on it — without a lookup (R93 §3's two uses:
          // *"新bar到来时就方便获得idx，也能方便某些技术指标计算以及策略分析"*).
          // It is a reference, not a second carrier: `databar_dict` below still
          // holds every settled bar (R93 §1).
          archived_databar: Some(working_databar),
          databar_dict: dict.insert(
            timeframe.databar_dict,
            working_databar.idx,
            working_databar,
          ),
        )
      emit(archived_timeframe)
      archived_timeframe
    }
  }
}
/// (owner 2026-12-05: the next bar's idx
/// is the archived bar's idx plus one, read by the step that births the
/// next bar; no function reads the archived count for an index.)
