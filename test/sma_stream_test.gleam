//// Behavior tests for the O(1) SMA recurrence's three branches. Implements
//// `.planning/BRIEF.md`. Before these, `sma_stream` had no direct assertion —
//// only indirect coverage through `indicator` (TEST-AUDIT 2026-11-27).
//// The real `DataBar` is used: `sma.sma_of`/`set_sma_of` ARE the accessors
//// `sma_stream` is written against, and `close` is the raw value.

import gleam/dict
import gleam/option
import gleam/time/timestamp
import glibe/config.{SmaTiny}
import glibe/databar.{type DataBar, DataBar}
import glibe/sma
import glibe/trading/signal

fn databar(idx: Int, close: Float, sma_tiny: Float) -> DataBar {
  DataBar(
    idx: idx,
    timestamp: timestamp.from_unix_seconds(1_499_040_000),
    open: 0.0,
    high: 0.0,
    low: 0.0,
    close: close,
    volume: 0,
    signal: signal.SignalNoSignal,
    sma_tiny: sma_tiny,
    sma_small: 0.0,
    sma_medium: 0.0,
    sma_large: 0.0,
    sma_huge: 0.0,
    bb_m: 0.0,
    bb_u3: 0.0,
    bb_l3: 0.0,
    bb_u2: 0.0,
    bb_u1: 0.0,
    bb_l1: 0.0,
    bb_l2: 0.0,
    sigma_n: 0,
    sigma_mean: 0.0,
    sigma_m2: 0.0,
    k: 0.0,
    d: 0.0,
    j: 0.0,
    rsv: 0.0,
    m: 0.0,
    kdj_h: 0.0,
    kdj_l: 0.0,
    kdj_h_idx: 0,
    kdj_l_idx: 0,
    yin_leaf_cma: 0.0,
    yang_leaf_cma: 0.0,
  )
}

fn read_mean(databar: DataBar) -> Float {
  sma.sma_of(databar, SmaTiny)
}

fn write_mean(databar: DataBar, sma_value: Float) -> DataBar {
  sma.set_sma_of(databar, SmaTiny, sma_value)
}

pub fn sma_stream_empty_settled_is_own_value_test() {
  // Owner 2026-12-11 (R94 §1.1): the previous bar is handed IN.
  let computed_databar =
    sma.sma_stream(
      databar(0, 5.0, 0.0),
      option.None,
      0,
      dict.new(),
      3,
      databar_close,
      read_mean,
      write_mean,
    )
  assert read_mean(computed_databar) == 5.0
}

pub fn sma_stream_partial_window_averages_held_test() {
  // Phase 10 S1: one settled databar at idx 0 with carried sma_tiny 4.0;
  // working idx 1; size 3; arriving 6.0 → (4+6)/2 = 5.0.
  let previous = databar(0, 4.0, 4.0)
  let databar_dict = dict.from_list([#(0, previous)])
  let computed_databar =
    sma.sma_stream(
      databar(1, 6.0, 0.0),
      option.Some(previous),
      dict.size(databar_dict),
      databar_dict,
      3,
      databar_close,
      read_mean,
      write_mean,
    )
  assert read_mean(computed_databar) == 5.0
}

pub fn sma_stream_full_window_subtracts_leaving_databar_test() {
  // Phase 10 S1: settled idx 1 (head, carried sma_tiny 9.0) and idx 0
  // (close 4.0). Working idx 2; size 2; leaving idx = 2 - 2 = 0;
  // arriving 6.0 → (2*9 + 6 - 4)/2 = 10.0.
  let previous = databar(1, 12.0, 9.0)
  let databar_dict =
    dict.from_list([#(1, previous), #(0, databar(0, 4.0, 6.0))])
  let computed_databar =
    sma.sma_stream(
      databar(2, 6.0, 0.0),
      option.Some(previous),
      dict.size(databar_dict),
      databar_dict,
      2,
      databar_close,
      read_mean,
      write_mean,
    )
  assert read_mean(computed_databar) == 10.0
}

fn databar_close(databar: DataBar) -> Float {
  databar.close
}
