//// Empty skeleton tests. Implements
//// `.planning/BRIEF.md`.
////
//// R42 07:39 (owner, verbatim): *"最初的空架子，unit test 跟对应的 type fn
//// 也都一样是空的，仅仅要求将 in out types 搞对；这一步gleam test or
//// gleam build就已经能发现设计问题"*.
////
//// The shape tests bind a function to an explicitly annotated type: if a
//// signature drifts away from the design, the compiler rejects this file.
//// Real assertions arrive together with the bodies (R19); the first one,
//// `binance_kline_to_sourcebar_test`, arrived 2026-11-14 with the first
//// filled body.
////
//// R19 status: nineteen real-assertion tests live —
//// `binance_kline_to_sourcebar_test` (2026-11-14),
//// `to_databar_takes_idx_argument_test` (owner 2026-12-05), `symbol_codec_shape_test`
//// round-trip (2026-11-17), three `ib_composition_*` tests (start / accumulate /
//// close, pinning `ib/sourcebar.accumulate(..)`), two `instrument_*` tests
//// (Dict round-trip; compose dispatch writing growing back), three `leaf_*`
//// tests (birth + readers, leaf_size idx arithmetic, leaf_cma), three
//// `branch_*` tests (readers + polarity, recognition, exited-head), two
//// `timeframe_*` tests (sourcebar_gate door; archived prepends to head), and
//// `whole_chain_by_identity_keys_test` (Desk ▸ Broker ▸ Instrument ▸
//// Timeframe written and read back by identity keys — the lab's whole-desk
//// proof reduced to glibe's one Value), and three structure-measurement tests
//// (`leaf_depth_share_test`, `branch_move_between_test`,
//// `branch_enter_exit_move_test`, R3 selected-MA shares). The rest pin types.

import fixture
import gleam/dict
import gleam/option.{None, Some}
import gleam/result
import gleam/time/timestamp.{type Timestamp}
import gleeunit
import glibe/action
import glibe/api/interval.{type Interval, IntervalOneDay, IntervalOneHour}
import glibe/api/sourcebar.{type SourceBar, type SourceBarRejection}
import glibe/api/symbol.{type Symbol, string_to_symbol}
import glibe/binance/account as baccount
import glibe/binance/kline.{type BinanceKline}
import glibe/branch
import glibe/broker.{type Broker}
import glibe/config.{
  type BollingerSettings, type BranchSettings, type KdjSettings,
  type SmaWindowSettings,
}
import glibe/databar.{type DataBar}
import glibe/desk.{type Desk}
import glibe/id.{type AccountId, type BrokerId, string_to_broker_id}
import glibe/instrument.{type Instrument, Instrument}
import glibe/leaf
import glibe/move
import glibe/timeframe.{type Timeframe, Timeframe}

pub fn main() {
  gleeunit.main()
}

/// R40 / R40-A / R41: every step of the straight line has the subject FIRST
/// and returns `Timeframe`; a step that needs numbers takes ONLY the value its
/// own body reads (`IndicatorNumbers` or one `Int`) as a pipe-call argument —
/// never a Timeframe field (R46) and never the whole bag. A step that takes a
/// bar, or returns anything but `Timeframe`, fails to compile here.
pub fn pipeline_steps_shape_test() {
  let _sma_step: fn(Timeframe, SmaWindowSettings) -> Timeframe =
    timeframe.calc_sma_series
  let _bb_step: fn(Timeframe, BollingerSettings) -> Timeframe =
    timeframe.calc_bb
  let _kdj_step: fn(Timeframe, KdjSettings) -> Timeframe = timeframe.calc_kdj
  let _branch_steps: List(fn(Timeframe, BranchSettings) -> Timeframe) = [
    timeframe.leaves,
    timeframe.branches,
  ]
  let _plain: List(fn(Timeframe) -> Timeframe) = [
    timeframe.bar_admitted,
    timeframe.apply_manual_strategy,
  ]
  let _archive_step: fn(Timeframe, fn(Timeframe) -> Nil) -> Timeframe =
    timeframe.working_databar_archived
  Nil
}

/// The pipe head takes only Timeframe: it reads the interval off
/// `sourcebar_list` itself and hands each step only its own value.
pub fn databar_processing_shape_test() {
  let _line: fn(Timeframe) -> Timeframe = timeframe.databar_processing
  Nil
}

/// R39 / 2026-11-21 二选一: `sourcebar_gate(..)` receives ONE closed SourceBar — the single
/// type carrier of the grade (sourcebar variant). No separate `interval` param:
/// that was a dead argument (WAE Unused) and a second encoding of the same fact.
/// It never asks the Timeframe for its own identity (R37).
pub fn sourcebar_gate_shape_test() {
  let _gate: fn(SourceBar) -> Result(SourceBar, SourceBarRejection) =
    timeframe.sourcebar_gate
  Nil
}

/// R39 / R42: one qualified SourceBar is born whole into one DataBar at
/// the SOURCE boundary, and only there. Owner 2026-12-05: SourceBar has no
/// idx field; to_databar takes the ordinal as a SECOND argument.
pub fn birth_shape_test() {
  let _birth: fn(SourceBar, Int) -> DataBar = sourcebar.to_databar
  Nil
}

/// R8 / R13: the price checker refuses with a typed reason, never a String.
pub fn price_checker_shape_test() {
  let _check: fn(SourceBar) -> Result(SourceBar, SourceBarRejection) =
    sourcebar.validate
  Nil
}

/// A `DataBar` for the archived dict, keyed by its own idx.
fn listed_databar(idx: Int) -> DataBar {
  databar.DataBar(
    idx: idx,
    timestamp: timestamp.from_unix_seconds(1_499_040_000),
    open: 0.0,
    high: 0.0,
    low: 0.0,
    close: 0.0,
    volume: 0,
    action: action.Watch,
    sma_tiny: 0.0,
    sma_small: 0.0,
    sma_medium: 0.0,
    sma_large: 0.0,
    sma_huge: 0.0,
    yin_leaf_cma: 0.0,
    yang_leaf_cma: 0.0,
    k: 0.0,
    d: 0.0,
    j: 0.0,
    rsv: 0.0,
    m: 0.0,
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
    kdj_h: 0.0,
    kdj_h_idx: 0,
    kdj_l: 0.0,
    kdj_l_idx: 0,
  )
}

/// A `DataBar` with a chosen index and selected MA (R3), for the structure
/// measurement tests. Only `idx` and `sma_tiny` are read there.
fn ma_databar(idx: Int, sma: Float) -> DataBar {
  databar.DataBar(
    idx: idx,
    timestamp: timestamp.from_unix_seconds(1_499_040_000),
    open: 0.0,
    high: 0.0,
    low: 0.0,
    close: 0.0,
    volume: 0,
    action: action.Watch,
    sma_tiny: sma,
    sma_small: 0.0,
    sma_medium: 0.0,
    sma_large: 0.0,
    sma_huge: 0.0,
    yin_leaf_cma: 0.0,
    yang_leaf_cma: 0.0,
    k: 0.0,
    d: 0.0,
    j: 0.0,
    rsv: 0.0,
    m: 0.0,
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
    kdj_h: 0.0,
    kdj_h_idx: 0,
    kdj_l: 0.0,
    kdj_l_idx: 0,
  )
}

// An ended yang branch (R5): the move opened at idx 10, was recognised at 12,
// died at 15 and was found dead at 17. Used to pin branch readers/projections.
fn ended_yang_branch() -> branch.DataBranch {
  branch.YangBranch(
    start_bar: listed_databar(10),
    enter_bar: listed_databar(12),
    end_bar: Some(listed_databar(15)),
    exit_bar: Some(listed_databar(17)),
  )
}

// A Timeframe with no bar and no growing value: the empty holder used to pin
// the instrument-level read/write of its one Dict and the compose dispatch.
// The record is written ONCE, in `fixture` (2026-11-23) — no `new`, no
// argument-less birth helper.
fn empty_timeframe() -> Timeframe {
  fixture.timeframe_with(None, [])
}

/// R13 / R21: `interval(of:)` reads the grade FROM the variant — never a
/// field, never a caller's claim. All nine variants answer their own key.
pub fn sourcebar_interval_reads_variant_test() {
  let ts = timestamp.from_unix_seconds(1_499_040_000)
  let make_sourcebar = fn(open, high, low, close) {
    sourcebar.SourceBarOneHour(
      timestamp: ts,
      open: open,
      high: high,
      low: low,
      close: close,
      volume: 1,
      closed: None,
    )
  }
  let sourcebar_value = make_sourcebar(1.0, 2.0, 0.5, 1.5)
  // The single fully-typed reader is exercised through the other shape test;
  // here pin that the grade is a pure function of the variant, stable across
  // the sourcebar's numbers.
  assert sourcebar.interval(sourcebar_value) == interval.IntervalOneHour
  assert sourcebar.interval(make_sourcebar(9.0, 9.0, 9.0, 9.0))
    == interval.IntervalOneHour
    as "same variant, different numbers, same grade"
}

/// R8 (reject, never repair): a bar whose own numbers disagree is refused with
/// the typed reason; a qualified bar passes unchanged. The single-constructor
/// rejection type is deliberate (R26) — no invented fine-grained reasons.
pub fn sourcebar_validate_checks_test() {
  let ts = timestamp.from_unix_seconds(1_499_040_000)
  let qualified_sourcebar =
    sourcebar.SourceBarOneHour(
      timestamp: ts,
      open: 1.0,
      high: 2.0,
      low: 0.5,
      close: 1.5,
      volume: 10,
      closed: None,
    )
  assert sourcebar.validate(qualified_sourcebar) == Ok(qualified_sourcebar)
    as "a qualified bar passes"
  // high below low.
  let unqualified_sourcebar_high_low =
    sourcebar.SourceBarOneHour(
      timestamp: ts,
      open: 1.0,
      high: 0.4,
      low: 0.5,
      close: 1.5,
      volume: 10,
      closed: None,
    )
  assert sourcebar.validate(unqualified_sourcebar_high_low)
    == Error(sourcebar.SourceBarRejectionUnqualified)
  // negative price.
  let unqualified_sourcebar_price =
    sourcebar.SourceBarOneHour(
      timestamp: ts,
      open: -1.0,
      high: 2.0,
      low: 0.5,
      close: 1.5,
      volume: 10,
      closed: None,
    )
  assert sourcebar.validate(unqualified_sourcebar_price)
    == Error(sourcebar.SourceBarRejectionUnqualified)
  // negative volume.
  let unqualified_sourcebar_volume =
    sourcebar.SourceBarOneHour(
      timestamp: ts,
      open: 1.0,
      high: 2.0,
      low: 0.5,
      close: 1.5,
      volume: -1,
      closed: None,
    )
  assert sourcebar.validate(unqualified_sourcebar_volume)
    == Error(sourcebar.SourceBarRejectionUnqualified)
    as "reject, never repair"
}

/// R39 / R27: one qualified `SourceBar` is born into one whole `DataBar` —
/// six fields carried straight across, no accumulator, no period asked.
pub fn sourcebar_to_databar_birth_test() {
  let ts = timestamp.from_unix_seconds(1_499_040_000)
  let sourcebar_value =
    sourcebar.SourceBarOneHour(
      timestamp: ts,
      open: 1.0,
      high: 2.0,
      low: 0.5,
      close: 1.5,
      volume: 100,
      closed: None,
    )
  // Owner 2026-12-05: the ordinal is the second argument (the archived bar's
  // idx plus one).
  assert sourcebar.to_databar(sourcebar_value, 7)
    == databar.DataBar(
      idx: 7,
      timestamp: ts,
      open: 1.0,
      high: 2.0,
      low: 0.5,
      close: 1.5,
      volume: 100,
      action: action.Watch,
      sma_tiny: 0.0,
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
      k: 0.0,
      d: 0.0,
      j: 0.0,
      rsv: 0.0,
      m: 0.0,
      yin_leaf_cma: 0.0,
      yang_leaf_cma: 0.0,
      sigma_mean: 0.0,
      sigma_m2: 0.0,
      kdj_h: 0.0,
      kdj_h_idx: 0,
      kdj_l: 0.0,
      kdj_l_idx: 0,
    )
    as "one whole bar born with the caller's idx and a neutral decision"
}

/// R50 / R37 / R23: each level reads and writes ONLY its own Dict, keyed by
/// the id its holder keeps. `Desk.brokers` is keyed by `BrokerId`; a miss is
/// `Error(Nil)` and a write is a new `Desk` with the recomputed broker.
pub fn desk_brokers_dict_test() {
  let broker_id = id.string_to_broker_id("ib")
  let stored_broker = broker.BinanceBroker(dict.new(), dict.new())
  let empty_desk = desk.Desk(dict.new())
  assert desk.get_broker(empty_desk, broker_id) == Error(Nil)
    as "no broker under the key yet"
  let updated_desk = desk.put_broker(empty_desk, broker_id, stored_broker)
  assert desk.get_broker(updated_desk, broker_id) == Ok(stored_broker)
    as "the recomputed broker is read back under the same key"
  // The original is unchanged: a write returns a new Value, no mutation.
  assert desk.get_broker(empty_desk, broker_id) == Error(Nil)
}

/// The whole chain `Desk ▸ Broker ▸ Instrument ▸ Timeframe` composed by
/// identity keys, verified end to end, reduced to glibe's ONE top-level Value:
/// write a timeframe down through the three write pairs, read it back up
/// through the three read pairs, and confirm each key selects exactly one
/// branch. R33: no second `timeframe` is held beside the `Desk` — the Desk IS
/// the one Value, and the read-back is the view. R23 / R37: identity lives in
/// the holder's Dict key, never on the stored value.
pub fn whole_chain_by_identity_keys_test() {
  let binance_broker_id = string_to_broker_id("binance")
  let ib_broker_id = string_to_broker_id("ib")
  let btc_symbol = string_to_symbol("BTCUSDT")
  let aapl_symbol = string_to_symbol("AAPL")
  let one_hour_interval = IntervalOneHour
  let one_day_interval = IntervalOneDay
  let timeframe_one_hour = empty_timeframe()
  let timeframe_one_day =
    Timeframe(
      ..empty_timeframe(),
      databar_dict: dict.from_list([#(7, listed_databar(7))]),
    )

  // Write down: Instrument.timeframes → Broker.instruments → Desk.brokers.
  let stored_instrument =
    instrument.put_timeframe(
      instrument.put_timeframe(
        Instrument(dict.new()),
        one_hour_interval,
        timeframe_one_hour,
      ),
      one_day_interval,
      timeframe_one_day,
    )
  let stored_broker =
    broker.put_instrument(
      broker.put_instrument(
        broker.BinanceBroker(dict.new(), dict.new()),
        btc_symbol,
        stored_instrument,
      ),
      aapl_symbol,
      Instrument(dict.new()),
    )
  let stored_desk =
    desk.put_broker(
      desk.put_broker(desk.Desk(dict.new()), binance_broker_id, stored_broker),
      ib_broker_id,
      broker.BinanceBroker(dict.new(), dict.new()),
    )

  // Read back up by the same keys: the exact timeframe lands under each key.
  assert desk.get_broker(stored_desk, binance_broker_id)
    |> result.try(fn(existing_broker) {
      broker.get_instrument(existing_broker, btc_symbol)
    })
    |> result.try(fn(existing_instrument) {
      instrument.get_timeframe(existing_instrument, one_hour_interval)
    })
    == Ok(timeframe_one_hour)
    as "Desk → binance → BTCUSDT → 1h reads back the stored timeframe"
  assert desk.get_broker(stored_desk, binance_broker_id)
    |> result.try(fn(existing_broker) {
      broker.get_instrument(existing_broker, btc_symbol)
    })
    |> result.try(fn(existing_instrument) {
      instrument.get_timeframe(existing_instrument, one_day_interval)
    })
    == Ok(timeframe_one_day)
    as "the 1d key selects a different timeframe under the same instrument"
  // A key that was never written misses at its own level and nowhere else.
  assert desk.get_broker(stored_desk, ib_broker_id)
    |> result.try(fn(existing_broker) {
      broker.get_instrument(existing_broker, btc_symbol)
    })
    == Error(Nil)
    as "the ib broker has no BTCUSDT — identity is the holder's key"
  // AAPL was written under binance with no timeframes: present as an
  // instrument, but the 1h key under it misses. The truly absent key is
  // binance·AAPL·1h, not binance·AAPL itself.
  assert desk.get_broker(stored_desk, binance_broker_id)
    |> result.try(fn(existing_broker) {
      broker.get_instrument(existing_broker, aapl_symbol)
    })
    |> result.try(fn(existing_instrument) {
      instrument.get_timeframe(existing_instrument, one_hour_interval)
    })
    == Error(Nil)
    as "AAPL is present but has no 1h timeframe — key identity at the leaf"
}

/// R85/R86: each broker VARIANT owns its own account type. The Binance
/// variant holds BinanceAccount under an AccountId key; an IB variant has no
/// Binance account. Account reads/writes are per-provider (no generic union).
pub fn broker_accounts_dict_test() {
  let account_id = id.string_to_account_id("acct-1")
  let empty_broker = broker.BinanceBroker(dict.new(), dict.new())
  assert broker.get_binance_account(empty_broker, account_id) == Error(Nil)
  let updated_broker =
    broker.put_binance_account(
      empty_broker,
      account_id,
      baccount.BinanceAccount,
    )
  assert broker.get_binance_account(updated_broker, account_id)
    == Ok(baccount.BinanceAccount)
    as "account read back under its key"
  assert broker.get_binance_account(empty_broker, account_id) == Error(Nil)
    as "the original broker is unchanged"
  // An IB broker has no Binance account (R85: not interchangeable).
  let ib_broker = broker.IBBroker(dict.new(), dict.new())
  assert broker.get_binance_account(ib_broker, account_id) == Error(Nil)
    as "R85: IB broker returns no Binance account"
}

/// R39 / R1 / R4 / R27 / R10: the three named readers of `DataBar` return
/// exactly the values the bar was born with — no recompute, no parse.
pub fn databar_readers_test() {
  let ts = timestamp.from_unix_seconds(1_499_040_000)
  let databar_value =
    databar.DataBar(
      idx: 7,
      timestamp: ts,
      open: 1.0,
      high: 2.0,
      low: 0.5,
      close: 1.5,
      volume: 100,
      action: action.Buy,
      sma_tiny: 0.0,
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
      k: 0.0,
      d: 0.0,
      j: 0.0,
      rsv: 0.0,
      m: 0.0,
      yin_leaf_cma: 0.0,
      yang_leaf_cma: 0.0,
      sigma_mean: 0.0,
      sigma_m2: 0.0,
      kdj_h: 0.0,
      kdj_h_idx: 0,
      kdj_l: 0.0,
      kdj_l_idx: 0,
    )
  assert databar_value.idx == 7 as "idx is the bar's stream index"
  assert databar_value.timestamp == ts as "absolute Timestamp, not a spelling"
  assert databar_value.action == action.Buy
    as "the decision written on this bar"
}

/// R112 + R114 (22-06-PLAN.md §1): `Action` wire codec is the ONLY home of the
/// four lowercase words `buy` / `hold` / `sell` / `watch`; the legacy empty
/// word `""` and out-of-set spellings are refused with `Error(Nil)`.
pub fn action_codec_test() {
  assert action.to_string(action.Buy) == "buy"
  assert action.to_string(action.Hold) == "hold"
  assert action.to_string(action.Sell) == "sell"
  assert action.to_string(action.Watch) == "watch"
  assert action.from_string("buy") == Ok(action.Buy)
  assert action.from_string("hold") == Ok(action.Hold)
  assert action.from_string("sell") == Ok(action.Sell)
  assert action.from_string("watch") == Ok(action.Watch)
  assert action.from_string("") == Error(Nil)
    as "legacy empty no-signal word is refused"
  assert action.from_string("BUY") == Error(Nil)
    as "uppercase is not the wire word"
  assert action.from_string("Hold") == Error(Nil)
  assert action.from_string("signal") == Error(Nil)
}

/// Owner 2026-12-05: the ordinal is an ARGUMENT to to_databar, not a field
/// on SourceBar. Two idx values produce two DataBars differing only in idx.
pub fn to_databar_takes_idx_argument_test() {
  let ts = timestamp.from_unix_seconds(1_499_040_000)
  let bar =
    sourcebar.SourceBarOneHour(
      timestamp: ts,
      open: 1.0,
      high: 2.0,
      low: 0.5,
      close: 1.5,
      volume: 100,
      closed: None,
    )
  let databar = sourcebar.to_databar(bar, 41)
  assert databar.idx == 41
  assert databar.timestamp == ts
}

/// R42 / R50: EACH level owns the read / write pair of the ONE Dict it
/// holds. A function that crosses from `Desk` straight down to `Timeframe`
/// does not belong to any level, so it does not exist (R50 / R38).
pub fn chain_levels_shape_test() {
  let _desk_read: fn(Desk, BrokerId) -> Result(Broker, Nil) = desk.get_broker
  let _desk_write: fn(Desk, BrokerId, Broker) -> Desk = desk.put_broker
  let _broker_instrument_read: fn(Broker, Symbol) -> Result(Instrument, Nil) =
    broker.get_instrument
  let _broker_instrument_write: fn(Broker, Symbol, Instrument) -> Broker =
    broker.put_instrument
  let _broker_binance_account_read: fn(Broker, AccountId) ->
    Result(baccount.BinanceAccount, Nil) = broker.get_binance_account
  let _broker_binance_account_write: fn(
    Broker,
    AccountId,
    baccount.BinanceAccount,
  ) -> Broker = broker.put_binance_account
  let _instrument_read: fn(Instrument, Interval) -> Result(Timeframe, Nil) =
    instrument.get_timeframe
  let _instrument_write: fn(Instrument, Interval, Timeframe) -> Instrument =
    instrument.put_timeframe
  Nil
}

/// R50 / R13: the ONLY ways to build the two opaque keys live in the same
/// module as the keys. Measured: an `opaque` constructor used from another
/// module is `error: Use of private value`. Owner 2026-11-14 review: these
/// are `x_to_y` conversions, so they are named `string_to_*`, symmetric
/// with the existing `*_to_string` readers.
pub fn identity_shape_test() {
  let _broker_key: fn(String) -> BrokerId = id.string_to_broker_id
  let _account_key: fn(String) -> AccountId = id.string_to_account_id
  Nil
}

/// R50 §3: the readers are the second direction of each opaque key and, like
/// the constructors, must live in the type's own module (measured: an opaque
/// constructor or field used elsewhere is `error: Use of private value`).
pub fn identity_readers_shape_test() {
  let _broker_out: fn(BrokerId) -> String = id.broker_id_to_string
  let _account_out: fn(AccountId) -> String = id.account_id_to_string
  Nil
}

/// R37 / R23 / R47: a key is the KEY in its holder's Dict (`Desk.brokers`
/// keyed by `BrokerId`, `Broker.accounts` keyed by `AccountId`), never a field
/// of the value it names. Each key is a two-way codec over a boundary
/// spelling: build it from the spelling, read that same spelling back out.
pub fn identity_round_trip_test() {
  assert id.broker_id_to_string(id.string_to_broker_id("ib")) == "ib"
    as "broker key preserves its boundary spelling both ways"
  assert id.account_id_to_string(id.string_to_account_id("acct-42"))
    == "acct-42"
    as "account key preserves its boundary spelling both ways"
}

/// R21 / R13: the wire spelling lives ONLY in this codec; all nine
/// constructors map to the exchange's own code (glib source, verbatim).
pub fn interval_wire_codes_test() {
  assert interval.to_string(interval.IntervalOneMinute) == "1m"
  assert interval.to_string(interval.IntervalThreeMinute) == "3m"
  assert interval.to_string(interval.IntervalFifteenMinute) == "15m"
  assert interval.to_string(interval.IntervalThirtyMinute) == "30m"
  assert interval.to_string(interval.IntervalOneHour) == "1h"
  assert interval.to_string(interval.IntervalFourHour) == "4h"
  assert interval.to_string(interval.IntervalOneDay) == "1d"
  assert interval.to_string(interval.IntervalOneWeek) == "1wk"
  assert interval.to_string(interval.IntervalOneMonth) == "1mo"
    as "nine constructors, nine wire codes"
}

/// R13: an unknown wire spelling is a typed Error(Nil), never a panic and
/// never a default interval — a typo must fail, not silently close a bar.
pub fn interval_unknown_wire_code_test() {
  assert interval.from_string("2h") == Error(Nil)
    as "a wire code outside the closed set is refused"
}

/// R21 codec: every wire code reads back to the SAME constructor.
pub fn interval_wire_round_trip_test() {
  assert interval.from_string(interval.to_string(interval.IntervalFourHour))
    == Ok(interval.IntervalFourHour)
  assert interval.from_string(interval.to_string(interval.IntervalOneWeek))
    == Ok(interval.IntervalOneWeek)
    as "wire codec is two-way over the closed set"
}

/// R27 / R29: `sourcebar_closed(..)` is a UTC unix-second grid — no calendar, no
/// offset. A bar closes when the instant lands exactly on the grid boundary
/// (`unix_second % span_seconds == 0`); mid-period instants do not close it.
pub fn sourcebar_closed_grid_test() {
  // 1h grid: 3600s. 1_499_040_000 is a whole hour (00:00:00 UTC).
  assert interval.sourcebar_closed(
    interval.IntervalOneHour,
    timestamp.from_unix_seconds(1_499_040_000),
  )
    as "hour boundary closes the bar"
  assert !interval.sourcebar_closed(
    interval.IntervalOneHour,
    timestamp.from_unix_seconds(1_499_040_001),
  )
    as "one second into the hour does not"
  // 4h grid: 14400s.
  assert interval.sourcebar_closed(
    interval.IntervalFourHour,
    timestamp.from_unix_seconds(1_499_040_000),
  )
    as "4h boundary closes the bar"
  assert !interval.sourcebar_closed(
    interval.IntervalFourHour,
    timestamp.from_unix_seconds(1_499_040_001),
  )
  // 3m grid: 180s.
  assert interval.sourcebar_closed(
    interval.IntervalThreeMinute,
    timestamp.from_unix_seconds(180),
  )
    as "3m boundary closes the bar"
  assert !interval.sourcebar_closed(
    interval.IntervalThreeMinute,
    timestamp.from_unix_seconds(181),
  )
}

/// Owner 2026-11-14 review: the grade reader takes a LABELLED argument, and
/// the value is named `sourcebar`, not the generic `bar`. MEASURED: a
/// labelled argument is NOT part of a function type — `fn(of: SourceBar) ->
/// Interval` is `error: Syntax error` — so a type binding cannot pin it.
/// This UNCALLED function is the check: the compiler checks the call site,
/// so removing or renaming the `of:` label fails the build without ever
/// running a `todo` body.
fn grade_call_is_labelled(sourcebar: SourceBar) -> Interval {
  sourcebar.interval(of: sourcebar)
}

pub fn sourcebar_interval_shape_test() {
  let _grade: fn(SourceBar) -> Interval = sourcebar.interval
  let _call: fn(SourceBar) -> Interval = grade_call_is_labelled
  Nil
}

/// R29 / owner 2026-11-15: the boundary reader is named after the
/// `SourceBar` Type and its `close`, so this pins
/// `fn(Interval, Timestamp) -> Bool` — no `SourceBar` in the signature,
/// one `Bool` written out.
pub fn sourcebar_closed_shape_test() {
  let _close: fn(Interval, Timestamp) -> Bool = interval.sourcebar_closed
  Nil
}

/// The boundary projection of a `Symbol` (R22): a spelling goes in, the same
/// spelling comes out. With the single-constructor standard `Symbol` filled,
/// this is a real round-trip, not just a signature pin. Names are an open set:
/// any spelling is a valid name, so no broker variant belongs here (R28 +
/// governance root, `docs/RULINGS.md` 「2026-11-17 08:37」).
pub fn symbol_codec_shape_test() {
  let _spelling_in: fn(String) -> Symbol = symbol.string_to_symbol
  let _spelling_out: fn(Symbol) -> String = symbol.to_string
  assert symbol.to_string(symbol.string_to_symbol("BTCUSDT")) == "BTCUSDT"
  assert symbol.to_string(symbol.string_to_symbol("SPY")) == "SPY"
  Nil
}

/// R28 / R27: each provider has its own native shape and its own one exit
/// into the standard layer; the standard layer is the only meeting point.
pub fn provider_exit_shape_test() {
  let _exit: fn(BinanceKline) -> Result(SourceBar, Nil) = kline.to_sourcebar
  Nil
}

/// R28 / R27: one native Binance kline becomes the standard bar of THAT SAME
/// grade. The grade is read off the variant, never handed in by a caller. The
/// absolute `Timestamp` and OHLCV are carried across; the provider-only fields
/// stay on the native value and reach no consumer. Binance's own wire shape is
/// `GET /api/v3/klines` (12 fields, in order): Open time, Open, High, Low,
/// Close, Volume, Close time, Quote asset volume, Number of trades, Taker buy
/// base asset volume, Taker buy quote asset volume, Ignore.
pub fn binance_kline_to_sourcebar_test() {
  let open_time = timestamp.from_unix_seconds(1_499_040_000)
  let binance_kline =
    kline.BinanceKlineOneMinute(
      open_time:,
      open: 0.0163479,
      high: 0.8,
      low: 0.015758,
      close: 0.015771,
      volume: 148_976.11427815,
      close_time: timestamp.from_unix_seconds(1_499_644_799),
      quote_asset_volume: 2434.19055334,
      number_of_trades: 308,
      taker_buy_base_asset_volume: 1756.87402397,
      taker_buy_quote_asset_volume: 28.46694368,
      ignore: "0",
    )
  let assert Ok(sourcebar) = kline.to_sourcebar(binance_kline)
  assert sourcebar
    == sourcebar.SourceBarOneMinute(
      timestamp: open_time,
      open: 0.0163479,
      high: 0.8,
      low: 0.015758,
      close: 0.015771,
      volume: 148_976,
      closed: Some(True),
    )
    as "same grade; the absolute Timestamp and OHLCV are carried across"
}

/// R19 (4) 2026-11-17: the instrument reads/writes ONLY its `timeframes`
/// Dict, keyed by `Interval`. put then get returns the same timeframe; an
/// absent key is `Error(Nil)` (R37).
pub fn instrument_timeframes_round_trip_test() {
  let timeframe = empty_timeframe()
  let empty_instrument = Instrument(dict.new())
  assert instrument.get_timeframe(empty_instrument, interval.IntervalOneHour)
    == Error(Nil)
  let stored_instrument =
    instrument.put_timeframe(
      empty_instrument,
      interval.IntervalOneHour,
      timeframe,
    )
  assert instrument.get_timeframe(stored_instrument, interval.IntervalOneHour)
    == Ok(timeframe)
  // a different key was never written
  assert instrument.get_timeframe(stored_instrument, interval.IntervalOneMinute)
    == Error(Nil)
  Nil
}

/// R19 (4) 2026-11-17: a yin/yang leaf is born on one bar — start and corner
/// are that bar, end is None (R1) — and the three readers return those bars.
pub fn leaf_birth_and_readers_test() {
  let bar = listed_databar(10)
  let yin = leaf.born_yin(bar)
  let yang = leaf.born_yang(bar)
  assert yin.start_bar == bar
  assert yin.corner_bar == bar
  assert yin.end_bar == None
  assert yang.start_bar == bar
  assert yang.corner_bar == bar
  assert yang.end_bar == None
  Nil
}

/// R6 / R1: leaf_size is idx arithmetic, both ends included, NEVER a price
/// test and never a walk of databar_dict. A growing leaf has no end_bar, so
/// the bar in hand is its last bar: start idx 10, bar idx 15 -> 6 bars.
pub fn leaf_size_idx_arithmetic_test() {
  let start = listed_databar(10)
  let later = listed_databar(15)
  let growing = leaf.born_yin(start)
  assert leaf.leaf_size(growing, later) == 6
  assert leaf.leaf_size(growing, start) == 1
  Nil
}

/// `leaf_depth(..)` — the depth of a leaf, corner to top.
///
/// Owner's words (glib `leaf.gleam:53` quotes them): *"how 'deep' they are?
/// (corner to top)"* [user 2026-10-02] — so the DEPTH is a question of the
/// owner's, and the polarity follows from leaf law 3: a yin leaf's top is its
/// start (the corner is the low), a yang leaf's top is its corner.
///
/// **The SHARE form (a fraction of the top) is NOT the owner's** — glib's
/// comment gives a reason ("the only way to put a 700-dollar asset's leaf next
/// to a 60,000-dollar one's") but no quotation, and glibe's earlier note
/// claimed "R3 (owner verbatim)" for it, which was wrong twice over: R3
/// (`docs/RULINGS.md:34`) is *"CMA 当然同样是选定均线的均值呀"* — about the CMA,
/// not about the depth. Owner 2026-12-16: *"leaf_depth 是什么，他不在我设计之中."*
///
/// So this test pins the CURRENT behaviour (it has to pin something), and the
/// form itself is registered as undecided in
/// `docs/ISSUE-2026-12-15-metric-layer-detour.md` §8.
pub fn leaf_depth_share_test() {
  let yin = leaf.YinLeaf(ma_databar(0, 100.0), None, ma_databar(1, 80.0))
  assert leaf.leaf_depth(yin) == 0.2 as "yin: (100-80)/100"
  let yang = leaf.YangLeaf(ma_databar(0, 80.0), None, ma_databar(1, 100.0))
  assert leaf.leaf_depth(yang) == 0.2 as "yang: (100-80)/100"
  Nil
}

/// move.move_between is the one P&L measurement: a share of the selected
/// MA (R3) plus an idx-based bar count, both ends included (R6). No series is
/// walked; the two bars already carry both values. The three numbers NAME
/// themselves, so the value reads apart by field, not by position.
pub fn branch_move_between_test() {
  let m = move.move_between(ma_databar(0, 100.0), ma_databar(4, 125.0))
  assert m.magnitude == 0.25 as "share: (125-100)/100"
  assert m.duration == 5 as "both ends included: idx 0..4"
  assert m.per_bar == 0.05 as "per_bar: 0.25/5"
  Nil
}

/// enter_exit_move is the actionable window enter_bar -> exit_bar (R11);
/// None while no exit_bar exists, because one end of a move is not a move (R1).
pub fn branch_enter_exit_move_test() {
  let growing =
    branch.YangBranch(ma_databar(0, 100.0), ma_databar(1, 100.0), None, None)
  assert branch.enter_exit_move(growing) == option.None as "no exit, no move"
  let ended =
    branch.YangBranch(
      ma_databar(0, 100.0),
      ma_databar(1, 100.0),
      None,
      Some(ma_databar(4, 125.0)),
    )
  let expected = move.move_between(ma_databar(1, 100.0), ma_databar(4, 125.0))
  assert branch.enter_exit_move(ended) == option.Some(expected)
    as "enter->exit window, no end_bar needed"
  Nil
}

/// R19 (4) 2026-11-17: branch readers return the four bars from the right
/// variant, and the whole lower-case type name is projected off the constructor, so
/// its spelling cannot contradict the value.
pub fn branch_readers_and_lower_case_type_name_test() {
  let b = ended_yang_branch()
  assert b.start_bar == listed_databar(10)
  assert b.enter_bar == listed_databar(12)
  assert b.end_bar == Some(listed_databar(15))
  assert b.exit_bar == Some(listed_databar(17))
  assert branch.lower_case_type_name(b) == "yang_branch"
  assert branch.lower_case_type_name(branch.YinBranch(
      start_bar: listed_databar(1),
      enter_bar: listed_databar(1),
      end_bar: None,
      exit_bar: None,
    ))
    == "yin_branch"
  Nil
}

/// R4 / R11: recognition is one line — a branch was recognised on this bar
/// iff its enter_bar.idx == idx; None is False. recognised_start_idx reads
/// start_bar.idx only when recognised is True, never searching a second time.
pub fn branch_recognition_test() {
  let b = ended_yang_branch()
  assert branch.recognised_this_bar(Some(b), 12) == True
  assert branch.recognised_this_bar(Some(b), 11) == False
  assert branch.recognised_this_bar(None, 12) == False
  assert branch.recognised_start_idx(Some(b), True) == Some(10)
  assert branch.recognised_start_idx(Some(b), False) == None
  assert branch.recognised_start_idx(None, True) == None
  Nil
}

/// Owner 2026-12-05: an exited branch lives in a dict keyed by its exit bar
/// (the whole DataBar). `strategy(..)` asks "did one exit on THIS bar?" with
/// `dict.get(dict, working_databar)` — O(1), no list head, no idx compare.
pub fn branch_exited_by_bar_test() {
  let b = ended_yang_branch()
  let assert Some(exit_bar) = b.exit_bar
  let d = dict.insert(dict.new(), exit_bar, b)
  assert dict.get(d, exit_bar) == Ok(b)
  let other = databar.DataBar(..exit_bar, idx: exit_bar.idx + 1)
  assert dict.get(d, other) == Error(Nil)
}

/// R39 / R8: sourcebar_gate is the ONE door for the SOURCEBAR — it validates
/// and hands back the qualified bar; it does NOT build a databar (owner
/// 2026-12-06: "sourcebar_gate() as its name only return sourcebar").
/// Owner 2026-12-11 (R95): it holds NO state and takes no Timeframe — it is a
/// DOOR, not a container operation. The RECORDING and the birth of
/// `working_databar` are the next step, `sourcebar_to_databar(..)` (which has the
/// Timeframe as its subject), with idx the archived bar's idx plus one (owner
/// 2026-12-05). An unqualified bar is refused with a typed reason (reject,
/// never repair).
pub fn timeframe_sourcebar_gate_test() {
  let t = timestamp.from_unix_seconds(1_499_040_000)
  let qualified =
    sourcebar.SourceBarOneHour(
      timestamp: t,
      open: 10.0,
      high: 12.0,
      low: 9.0,
      close: 11.0,
      volume: 5,
      closed: None,
    )
  let assert Ok(passed) = timeframe.sourcebar_gate(qualified)
  // the gate hands back the SAME qualified bar and builds NO databar
  assert passed == qualified
  // the RECORDING happens in the next step, the handover
  let updated = timeframe.sourcebar_to_databar(empty_timeframe(), passed)
  assert updated.sourcebar_list == [qualified]
  assert updated.working_databar != None
  // an unqualified bar (negative volume) is refused
  let bad = sourcebar.SourceBarOneHour(..qualified, volume: -1)
  assert timeframe.sourcebar_gate(bad)
    == Error(sourcebar.SourceBarRejectionUnqualified)
  Nil
}

/// Owner 2026-12-13 (R100.1): the handover step — `sourcebar_to_databar(..)` takes
/// the Timeframe as subject and the qualified bar as an argument, stamps it
/// with the ARCHIVED bar's ordinal plus one (0 when nothing is archived yet),
/// and writes it into `working_databar`.
pub fn sourcebar_to_databar_test() {
  let t = timestamp.from_unix_seconds(1_499_040_000)
  let qualified =
    sourcebar.SourceBarOneHour(
      timestamp: t,
      open: 10.0,
      high: 12.0,
      low: 9.0,
      close: 11.0,
      volume: 5,
      closed: None,
    )
  let born = timeframe.sourcebar_to_databar(empty_timeframe(), qualified)
  let assert Some(bar) = born.working_databar
  assert bar.idx == 0 as "nothing archived yet, so the ordinal is 0"
  assert bar.close == 11.0 as "born from the qualified bar"
  // The bar archived last is ordinal 40 -> the new one is 41. This proves the
  // ordinal comes from the ARCHIVED bar, not from a separate counter.
  let archived_bar = listed_databar(40)
  let advanced =
    Timeframe(..empty_timeframe(), archived_databar: Some(archived_bar))
  let born41 = timeframe.sourcebar_to_databar(advanced, qualified)
  let assert Some(bar41) = born41.working_databar
  assert bar41.idx == 41 as "idx comes from the archived bar's idx plus one"
  Nil
}

/// Phase 10 S2 (`10-00-PLAN.md` §S2): sourcebar_gate conses the QUALIFIED bar
/// into `sourcebar_list`, newest first. A rejected bar never enters (the `Ok`
/// arm is the only writer). This is a record for S4 export / offline replay,
/// not read by the pipeline (R39).
pub fn sourcebar_gate_captures_qualified_bar_test() {
  let t = timestamp.from_unix_seconds(1_499_040_000)
  let good =
    sourcebar.SourceBarOneHour(
      timestamp: t,
      open: 10.0,
      high: 12.0,
      low: 9.0,
      close: 11.0,
      volume: 5,
      closed: None,
    )
  // Owner 2026-12-11 (R95): the RECORDING moved to the handover step — the
  // gate is a door with no state, so it cannot write a Timeframe field.
  let updated = timeframe.sourcebar_to_databar(empty_timeframe(), good)
  assert updated.sourcebar_list == [good] as "the one qualified bar is captured"
  // a rejected bar (negative volume) returns Error and captures nothing
  let bad = sourcebar.SourceBarOneHour(..good, volume: -1)
  assert timeframe.sourcebar_gate(bad)
    == Error(sourcebar.SourceBarRejectionUnqualified)
  Nil
}

/// Phase 10 S2: successive qualified bars are prepended, so the list is
/// newest-first. No export reverse: order is the reader's concern — a reader
/// wanting oldest-first prepends as it reads (owner 2026-11-15 08:38 / 08:58).
/// The previous timeframe's list is unchanged — immutable record update.
pub fn sourcebar_gate_captures_newest_first_test() {
  let t = timestamp.from_unix_seconds(1_499_040_000)
  let first =
    sourcebar.SourceBarOneHour(
      timestamp: t,
      open: 10.0,
      high: 12.0,
      low: 9.0,
      close: 11.0,
      volume: 5,
      closed: None,
    )
  let second = sourcebar.SourceBarOneHour(..first, close: 12.0)
  // Owner 2026-12-11 (R95): the recording is the handover step's job now.
  let t1 = timeframe.sourcebar_to_databar(empty_timeframe(), first)
  let t2 = timeframe.sourcebar_to_databar(t1, second)
  assert t2.sourcebar_list == [second, first] as "newest bar sits at the head"
  assert t1.sourcebar_list == [first] as "the earlier timeframe is untouched"
  Nil
}

/// R39 / R41; Phase 10 S1: archiving takes the ONE working_databar, inserts it
/// under ITS OWN idx (key 41 here proves the key is the bar's idx, not a
/// derived size) and clears working_databar back to None. No bar argument.
pub fn timeframe_archived_inserts_by_idx_test() {
  let working_databar = listed_databar(41)
  let timeframe =
    Timeframe(..empty_timeframe(), working_databar: Some(working_databar))
  let updated = timeframe.working_databar_archived(timeframe, ignore_emit)
  assert updated.working_databar == None
  assert dict.get(updated.databar_dict, 41) == Ok(working_databar)
  Nil
}

fn ignore_emit(t: Timeframe) -> Nil {
  let _ = t
  Nil
}
