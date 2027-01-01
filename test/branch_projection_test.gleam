//// Behaviour RED/GREEN tests for `src/view/branch_projection.gleam` (22-15 UI-B).
//// Implements `.planning/phases/22-top-down-rebuild/22-15-PLAN.md` §4.

import gleam/option.{None, Some}
import gleam/time/timestamp
import glibe/action.{Buy}
import glibe/branch.{YangBranch, YinBranch}
import glibe/databar.{type DataBar, DataBar}
import glibe/move.{Move}
import view/branch_projection.{BranchSummary}

fn bar_at(idx: Int, sma_tiny: Float) -> DataBar {
  DataBar(
    idx: idx,
    timestamp: timestamp.from_unix_seconds(1_700_000_000 + idx),
    open: 100.0,
    high: 102.0,
    low: 99.0,
    close: 101.0,
    volume: 100,
    action: Buy,
    sma_tiny: sma_tiny,
    sma_small: 100.0,
    sma_medium: 100.0,
    sma_large: 100.0,
    sma_huge: 100.0,
    bb_m: 100.0,
    bb_u3: 110.0,
    bb_l3: 90.0,
    bb_u2: 106.0,
    bb_u1: 103.0,
    bb_l1: 97.0,
    bb_l2: 94.0,
    sigma_n: 20,
    sigma_mean: 100.0,
    sigma_m2: 1.0,
    rsv: 50.0,
    k: 50.0,
    d: 50.0,
    j: 50.0,
    m: 50.0,
    kdj_h: 102.0,
    kdj_h_idx: 10,
    kdj_l: 99.0,
    kdj_l_idx: 10,
    yin_leaf_cma: 100.0,
    yang_leaf_cma: 100.0,
  )
}

pub fn ended_yang_branch_summary_all_four_windows_exact_test() {
  let branch =
    YangBranch(
      start_bar: bar_at(10, 100.0),
      enter_bar: bar_at(11, 200.0),
      end_bar: Some(bar_at(13, 150.0)),
      exit_bar: Some(bar_at(14, 250.0)),
    )
  let expected =
    BranchSummary(
      type_name: "yang_branch",
      branch_size: Some(5),
      start_end_move: Some(Move(magnitude: 0.5, duration: 4, per_bar: 0.125)),
      enter_exit_move: Some(Move(magnitude: 0.25, duration: 4, per_bar: 0.0625)),
    )
  assert branch_projection.branch_summary(branch) == expected
}

pub fn growing_yin_branch_summary_has_no_size_or_moves_test() {
  let branch =
    YinBranch(
      start_bar: bar_at(10, 100.0),
      enter_bar: bar_at(11, 90.0),
      end_bar: None,
      exit_bar: None,
    )
  let expected =
    BranchSummary(
      type_name: "yin_branch",
      branch_size: None,
      start_end_move: None,
      enter_exit_move: None,
    )
  assert branch_projection.branch_summary(branch) == expected
}

pub fn end_without_exit_gives_start_end_move_only_test() {
  let branch =
    YinBranch(
      start_bar: bar_at(10, 100.0),
      enter_bar: bar_at(11, 95.0),
      end_bar: Some(bar_at(13, 75.0)),
      exit_bar: None,
    )
  let expected =
    BranchSummary(
      type_name: "yin_branch",
      branch_size: None,
      start_end_move: Some(Move(magnitude: -0.25, duration: 4, per_bar: -0.0625)),
      enter_exit_move: None,
    )
  assert branch_projection.branch_summary(branch) == expected
}
