//// Domain tests for the thin `Desk` ingest route (`ingest_sourcebar`).
////
//// Implements `.planning/phases/22-top-down-rebuild/22-08-PLAN.md` §4.4 and
//// contract `22-05-TIMEFRAME-CONTRACT.md` §4.2/§4.3/§7.
//// The sourcebar travels only domain code: `sourcebar_gate` first, then
//// Desk ▸ Broker ▸ Instrument ▸ Timeframe route and `sourcebar_ingested`,
//// written back through the three owner pairs returning a new `Desk`.

import gleam/dict
import gleam/list
import gleam/option.{None, Some}
import gleam/time/timestamp
import glibe/api/interval
import glibe/api/sourcebar.{
  type SourceBar, SourceBarOneMinute, SourceBarRejectionUnqualified,
}
import glibe/api/symbol
import glibe/binance/account as baccount
import glibe/broker.{type Broker, BinanceBroker, IBBroker}
import glibe/desk.{type Desk, Desk}
import glibe/desk_ingest
import glibe/id
import glibe/instrument
import glibe/timeframe.{type Timeframe}

fn sourcebar_at(offset_seconds: Int, close: Float) -> SourceBar {
  SourceBarOneMinute(
    timestamp: timestamp.from_unix_seconds(1_499_040_000 + offset_seconds),
    open: close -. 1.0,
    high: close +. 1.0,
    low: close -. 2.0,
    close: close,
    volume: 100,
    closed: None,
  )
}

fn seed_broker() -> Broker {
  BinanceBroker(instruments: dict.new(), accounts: dict.new())
}

fn request_with(
  missing_broker: Broker,
  bar: SourceBar,
) -> desk_ingest.IngestRequest {
  desk_ingest.IngestRequest(
    broker_id: id.string_to_broker_id("broker-1"),
    symbol: symbol.string_to_symbol("BTCUSD"),
    missing_broker: missing_broker,
    sourcebar: bar,
  )
}

fn timeframe_of(d: Desk) -> Timeframe {
  let assert Ok(found_broker) =
    desk.get_broker(d, id.string_to_broker_id("broker-1"))
  let assert Ok(found_instrument) =
    broker.get_instrument(found_broker, symbol.string_to_symbol("BTCUSD"))
  let assert Ok(found_timeframe) =
    instrument.get_timeframe(found_instrument, interval.IntervalOneMinute)
  found_timeframe
}

/// Type shape (contract §4): 2 params, subject `Desk` first, `Result(Desk,
/// IngestError)` out — no `#(Desk, DataBar)` tuple.
pub fn ingest_sourcebar_type_shape_test() {
  let _ingest: fn(Desk, desk_ingest.IngestRequest) ->
    Result(Desk, desk_ingest.IngestError) = desk_ingest.ingest_sourcebar
  Nil
}

/// Both `IngestError` constructors are pinned by an exhaustive `case` (R13).
/// `IngestErrorBarNotAdmitted` guards an inner-pipe admission drop (D1); with
/// `bollinger.band`'s convex seven-band construction and `single_bar_test`'s
/// tolerance no public fixture triggers it honestly, so it is covered by its
/// constructor type here and NOT faked end-to-end.
pub fn ingest_error_closed_set_exhaustive_case_test() {
  let errors = [
    desk_ingest.IngestErrorGateRejected(SourceBarRejectionUnqualified),
    desk_ingest.IngestErrorBarNotAdmitted,
  ]
  list.each(errors, fn(err) {
    let label = case err {
      desk_ingest.IngestErrorGateRejected(rejection) ->
        case rejection {
          SourceBarRejectionUnqualified -> "gate-rejected"
          sourcebar.SourceBarRejectionNotClosed -> "gate-not-closed"
        }
      desk_ingest.IngestErrorBarNotAdmitted -> "bar-not-admitted"
    }
    assert label != ""
  })
  Nil
}

/// Gate BEFORE any holder birth (contract §4.2 step 1): an unqualified bar
/// (negative volume) returns the typed gate rejection and leaves the empty
/// `Desk` with zero brokers (no `Broker` was birthed from `missing_broker`).
pub fn ingest_sourcebar_gate_rejects_before_any_holder_birth_test() {
  let empty_desk = Desk(brokers: dict.new())
  let unqualified =
    SourceBarOneMinute(
      timestamp: timestamp.from_unix_seconds(1_499_040_000),
      open: 100.0,
      high: 102.0,
      low: 99.0,
      close: 101.0,
      volume: -1,
      closed: None,
    )
  let outcome =
    desk_ingest.ingest_sourcebar(
      empty_desk,
      request_with(seed_broker(), unqualified),
    )
  assert outcome
    == Error(desk_ingest.IngestErrorGateRejected(SourceBarRejectionUnqualified))
  assert dict.size(empty_desk.brokers) == 0
  assert desk.get_broker(empty_desk, id.string_to_broker_id("broker-1"))
    == Error(Nil)
}

/// An empty `Desk` (`Desk(dict.new())`) births all three holders via
/// `missing_broker` on a qualified bar and lands the first archived bar at
/// idx 0 (`archived_databar` field IS the dict entry, R110).
pub fn ingest_sourcebar_births_holders_from_missing_broker_test() {
  let empty_desk = Desk(brokers: dict.new())
  let assert Ok(updated_desk) =
    desk_ingest.ingest_sourcebar(
      empty_desk,
      request_with(seed_broker(), sourcebar_at(0, 101.0)),
    )
  let updated_tf = timeframe_of(updated_desk)
  assert dict.size(updated_tf.databar_dict) == 1
  assert list.length(updated_tf.sourcebar_list) == 1
  let assert Some(archived) = updated_tf.archived_databar
  assert archived.idx == 0
  let assert Ok(in_dict) = dict.get(updated_tf.databar_dict, 0)
  assert in_dict == archived
  // Original Desk is immutable: still no broker.
  assert dict.size(empty_desk.brokers) == 0
}

/// Three consecutive bars archive at idx 0 / 1 / 2 with `databar_dict` size
/// 1 → 2 → 3 and `sourcebar_list` length 3; the input `desk` at each step is
/// never mutated.
pub fn ingest_sourcebar_three_consecutive_bars_advance_idx_test() {
  let desk0 = Desk(brokers: dict.new())
  let assert Ok(desk1) =
    desk_ingest.ingest_sourcebar(
      desk0,
      request_with(seed_broker(), sourcebar_at(0, 101.0)),
    )
  let tf1 = timeframe_of(desk1)
  assert dict.size(tf1.databar_dict) == 1
  let assert Some(a1) = tf1.archived_databar
  assert a1.idx == 0

  let assert Ok(desk2) =
    desk_ingest.ingest_sourcebar(
      desk1,
      request_with(seed_broker(), sourcebar_at(60, 102.0)),
    )
  let tf2 = timeframe_of(desk2)
  assert dict.size(tf2.databar_dict) == 2
  let assert Some(a2) = tf2.archived_databar
  assert a2.idx == 1

  let assert Ok(desk3) =
    desk_ingest.ingest_sourcebar(
      desk2,
      request_with(seed_broker(), sourcebar_at(120, 103.0)),
    )
  let tf3 = timeframe_of(desk3)
  assert dict.size(tf3.databar_dict) == 3
  assert list.length(tf3.sourcebar_list) == 3
  let assert Some(a3) = tf3.archived_databar
  assert a3.idx == 2
  let assert Ok(in_dict3) = dict.get(tf3.databar_dict, 2)
  assert in_dict3 == a3

  // Intermediate desks remain unchanged values.
  assert dict.size(timeframe_of(desk1).databar_dict) == 1
  assert dict.size(timeframe_of(desk2).databar_dict) == 2
  assert dict.size(desk0.brokers) == 0
}

/// `missing_broker` is used ONLY when `Desk.brokers` has no entry for
/// `broker_id`: an existing `BinanceBroker` with a non-empty `accounts` dict
/// must not be overwritten by a different `missing_broker` (`IBBroker`).
pub fn ingest_sourcebar_does_not_overwrite_existing_broker_accounts_test() {
  let account_key = id.string_to_account_id("acct-1")
  let seeded_binance =
    BinanceBroker(
      instruments: dict.new(),
      accounts: dict.from_list([#(account_key, baccount.BinanceAccount)]),
    )
  let desk_with_broker =
    Desk(
      dict.from_list([#(id.string_to_broker_id("broker-1"), seeded_binance)]),
    )
  let different_missing_broker =
    IBBroker(instruments: dict.new(), accounts: dict.new())

  let assert Ok(updated_desk) =
    desk_ingest.ingest_sourcebar(
      desk_with_broker,
      request_with(different_missing_broker, sourcebar_at(0, 101.0)),
    )
  let assert Ok(found_broker) =
    desk.get_broker(updated_desk, id.string_to_broker_id("broker-1"))
  let assert BinanceBroker(instruments: _, accounts: accounts) = found_broker
  assert dict.size(accounts) == 1
  assert dict.get(accounts, account_key) == Ok(baccount.BinanceAccount)
}
