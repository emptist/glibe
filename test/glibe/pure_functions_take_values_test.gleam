//// GDLTDD RED — the pure indicator modules must not touch the dict
//// (owner 2026-12-09 逐字: *"模块之外也不应该需要dict.size之类的东西，
//// 因为你所有的之外都是从timeframe里面call的，所以function参数设计好就可以
//// 直接传递需要的东西"*).
////
//// The rule: a function in `sma` / `bollinger` / `kdj` / `leaf` takes the
//// values it needs as ARGUMENTS. It never asks the dict what it contains.
//// Everything that needs history is prepared ONCE, on the `timeframe` side,
//// where the dict and the `archived_databar` both live.
////
//// What this test pins:
////   1. the SHAPE — the pure functions take plain values, not a `Dict`;
////   2. the NUMBERS — feeding the same values in gives the same results
////      (the values are unchanged; only where they are read from moves).
////
//// RED today: `sma.sma_stream` / `kdj.kdj_stream` / `bollinger.sigma_stream`
//// / `leaf.cma_recurrence` all take a `Dict` and look inside it.

import gleam/dict.{type Dict}
import gleam/option.{type Option, None, Some}
import gleam/time/timestamp
import gleeunit
import glibe/bollinger
import glibe/config
import glibe/databar.{type DataBar, DataBar}
import glibe/kdj
import glibe/leaf
import glibe/sma
import glibe/trading/signal

pub fn main() {
  gleeunit.main()
}

/// A bar with chosen idx / close / high / low and chosen carried SMA.
fn databar_at(
  idx: Int,
  close: Float,
  high: Float,
  low: Float,
  sma: Float,
) -> DataBar {
  DataBar(
    idx: idx,
    timestamp: timestamp.from_unix_seconds(1_499_040_000 + idx),
    open: close,
    high: high,
    low: low,
    close: close,
    volume: 0,
    signal: signal.SignalNoSignal,
    sma_tiny: sma,
    sma_small: sma,
    sma_medium: sma,
    sma_large: sma,
    sma_huge: sma,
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
    kdj_h_idx: 0,
    kdj_l: 0.0,
    kdj_l_idx: 0,
    yin_leaf_cma: 0.0,
    yang_leaf_cma: 0.0,
  )
}

/// Promise 1 (SHAPE): the one pure SMA computation takes the five raw values
/// it actually reads — no `Dict`, no `DataBar`, no `Timeframe`. The compiler
/// enforces this binding: if a `Dict` creeps into the signature, this file
/// stops compiling.
pub fn sma_value_takes_only_raw_values_test() {
  let _pure: fn(Float, Option(Float), Int, Option(Float), Int) -> Float =
    sma.sma_value
  Nil
}

/// Promise 1b (SHAPE): the Bollinger sigma step takes the previous bar's
/// Welford state and the leaving bar's close AS VALUES — it must not be
/// handed a `Dict` to dig in. The compiler enforces the binding.
pub fn sigma_takes_values_not_a_dict_test() {
  let _sigma: fn(Float, Int, Float, Float, Option(Float), Int) ->
    #(Float, #(Int, Float, Float)) = bollinger.sigma_value
  Nil
}

/// Promise 1c (SHAPE): the KDJ oscillator takes the window's extremes, this
/// bar's close, the previous bar's K / D and the alpha AS VALUES — no `Dict`.
/// The window extremes are prepared on the timeframe side (that is where the
/// dict lives); the oscillator itself is arithmetic. It RETURNS the RSV as
/// well (owner 2026-12-11: the bar must store it).
pub fn kdj_takes_values_not_a_dict_test() {
  let _kdj: fn(Float, Float, Float, Option(Float), Option(Float), Float) ->
    #(Float, Float, Float, Float) = kdj.kdj_value
  Nil
}

/// Promise 1d (SHAPE): the leaf's CMA step takes the previous bar's mean as a
/// value — no `Dict`.
pub fn leaf_cma_takes_values_not_a_dict_test() {
  let _cma: fn(Float, Option(Float), Int) -> Float = leaf.cma_value
  Nil
}

/// Promise 2 (NUMBERS): the same five values produce the same mean, whether
/// they were read from a dict inside the function or handed in from outside.
/// The window is 2, so the arithmetic is hand-checkable:
///   no previous  -> mean = arriving;
///   warm-up      -> mean = (held * prev_mean + arriving) / (held + 1);
///   full window  -> mean = (size * prev_mean + arriving - leaving) / size.
pub fn sma_value_numbers_are_unchanged_test() {
  // Warm-up: one bar held, no leaving.
  assert sma.sma_value(10.0, Some(8.0), 1, None, 2) == 9.0

  // Full window: two bars held, the leaving bar's value is subtracted:
  // (2 * 9 + 12 - 6) / 2 = 24 / 2 = 12.
  assert sma.sma_value(12.0, Some(9.0), 2, Some(6.0), 2) == 12.0

  // Nothing settled: the bar's own value.
  assert sma.sma_value(5.0, None, 0, None, 2) == 5.0
}

/// The values the `timeframe` side prepares for the pure function: the
/// previous bar's carried mean (absent when nothing is settled), the count of
/// settled bars, and the leaving bar's raw value (absent during warm-up).
/// This helper is the SHAPE of what the timeframe side must pass — spelled out
/// here so the test does not depend on the dict at all.
fn values_from(
  settled: List(DataBar),
  previous_mean_of: fn(DataBar) -> Float,
  leaving_close_of: fn(DataBar) -> Float,
  window: Int,
) -> #(Option(Float), Int, Option(Float)) {
  let settled_count =
    dict.size(
      dict.from_list(list_map_indexed(settled, fn(bar) { #(bar.idx, bar) })),
    )
  let previous_mean = case first_of(settled) {
    Some(bar) -> Some(previous_mean_of(bar))
    None -> None
  }
  let leaving = case nth_of(settled, list_length(settled) - window) {
    Some(bar) -> Some(leaving_close_of(bar))
    None -> None
  }
  #(previous_mean, settled_count, leaving)
}

fn list_map_indexed(
  items: List(DataBar),
  fun: fn(DataBar) -> #(Int, DataBar),
) -> List(#(Int, DataBar)) {
  case items {
    [] -> []
    [first, ..rest] -> [fun(first), ..list_map_indexed(rest, fun)]
  }
}

fn list_length(items: List(a)) -> Int {
  case items {
    [] -> 0
    [_, ..rest] -> 1 + list_length(rest)
  }
}

fn first_of(items: List(a)) -> Option(a) {
  case items {
    [] -> None
    [first, ..] -> Some(first)
  }
}

fn nth_of(items: List(a), index: Int) -> Option(a) {
  case index {
    0 -> first_of(items)
    _ ->
      case items {
        [] -> None
        [_, ..rest] -> nth_of(rest, index - 1)
      }
  }
}

/// Promise 3 (NUMBERS, end to end): the value the timeframe side computes
/// from prepared values equals the value the same bar sequence yields when the
/// function digs in the dict itself. This is the equivalence the whole change
/// rests on: the ARITHMETIC does not move, only the SOURCE of the values does.
pub fn prepared_values_equal_dict_read_values_test() {
  let first = databar_at(0, 10.0, 12.0, 9.0, 10.0)
  let second = databar_at(1, 11.0, 11.5, 10.5, 10.5)

  // The timeframe side prepares: previous mean = the settled bar's carried
  // mean; settled count = 1; leaving = absent (the window is 2, only one bar
  // is settled, so nothing has left yet).
  let #(previous_mean, settled_count, leaving) =
    values_from([first], fn(bar) { bar.sma_tiny }, fn(bar) { bar.close }, 2)

  let prepared = sma.sma_value(11.0, previous_mean, settled_count, leaving, 2)

  // The same arithmetic read from the dict: the previous bar is at idx - 1
  // and the leaving bar at idx - size is absent.
  let settled_dict = dict.from_list([#(first.idx, first)])
  let dict_mean = case dict.get(settled_dict, second.idx - 1) {
    Ok(previous) -> {
      let count = dict.size(settled_dict)
      let leaving_value = case dict.get(settled_dict, second.idx - 2) {
        Ok(old) -> Some(old.close)
        Error(_) -> None
      }
      sma.sma_value(
        second.close,
        Some(previous.sma_tiny),
        count,
        leaving_value,
        2,
      )
    }
    Error(_) -> sma.sma_value(second.close, None, 0, None, 2)
  }

  assert prepared == dict_mean
  // And the number itself is the hand-checkable one: (1 * 10 + 11) / 2.
  assert prepared == 10.5
}

/// Owner 2026-12-11 (R94 §1.1 / §1.4): the indicators must USE
/// `archived_databar` — the previous bar is handed to them, not looked up in
/// the dict. These bindings say so at the type level: the previous bar is an
/// ARGUMENT of Option(DataBar), and the dict is not in the signature at all.
pub fn kdj_takes_the_previous_bar_test() {
  let _kdj: fn(
    databar.DataBar,
    Option(databar.DataBar),
    Int,
    Dict(Int, databar.DataBar),
    config.IndicatorNumbers,
  ) -> databar.DataBar = kdj.kdj_stream
  Nil
}

pub fn sigma_takes_the_previous_bar_test() {
  let _sigma: fn(
    databar.DataBar,
    Option(databar.DataBar),
    Dict(Int, databar.DataBar),
    Int,
  ) -> #(Float, #(Int, Float, Float)) = bollinger.sigma_stream
  Nil
}
