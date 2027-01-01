//// Read-only display projection of a domain `DataBranch` for UI panels and
//// reports. Implements `.planning/phases/22-top-down-rebuild/22-15-PLAN.md`
//// (module UI-B) and `docs/DESIGN-2027-01-01-overall-architecture.md` §2/§5.
////
//// OWNERSHIP (R50 / R105 / R116.3): this module owns the summary record shown
//// for one branch on screen. It is a boundary/report reader of the branch
//// measurements — never part of the fold or strategy engine. Being its
//// caller gives `branch.lower_case_type_name(..)`, `branch.branch_size(..)`,
//// `branch.start_end_move(..)` and `branch.enter_exit_move(..)` real `src/`
//// call sites, closing their R105 application-layer debt (owner 2026-12-16:
//// the view layer was lost in an earlier rewrite; UI = Plushie per R116.6).
////
//// READS: `branch` (one `DataBranch` value). WRITES: returns one pure Gleam
//// `BranchSummary` value; no `plushie` import, no `bar_stream_chart` import,
//// no mutation, no IO.

import gleam/option.{type Option}
import glibe/branch.{type DataBranch}
import glibe/move.{type Move}

/// What the UI shows about one branch: its whole lower-case type name
/// (`"yin_branch"` or `"yang_branch"`), inclusive bar span to `exit_bar`
/// (`None` while growing), the structural `start_bar -> end_bar` move, and
/// the actionable `enter_bar -> exit_bar` move. Each `Option` field is `None`
/// when its window is incomplete (R1: never a fabricated number).
pub type BranchSummary {
  BranchSummary(
    type_name: String,
    branch_size: Option(Int),
    start_end_move: Option(Move),
    enter_exit_move: Option(Move),
  )
}

/// Build a `BranchSummary` from `branch` by reading its four branch
/// measurement functions. Pure projection entry: UI screens / report callers
/// call `branch_summary(..)` with the branch they display.
pub fn branch_summary(branch: DataBranch) -> BranchSummary {
  BranchSummary(
    type_name: branch.lower_case_type_name(branch),
    branch_size: branch.branch_size(branch),
    start_end_move: branch.start_end_move(branch),
    enter_exit_move: branch.enter_exit_move(branch),
  )
}
