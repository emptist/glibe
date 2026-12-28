//// Domain tests for the repatriated pure ingest (09-01 Task 1).
////
//// The sourcebar travels only domain code: Desk ▸ Broker ▸ Instrument ▸
//// Timeframe gate → processing → archive, written back through the three
//// owner pairs. The arguments and results are domain types only; a wrong
//// grade fails to compile.

import fixture
import gleam/dict
import gleam/option.{None, Some}
import gleam/time/timestamp
import glibe/api/interval
import glibe/api/sourcebar.{type SourceBar, SourceBarOneMinute}
import glibe/api/symbol
import glibe/broker
import glibe/desk
import glibe/desk_ingest
import glibe/id
import glibe/instrument

fn sourcebar(close: Float) -> SourceBar {
  SourceBarOneMinute(
    timestamp: timestamp.from_unix_seconds(1_499_040_000),
    open: close -. 1.0,
    high: close +. 1.0,
    low: close -. 2.0,
    close: close,
    volume: 100,
    closed: None,
  )
}

/// One sourcebar archives into the Desk under broker-1/BTCUSD/1m and returns the
/// archived DataBar. Pure Desk→Desk: the original desk is unchanged.
pub fn feed_archives_and_returns_databar_test() {
  let desk = fixture.desk_with_one_timeframe()
  let broker_id = id.string_to_broker_id("broker-1")
  let symbol = symbol.string_to_symbol("BTCUSD")
  let interval = interval.IntervalOneMinute
  let assert Ok(#(updated_desk, archived_databar)) =
    desk_ingest.feed(desk, broker_id, symbol, interval, sourcebar(101.0))
  // Desk grew one archived databar at the identity.
  let assert Ok(updated_broker) = desk.get_broker(updated_desk, broker_id)
  let assert Ok(updated_instrument) =
    broker.get_instrument(updated_broker, symbol)
  let assert Ok(timeframe) =
    instrument.get_timeframe(updated_instrument, interval)
  assert dict.size(timeframe.databar_dict) == 1
  // Phase 10 S1: the returned databar IS the one archived at its own idx.
  let assert Ok(archived_in_dict) =
    dict.get(timeframe.databar_dict, archived_databar.idx)
  assert archived_databar.idx == archived_in_dict.idx
  // The source Desk is unchanged: a write returns a new Value.
  let assert Ok(original_broker) = desk.get_broker(desk, broker_id)
  let assert Ok(original_instrument) =
    broker.get_instrument(original_broker, symbol)
  let assert Ok(original_timeframe) =
    instrument.get_timeframe(original_instrument, interval)
  assert dict.size(original_timeframe.databar_dict) == 0
}

/// R110 (owner 2026-12-29, verbatim): *"archived_databar 就是刚刚已经存入
/// databar_dict 的那个原来的 working_databar"* —— the archive step wrote the
/// field AND the dict entry in ONE update, so the bar in hand IS the dict
/// entry. `feed(..)` therefore reads the bar off the FIELD; there is no
/// lookup to recover it.
///
/// This test pins the PROMISE, not the implementation: the returned bar and
/// the bar the archive step HELD are the same value, field and dict entry
/// alike. A `dict.get(..)` round trip would return the same value too — the
/// difference is that the record in hand is now the ANSWER, so the lookup
/// that recovered it is dead weight (R110's judgement 1).
pub fn the_returned_bar_is_the_one_the_archive_step_held_test() {
  let desk = fixture.desk_with_one_timeframe()
  let broker_id = id.string_to_broker_id("broker-1")
  let symbol = symbol.string_to_symbol("BTCUSD")
  let interval = interval.IntervalOneMinute
  let assert Ok(#(updated_desk, archived_databar)) =
    desk_ingest.feed(desk, broker_id, symbol, interval, sourcebar(101.0))

  // The bar the archive step HELD — read off the field, not out of the dict.
  let assert Ok(updated_broker) = desk.get_broker(updated_desk, broker_id)
  let assert Ok(updated_instrument) =
    broker.get_instrument(updated_broker, symbol)
  let assert Ok(timeframe) =
    instrument.get_timeframe(updated_instrument, interval)
  let assert Some(held) = timeframe.archived_databar

  // Same value: the field and the dict entry are ONE bar (one update).
  assert held.idx == archived_databar.idx
  assert held.close == archived_databar.close
  assert held.timestamp == archived_databar.timestamp
  let assert Ok(in_dict) = dict.get(timeframe.databar_dict, held.idx)
  assert in_dict.idx == held.idx
  assert in_dict.close == held.close
  Nil
}

/// Owner 2026-12-05: idx is the archived bar's idx plus one (0 for the first
/// bar) — the archive step advances it by one. Three consecutive feeds must
/// produce idx 0, 1, 2 — no dict.size(..), no gap, no parallel counter.
pub fn feed_advances_idx_across_bars_test() {
  let desk = fixture.desk_with_one_timeframe()
  let broker_id = id.string_to_broker_id("broker-1")
  let symbol = symbol.string_to_symbol("BTCUSD")
  let interval = interval.IntervalOneMinute
  let assert Ok(#(desk0, bar0)) =
    desk_ingest.feed(desk, broker_id, symbol, interval, sourcebar(101.0))
  let assert Ok(#(desk1, bar1)) =
    desk_ingest.feed(desk0, broker_id, symbol, interval, sourcebar(102.0))
  let assert Ok(#(desk2, bar2)) =
    desk_ingest.feed(desk1, broker_id, symbol, interval, sourcebar(103.0))
  assert bar0.idx == 0
  assert bar1.idx == 1
  assert bar2.idx == 2
  let assert Ok(updated_broker) = desk.get_broker(desk2, broker_id)
  let assert Ok(updated_instrument) =
    broker.get_instrument(updated_broker, symbol)
  let assert Ok(timeframe) =
    instrument.get_timeframe(updated_instrument, interval)
  assert dict.size(timeframe.databar_dict) == 3
  // Owner 2026-12-13 (R100.1): the ordinal of the NEXT bar is the archived
  // bar's ordinal plus one — there is no separate counter field any more.
  let assert Some(archived_databar) = timeframe.archived_databar
  assert archived_databar.idx == 2
}

/// An unqualified sourcebar (negative volume) is refused; no Desk change.
pub fn feed_refuses_unqualified_sourcebar_test() {
  let desk = fixture.desk_with_one_timeframe()
  let unqualified_sourcebar =
    SourceBarOneMinute(
      timestamp: timestamp.from_unix_seconds(1_499_040_000),
      open: 100.0,
      high: 102.0,
      low: 99.0,
      close: 101.0,
      volume: -1,
      closed: None,
    )
  assert desk_ingest.feed(
      desk,
      id.string_to_broker_id("broker-1"),
      symbol.string_to_symbol("BTCUSD"),
      interval.IntervalOneMinute,
      unqualified_sourcebar,
    )
    == Error(Nil)
}
