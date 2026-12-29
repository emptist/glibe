//// The model's records, built once for the whole test tree.
////
//// WHY THIS MODULE EXISTS (2026-11-23): the empty `Timeframe` was spelled out
//// field by field in **six** places — `glibe_test`, `domain_steps_test`,
//// `timeframe_steps_test`, `runtime_publish_test` and `dashboard_test` each
//// carried their own copy. A Gleam record constructor must be given EVERY
//// field, so the day the `Timeframe` record grows one (R32: fields land one at
//// a time, as their consumers appear) those six constructor sites break at
//// once — six edits for one fact.
////
//// This module is the ONE place the record's field list is written. Each test
//// file keeps its own readable name for the shape it wants, as a one-line
//// delegation, so the tests still read the way they did.
////
//// NO argument-less birth helper (owner 2026-11-23: *"在新生 timeframe 的时候，
//// 不应该有一个什么 new，因为 type 定义本身，已经包含了 constructor，就应该直接用来
//// 生成。"*). So there is no `empty_timeframe()` here — a function that takes
//// nothing and hands back a fresh record IS the `new` the owner ruled out. The
//// record is built **directly**, inside the one function that needs it, and a
//// caller that wants an empty one says so by its arguments:
//// `timeframe_with(None, [])`.
////
//// It is TEST-ONLY and cannot ship: it lives under `test/`, so `src/` can
//// never import it. It holds no production logic — every value here is a
//// plain record with nothing in it, which is why the production code has no
//// way to build one either: the PRODUCTION birth point is
//// `instrument.timeframe_at(..)` (R74), and `src/` cannot import this test-only
//// module. This fixture stays because it is the ONE place the record's field
//// list is spelled out for tests, not because production lacks a birth point.

import gleam/dict
import gleam/list
import gleam/option.{type Option, None, Some}
import glibe/api/interval.{IntervalOneMinute}
import glibe/api/symbol
import glibe/broker
import glibe/config
import glibe/databar.{type DataBar}
import glibe/desk.{type Desk, Desk}
import glibe/id
import glibe/instrument
import glibe/timeframe

/// A Timeframe carrying the bar being worked and the history already archived.
/// `working_databar` is `None` for a record that has never been worked, and
/// `databar_dict` is the archived history keyed by each bar's own `idx` —
/// `timeframe_with(None, [])` is the empty holder.
///
/// TEST-ONLY convenience: callers pass a readable newest-first list of
/// already-settled databars; this fixture keys it by `DataBar.idx`. Phase 10
/// S1 requires those idx to be continuous from 0 with no gaps
/// (`DICT-REFACTOR-ANALYSIS:49-58`; `10-01-S1-test-audit.md` §7).
///
/// The record is written **here, directly** — no `new`, no wrapper that hides
/// the constructor (owner 2026-11-23).
///
/// R110 (owner 2026-12-29): `archived_databar` IS the last archived bar, i.e.
/// the settled bar at `working_databar.idx - 1` (or `None` when there is no
/// such bar). The fixture writes that field the way production's archive step
/// writes it, so tests do not lean on a `databar_dict` lookup to recover a
/// record the Timeframe already holds.
pub fn timeframe_with(
  working_databar: Option(DataBar),
  settled_databars: List(DataBar),
) -> timeframe.Timeframe {
  let archived_databar = case working_databar {
    None -> None
    Some(working) ->
      case list.find(settled_databars, fn(bar) { bar.idx == working.idx - 1 }) {
        Ok(bar) -> Some(bar)
        Error(_) -> None
      }
  }
  timeframe.Timeframe(
    growing_target_sourcebar: None,
    sourcebar_list: [],
    working_databar: working_databar,
    // R93 §3: the last archived bar — the same value the dict holds at that
    // key (written together in one update, R110).
    archived_databar: archived_databar,
    databar_dict: dict.from_list(
      list.map(settled_databars, fn(databar) { #(databar.idx, databar) }),
    ),
    growing_yin_leaf: None,
    growing_yang_leaf: None,
    yin_leaf_dict: dict.new(),
    yang_leaf_dict: dict.new(),
    signif_yin_leaf_dict: dict.new(),
    signif_yang_leaf_dict: dict.new(),
    growing_yin_branch: None,
    growing_yang_branch: None,
    yin_branch_dict: dict.new(),
    yang_branch_dict: dict.new(),
    yin_leaf_settled: None,
    yang_leaf_settled: None,
  )
}

/// The indicator numbers, with the Bollinger centre on this series — the ONE
/// place the eleven fields are spelled out (the same job `timeframe_with` does
/// for the `Timeframe` record).
///
/// The windows are the production ones (7 / 70 / 140 / 252 / 504). A test that
/// needs a different window changes ONE field with a record update — it never
/// copies the list again.
pub fn indicator_numbers_with_centre(
  series: config.SmaSeries,
) -> config.IndicatorNumbers {
  config.IndicatorNumbers(
    sma_tiny_window_size: 7,
    sma_small_window_size: 70,
    sma_medium_window_size: 140,
    sma_large_window_size: 252,
    sma_huge_window_size: 504,
    kdj_window_size: 7,
    kdj_k_period: 3,
    kdj_d_period: 2,
    kdj_m_period: 10,
    bb_multiplier: 2.0,
    sma_for_bbm: series,
  )
}

/// A Desk holding one broker -> one instrument -> one timeframe, so a bar for
/// that identity has somewhere to land. The identity is `broker-1` / `BTCUSD`
/// / one minute.
pub fn desk_with_one_timeframe() -> Desk {
  let instrument =
    instrument.Instrument(
      dict.from_list([
        #(IntervalOneMinute, timeframe_with(None, [])),
      ]),
    )
  let broker =
    broker.BinanceBroker(
      instruments: dict.from_list([
        #(symbol.string_to_symbol("BTCUSD"), instrument),
      ]),
      accounts: dict.new(),
    )
  Desk(dict.from_list([#(id.string_to_broker_id("broker-1"), broker)]))
}
