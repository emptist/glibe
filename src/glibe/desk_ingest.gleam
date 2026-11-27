//// Pure domain ingest — implements `.planning/phases/09-clean-up-vu/09-01-PLAN.md` Task 1.
////
//// This holds the pure Desk→Desk ingest previously located at
//// `app/mutate.gleam:240-269`. It routes one qualified `SourceBar` by the three
//// domain identity keys through `sourcebar_gate` → `databar_processing` → the
//// three `put_*` write pairs, and returns the ONE archived `DataBar`. It is
//// domain state work (R33, G1/G5), the glibe counterpart of glib
//// `trading/ingest.gleam:57-71`.
////
//// READS: `Desk`, the three identity types, `SourceBar`, the interval settings.
//// WRITES: a new `Desk`; readers/writers named on each `///` (R47).

import gleam/list
import gleam/result
import glibe/api/interval.{type Interval}
import glibe/api/sourcebar.{type SourceBar}
import glibe/api/symbol.{type Symbol}
import glibe/broker
import glibe/config
import glibe/databar.{type DataBar}
import glibe/desk.{type Desk}
import glibe/id.{type BrokerId}
import glibe/instrument
import glibe/timeframe

/// Feed ONE qualified SourceBar into the Desk at the identity
/// `(broker_id, symbol, interval)`. Runs the single domain door and processing
/// line, writes the recomputed Timeframe back up through Instrument → Broker →
/// Desk, and returns the archived bar at the head.
/// READS: `desk_value` and its three owner Dicts; WRITES: a new `Desk`.
/// `Error(Nil)` on a rejected bar, missing settings, or an empty processed list.
pub fn feed(
  desk_value: Desk,
  broker_id: BrokerId,
  symbol: Symbol,
  interval: Interval,
  sourcebar: SourceBar,
) -> Result(#(Desk, DataBar), Nil) {
  let broker_value = desk.broker_at(desk_value, broker_id)
  let instrument_value = broker.instrument_at(broker_value, symbol)
  let timeframe_value = instrument.timeframe_at(instrument_value, interval)
  use settings <- result.try(
    result.map_error(config.for_interval_default(interval), fn(_) { Nil }),
  )
  use gated <- result.try(
    result.map_error(
      timeframe.sourcebar_gate(timeframe_value, sourcebar),
      fn(_) { Nil },
    ),
  )
  let processed = timeframe.databar_processing(gated, settings)
  case list.first(processed.databar_list) {
    Error(_) -> Error(Nil)
    Ok(bar) -> {
      let new_instrument =
        instrument.put_timeframe(instrument_value, interval, processed)
      let new_broker =
        broker.put_instrument(broker_value, symbol, new_instrument)
      let new_desk = desk.put_broker(desk_value, broker_id, new_broker)
      Ok(#(new_desk, bar))
    }
  }
}
