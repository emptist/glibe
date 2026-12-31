//// The branches — `YinBranch` / `YangBranch` and every function that builds
//// or reads one. Implements
//// `.planning/phases/02-domain-stream/02-02-PLAN.md`.
////
//// This module owns `DataBranch` and its measurements: a function here
//// constructs one, reads one of its four bars, or computes a measurement
//// for a report or projection boundary (R20 / R30). In frozen glib those
//// boundary readers were `web/branch_view.gleam` and `census.gleam`; glibe's
//// Plushie View / report projection layer is a later milestone (22-00 master
//// plan §5.4 line 203), so the measurement readers stay registered in
//// `docs/DEBT-REGISTER.md` (R105: a missing reader is a gap, not a fake hook).
//// `timeframe.branches(..)` reads the
//// `Timeframe.yin_leaf_settled` / `yang_leaf_settled` fields, calls these
//// functions, and writes `growing_yin_branch` / `growing_yang_branch` and
//// `yin_branch_dict` / `yang_branch_dict` back onto the record (R40 / R41;
//// 2026-12-05: lists became dicts keyed by the exit bar).
//// `timeframe.apply_manual_strategy(..)` reads `enter_bar` / `exit_bar` from the record to
//// put the decision on the `working_databar` (R11). This module is upstream of
//// `glibe/timeframe` and never imports it (R50).
////
//// R2 (owner, verbatim): *"branches are conceptually a group of leaves"* —
//// a `YangBranch` rides yin leaves and a `YinBranch` rides yang leaves.
//// R4 (owner, verbatim): recognition is one line, `growing_yang_branch` is
//// `None` AND `working_databar.idx == growing_yin_leaf.start_bar.idx`.
//// R5 (owner, verbatim): *"since it has been dead for a while, it is not
//// the death bar"* — `end_bar` is where the branch died, `exit_bar` is
//// where it was found dead later. R1 (owner, verbatim) *"a structure
//// doesn't have an end_bar unless it is ended"* makes both `Option`.
//// R11: `enter_bar` / `exit_bar` ARE the manual enter and exit; there is
//// no second strategy and no provisional field for either (R38 / R39).
////
//// R6 (owner, verbatim): *"closing is a length test, never a price test"* —
//// `branch_size(..)` and `leaf.leaf_size(..)` are counts of bars, never prices.
//// R5 / R6 name the closing count `branch_exit_leaf_size`. That count is
//// THIS module's rule: `timeframe.branches(..)` reads it from
//// `IntervalSettings.branch_exit_leaf_size` and hands it to
//// `next_yang_branch(..)` / `next_yin_branch(..)`, which compare the growing leaf's
//// length against it.
//// No step of the pipeline carries it as an extra argument, and no other
//// layer owns a branch's closing rule (R50). Each `todo as "..."` says
//// what its body has to write (R19); `gleam build --warnings-as-errors`
//// reports each one until it is written.
////
//// R19 status (2026-11-23): 13 bodies filled — four bar readers
//// (`start_bar` / `enter_bar` / `end_bar` / `exit_bar`; DELETED 2026-12-05:
//// field wrappers, fields read directly — see note below), `lower_case_type_name(..)`,
//// `recognised_this_bar(..)`, `recognised_start_idx(..)` (`exited_branch` DELETED
//// 2026-12-05: the dict-version exit test is `dict.get` in `timeframe.apply_manual_strategy(..)`),
//// `start_end_move(..)` / `enter_exit_move(..)` (both call `move.move_between(..)`, whose
//// three numbers are named by the `Move` type), `next_yang/yin_branch` (closing
//// rules from frozen glib `branch.gleam:346-424`), and `branch_size(..)`
//// (2026-11-23: signature corrected to `Option` — a growing branch has no
//// exit_bar/end_bar, so a bare value was a type that let a wrong question be
//// asked; R1 / core §2).
//// `move_between(..)` itself MOVED to `move.gleam` on 2026-11-23 — it belongs with
//// the `Move` type it produces, not with the branch windows that call it.
//// No `todo` remains here. The old no-arg `branch_exit_leaf_size()` was DELETED:
//// the closing count is per-interval and already lives in `config`'s
//// `branch_exit_leaf_size` table, read by `config.for_interval(..)` into
//// `IntervalSettings.branch_exit_leaf_size` and passed by `timeframe.branches(..)`
//// to `next_yang/yin_branch`. A no-arg function had zero callers and could not
//// express the interval it needs (R49 / core §5); the settings parameter chain
//// IS its real consumer.
////
//// RENAMED 2026-11-23 (owner: *"branch_stat and recognised_move 存在命名不当的
//// 问题"*): `branch_stat` -> `start_end_move(..)`, `recognised_move` ->
//// `enter_exit_move(..)`. Both names now say WHICH PAIR of bars they measure, the
//// way glib's own page already spelled them: glib `web/branch_view.gleam:91`
//// has a private `fn start_end_move`, and its JSON keys are `start_end` /
//// `enter_exit` (`:123,126`; glib `DESIGN.md:2440` — *"start_end for what the
//// structure made, enter_exit for what a trader could have acted on"*). The old
//// `recognised_move` also STOLE a word: NAMING.md 1.23 pins `recognised` to
//// `enter_bar` ALONE (*"the bar it was identified, found, discovered"*), so
//// naming a whole WINDOW `recognised_move` broke "one word, one moment" and
//// "one concept, one name". The old `branch_stat` was also vague (statistics?
//// status?) and asymmetric with its sibling — both return the same triple.
//// `move_between(..)` keeps its name: it is the general two-bar measurement and
//// knows whose bars it measures not at all.
////
//// MOVED 2026-11-23 (owner: *"注意 move 这个function，从move这个名字完全看不出
//// 他 return的东西……但是这正好说明，命名太差了"* + *"当这 move 和 move_between
//// 同时存在于一个 module 的时候，move 这个名字误导就更强烈"*): the measurement
//// itself now lives in ITS OWN module, `glibe/move.gleam`, as a named type
//// `Move(magnitude, duration, per_bar)`. Two defects closed:
////   1. the return value had NO NAME — it was a bare `#(Float, Float, Float)`,
////      so three positions with no labels; now the value says what it is;
////   2. `move` meant BOTH the concept (a span between two bars) AND the
////      first returned number (a share) — one word, two things, in one
////      module. Now this module holds only the two branch-shaped WINDOWS that
////      produce a measurement, and `move.gleam` holds the measurement.
//// `move_between(..)` moved with the type; the two functions below call
//// `move.move_between(..)`. See `docs/RULINGS.md` R52.

import gleam/option.{type Option, None, Some}
import glibe/databar.{type DataBar, DataBar}
import glibe/leaf.{type DataLeaf}
import glibe/move.{type Move, move_between}

/// The four bars a branch is: where the move opened, where it was
/// recognised, where it actually died, and where it was found dead (R5).
/// `end_bar` / `exit_bar` are `None` while the branch grows (R1).
/// `timeframe.branches(..)` writes all four; `timeframe.apply_manual_strategy(..)` reads
/// `enter_bar` / `exit_bar` (R11).
pub type DataBranch {
  /// Rides yang leaves (R2). `timeframe.branches(..)` holds it in
  /// `growing_yin_branch` and archives it into `yin_branch_dict`.
  YinBranch(
    start_bar: DataBar,
    enter_bar: DataBar,
    end_bar: Option(DataBar),
    exit_bar: Option(DataBar),
  )
  /// Rides yin leaves (R2). `timeframe.branches(..)` holds it in
  /// `growing_yang_branch` and archives it into `yang_branch_dict`.
  YangBranch(
    start_bar: DataBar,
    enter_bar: DataBar,
    end_bar: Option(DataBar),
    exit_bar: Option(DataBar),
  )
}

// The four bars of a DataBranch (start_bar / enter_bar / end_bar / exit_bar)
// are FIELDS, read directly as `branch.start_bar` etc. (owner 2026-12-05:
// they are fields, never accessor functions). Gleam allows field access on a
// multi-variant custom type when every variant carries that field; verified
// by gleam check. No accessor wrappers: a function that only returns a field
// is not Gleam.

/// How many bars the branch spans, `start_bar` to `exit_bar`, both ends
/// inclusive (R6). A growing branch has no `exit_bar` and therefore NO size —
/// `None`, never a bare `Int` (R1: a wrong-but-well-formed value must be
/// unrepresentable; core §2). `exit_bar.idx - start_bar.idx + 1`, no list walk.
pub fn branch_size(branch: DataBranch) -> Option(Int) {
  case branch.exit_bar {
    None -> None
    Some(exit_databar) -> {
      let DataBar(idx: exit_idx, ..) = exit_databar
      let DataBar(idx: start_idx, ..) = branch.start_bar
      Some(exit_idx - start_idx + 1)
    }
  }
}

/// The lower-case whole type name of a `YinBranch` or a `YangBranch`:
/// `"yin_branch"` or `"yang_branch"`, projected from the constructor so the
/// text cannot contradict the value it names (R2 / R13).
///
/// Owner law: never use half of a type's name (*"You should never use a yin
/// or yang instead of the whole type name"*, NAMING 1.25 [user 2026-10-12]),
/// and keep one shared name across modules (*"you should use the well designed
/// name, since you can as well need the lower_case_type_name in other modules,
/// this give you some consistency"* [user 2026-10-21]). Shape matches frozen
/// `glib/src/glib/branch.gleam:77-82`.
///
/// Readers in frozen glib are boundary/report callers only (never the fold):
/// `glib/src/glib/web/branch_view.gleam:120` (`branch_name` field) and
/// `glib/src/glib/census.gleam:176,306` (report lines). In glibe the report /
/// Plushie projection layer that will call it is not built yet, so it stays
/// listed in `docs/DEAD-CODE-ALLOWED.txt` and `docs/DEBT-REGISTER.md` (R105).
pub fn lower_case_type_name(data_branch: DataBranch) -> String {
  case data_branch {
    YinBranch(..) -> "yin_branch"
    YangBranch(..) -> "yang_branch"
  }
}

/// Three measurements of an ENDED branch, taken over `start_bar` -> `end_bar`
/// — the move the STRUCTURE made, from its corner to where it actually died.
/// `start_end_move(..)` reads `start_bar` and `end_bar` and hands them to
/// `move.move_between(..)`. A growing branch has no `end_bar` to measure, so
/// the result is `None` (R1 / core §2), never a bare `Move`.
///
/// Frozen glib readers (R105 debt in glibe until the projection/report layer
/// lands): `glib/src/glib/web/branch_view.gleam:91,123` (the `start_end` pair)
/// and `glib/src/glib/census.gleam:453` (move statistics over ended branches,
/// calling the same measurement as glib `branch_stat(..)`).
///
/// The name says the PAIR it measures, because the sibling `enter_exit_move(..)`
/// measures a different pair and both return the same `Move` — the old names
/// (`branch_stat` / `recognised_move`) did not, and one of them took a word
/// NAMING.md 1.23 had already pinned to `enter_bar` alone. See the module
/// header for the rename record.
pub fn start_end_move(branch: DataBranch) -> Option(Move) {
  case branch.end_bar {
    None -> None
    Some(end_databar) -> Some(move_between(branch.start_bar, end_databar))
  }
}

/// The actionable window of a branch, `enter_bar` to `exit_bar` (R11) — the
/// move anyone could have acted on, from the bar it was recognised to the bar
/// it was recognised as dead. `None` while no `exit_bar` exists, because one
/// end of a move is not a move (R1 / R5). It calls `move.move_between(..)`.
///
/// Frozen glib reader: `glib/src/glib/web/branch_view.gleam:126` (the
/// `enter_exit` pair from glib `recognised_move(..)`). Registered as R105 projection
/// debt in glibe until the report / Plushie projection layer is built.
///
/// `enter_exit_move(..)` says the PAIR it measures. The old name `recognised_move`
/// said something else: NAMING.md 1.23 gives `recognised` to `enter_bar` alone
/// (*"the bar it was identified, found, discovered"*), so that name both stole
/// a word from one bar and hid the second end of the window it measured.
pub fn enter_exit_move(branch: DataBranch) -> Option(Move) {
  // R11/R1: one end of a move is not a move, so no exit_bar means no answer.
  // When it exists, the actionable window is enter -> exit; end_bar is a
  // different (magnitude) question that start_end_move asks.
  case branch.exit_bar {
    None -> None
    Some(exit_databar) -> Some(move_between(branch.enter_bar, exit_databar))
  }
}

/// R4's one-line recognition question: was this branch recognised on this
/// bar? `timeframe.apply_manual_strategy(..)` passes `working_databar.idx` and reads the
/// answer on the same bar it reads `enter_bar` (R11). `None` names a
/// branch not in hand.
pub fn recognised_this_bar(branch: Option(DataBranch), idx: Int) -> Bool {
  case branch {
    None -> False
    Some(data_branch) -> {
      let DataBar(idx: enter_idx, ..) = data_branch.enter_bar
      enter_idx == idx
    }
  }
}

/// `start_bar.idx` of a branch that was recognised, and `None` otherwise.
/// `timeframe.apply_manual_strategy(..)` reads it only on the bar a branch was recognised
/// (R4 / R11); `recognised` is that step's answer from
/// `recognised_this_bar(..)`, so no branch is looked up a second time.
pub fn recognised_start_idx(
  branch: Option(DataBranch),
  recognised: Bool,
) -> Option(Int) {
  case branch, recognised {
    Some(data_branch), True -> {
      let DataBar(idx: start_idx, ..) = data_branch.start_bar
      Some(start_idx)
    }
    _, _ -> None
  }
}

// (owner 2026-12-05: the former `exited_branch(list, idx)` is gone. Exits are
// now in `Timeframe.yang_branch_dict` / `yin_branch_dict`, keyed by the exit
// bar itself; `timeframe.apply_manual_strategy(..)` uses `dict.get(dict, working_databar)` —
// a list-head comparison has no place once the carrier is a dict.)

/// One bar of a `YangBranch`'s life (rides yin leaves, R2).
/// `timeframe.branches(..)` returns `#(exited, growing)`: the first goes into
/// `yang_branch_dict`, the second back into `growing_yang_branch`.
/// `yin_leaf_settled` is the leaf that settled this bar, read only to take
/// the new branch's `start_bar` from its `corner_bar` (R4 / R5);
/// `growing_yin_leaf` is the leaf whose length closes the branch (R6);
/// `branch_exit_leaf_size` is that count of bars, named by R5 / R6 and read
/// by `timeframe.branches(..)` from `IntervalSettings.branch_exit_leaf_size`.
pub fn next_yang_branch(
  growing_yang_branch: Option(DataBranch),
  databar: DataBar,
  yin_leaf_settled: Option(DataLeaf),
  growing_yin_leaf: DataLeaf,
  recognised: Bool,
  branch_exit_leaf_size: Int,
) -> #(Option(DataBranch), Option(DataBranch)) {
  // Frozen glib `branch.gleam:354-383`. A yang branch rides yin leaves (R2).
  case growing_yang_branch {
    // Birth on recognition from the just-settled leaf's corner_bar (R4/R5);
    // databar is the manual enter point (R11); no late bars while growing (R1).
    None ->
      case recognised, yin_leaf_settled {
        True, Some(data_leaf) -> #(
          None,
          Some(YangBranch(
            start_bar: data_leaf.corner_bar,
            enter_bar: databar,
            end_bar: None,
            exit_bar: None,
          )),
        )
        _, _ -> #(None, None)
      }
    // Closing is a LENGTH test, never a price test (R6): when the growing yin
    // leaf has lived branch_exit_leaf_size bars, end_bar = where it died (the
    // leaf's start), exit_bar = this bar (found dead). Both late bars filled
    // here only.
    Some(data_branch) ->
      case leaf.leaf_size(growing_yin_leaf, databar) >= branch_exit_leaf_size {
        True -> #(
          Some(YangBranch(
            start_bar: data_branch.start_bar,
            enter_bar: data_branch.enter_bar,
            end_bar: Some(growing_yin_leaf.start_bar),
            exit_bar: Some(databar),
          )),
          None,
        )
        // Carried, not rebuilt: nothing about a growing branch changes until
        // the bar it is recognised as dead on.
        False -> #(None, Some(data_branch))
      }
  }
}

/// The mirror of `next_yang_branch(..)` — a `YinBranch` rides yang leaves
/// (R2). `timeframe.branches(..)` writes the same two returned values into
/// `yin_branch_dict` / `growing_yin_branch`; every rule above holds with
/// the polarities swapped (R4 / R5 / R6 / R40-A), including the comparison
/// against `branch_exit_leaf_size`.
pub fn next_yin_branch(
  growing_yin_branch: Option(DataBranch),
  databar: DataBar,
  yang_leaf_settled: Option(DataLeaf),
  growing_yang_leaf: DataLeaf,
  recognised: Bool,
  branch_exit_leaf_size: Int,
) -> #(Option(DataBranch), Option(DataBranch)) {
  // Frozen glib `branch.gleam:396-423` — the mirror for YinBranch: a yin branch
  // rides yang leaves (R2); the rule is identical with polarities swapped.
  case growing_yin_branch {
    None ->
      case recognised, yang_leaf_settled {
        True, Some(data_leaf) -> #(
          None,
          Some(YinBranch(
            start_bar: data_leaf.corner_bar,
            enter_bar: databar,
            end_bar: None,
            exit_bar: None,
          )),
        )
        _, _ -> #(None, None)
      }
    Some(data_branch) ->
      case leaf.leaf_size(growing_yang_leaf, databar) >= branch_exit_leaf_size {
        True -> #(
          Some(YinBranch(
            start_bar: data_branch.start_bar,
            enter_bar: data_branch.enter_bar,
            end_bar: Some(growing_yang_leaf.start_bar),
            exit_bar: Some(databar),
          )),
          None,
        )
        False -> #(None, Some(data_branch))
      }
  }
}
