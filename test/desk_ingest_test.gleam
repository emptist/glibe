//// Domain tests for the repatriated pure ingest (09-01 Task 1).
////
//// The sourcebar travels only domain code: Desk ▸ Broker ▸ Instrument ▸
//// Timeframe gate → processing → archive, written back through the three
//// owner pairs. The arguments and results are domain types only; a wrong
//// grade fails to compile.

import fixture
import gleam/option.{None}
import gleam/time/timestamp
import glibe/api/interval
import glibe/api/sourcebar.{type SourceBar, SourceBarOneMinute}
import glibe/api/symbol
import glibe/broker
import glibe/desk
import glibe/desk_ingest
import glibe/id
import glibe/instrument
import glibe/timeframe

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
  assert timeframe.bars_listed(timeframe.databar_list) == 1
  // The returned databar IS the one archived (same idx as the head).
  case timeframe.databar_list {
    [databar, ..] -> {
      assert archived_databar.idx == databar.idx
      Nil
    }
    [] -> panic as "a fed sourcebar must archive one databar"
  }
  // The source Desk is unchanged: a write returns a new Value.
  let assert Ok(original_broker) = desk.get_broker(desk, broker_id)
  let assert Ok(original_instrument) =
    broker.get_instrument(original_broker, symbol)
  let assert Ok(original_timeframe) =
    instrument.get_timeframe(original_instrument, interval)
  assert timeframe.bars_listed(original_timeframe.databar_list) == 0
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
