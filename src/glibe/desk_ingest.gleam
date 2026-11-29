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
/// Desk, and returns the archived databar at the head.
/// READS: `desk` and its three owner Dicts; WRITES: a new `Desk`.
/// `Error(Nil)` on a rejected bar, missing settings, or an empty processed list.
pub fn feed(
  desk: Desk,
  broker_id: BrokerId,
  symbol: Symbol,
  interval: Interval,
  sourcebar: SourceBar,
) -> Result(#(Desk, DataBar), Nil) {
  let broker = desk.broker_at(desk, broker_id)
  let instrument = broker.instrument_at(broker, symbol)
  let timeframe = instrument.timeframe_at(instrument, interval)
  use settings <- result.try(
    result.map_error(config.for_interval_default(interval), fn(_) { Nil }),
  )
  use gated_timeframe <- result.try(
    result.map_error(timeframe.sourcebar_gate(timeframe, sourcebar), fn(_) {
      Nil
    }),
  )
  let processed_timeframe =
    timeframe.databar_processing(gated_timeframe, settings)
  case list.first(processed_timeframe.databar_list) {
    Error(_) -> Error(Nil)
    Ok(databar) -> {
      let updated_instrument =
        instrument.put_timeframe(instrument, interval, processed_timeframe)
      let updated_broker =
        broker.put_instrument(broker, symbol, updated_instrument)
      let updated_desk = desk.put_broker(desk, broker_id, updated_broker)
      Ok(#(updated_desk, databar))
    }
  }
}
