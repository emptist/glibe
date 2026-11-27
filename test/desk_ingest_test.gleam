//// Domain tests for the repatriated pure ingest (09-01 Task 1).
////
//// The bar travels only domain code: Desk ▸ Broker ▸ Instrument ▸ Timeframe
//// gate → processing → archive, written back through the three owner pairs.
//// The arguments and results are domain types only; a wrong grade fails to compile.

import fixture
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

fn bar(close: Float) -> SourceBar {
  SourceBarOneMinute(
    timestamp: timestamp.from_unix_seconds(1_499_040_000),
    open: close -. 1.0,
    high: close +. 1.0,
    low: close -. 2.0,
    close: close,
    volume: 100,
  )
}

/// One bar archives into the Desk under broker-1/BTCUSD/1m and returns the
/// archived DataBar. Pure Desk→Desk: the original desk is unchanged.
pub fn feed_archives_and_returns_bar_test() {
  let desk_value = fixture.desk_with_one_timeframe()
  let broker_id = id.string_to_broker_id("broker-1")
  let sym = symbol.string_to_symbol("BTCUSD")
  let iv = interval.IntervalOneMinute
  let assert Ok(#(next, archived)) =
    desk_ingest.feed(desk_value, broker_id, sym, iv, bar(101.0))
  // Desk grew one archived bar at the identity.
  let assert Ok(broker_value) = desk.get_broker(next, broker_id)
  let assert Ok(instrument_value) = broker.get_instrument(broker_value, sym)
  let assert Ok(tf) = instrument.get_timeframe(instrument_value, iv)
  assert timeframe.bars_listed(tf.databar_list) == 1
  // The returned bar IS the one archived (same idx as the head).
  case tf.databar_list {
    [head, ..] -> {
      assert archived.idx == head.idx
      Nil
    }
    [] -> panic as "a fed bar must archive one bar"
  }
  // The source Desk is unchanged: a write returns a new Value.
  let assert Ok(original_broker) = desk.get_broker(desk_value, broker_id)
  let assert Ok(original_inst) = broker.get_instrument(original_broker, sym)
  let assert Ok(original_tf) = instrument.get_timeframe(original_inst, iv)
  assert timeframe.bars_listed(original_tf.databar_list) == 0
}

/// An unqualified bar (negative volume) is refused; no Desk change.
pub fn feed_refuses_unqualified_bar_test() {
  let desk_value = fixture.desk_with_one_timeframe()
  let bad =
    SourceBarOneMinute(
      timestamp: timestamp.from_unix_seconds(1_499_040_000),
      open: 100.0,
      high: 102.0,
      low: 99.0,
      close: 101.0,
      volume: -1,
    )
  assert desk_ingest.feed(
      desk_value,
      id.string_to_broker_id("broker-1"),
      symbol.string_to_symbol("BTCUSD"),
      interval.IntervalOneMinute,
      bad,
    )
    == Error(Nil)
}
