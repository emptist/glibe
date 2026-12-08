//// <**human: this whole thing is a mess, why should you insert so many different things into one function, and why should this function be a separate module?**>
//// 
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

import gleam/dict
import gleam/option.{None, Some}
import gleam/result
import glibe/api/interval.{type Interval}
import glibe/api/sourcebar.{type SourceBar}
import glibe/api/symbol.{type Symbol}
import glibe/broker
import glibe/databar.{type DataBar}
import glibe/desk.{type Desk}
import glibe/id.{type BrokerId}
import glibe/instrument
import glibe/timeframe

/// Feed ONE qualified SourceBar into the Desk at the identity
/// `(broker_id, symbol, interval)`. Runs the single domain door and processing
/// line, writes the recomputed Timeframe back up through Instrument → Broker →
/// Desk, and returns the archived databar.
/// READS: `desk` and its three owner Dicts; WRITES: a new `Desk`.
/// Owner 2026-12-05: this layer does NOT touch idx. `sourcebar_gate` reads
/// `Timeframe.next_idx` (written by the previous `working_databar_archived`)
/// and passes it into `to_databar`; SourceBar carries no ordinal.
/// Phase 10 S1: the returned bar's key comes from the gate's `working_databar.idx`
/// (the single source of truth), then `databar_dict` is read BY that key —
/// no `max_idx` / `dict.size - 1` guessing. `Error(Nil)` on a rejected bar,
/// missing settings, or a missing archived bar.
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
  // Owner 2026-12-05: the gate takes the plain SourceBar; it reads next_idx
  // off its own Timeframe. This layer assigns no ordinal (no with_idx, no
  // dict.size) — it only routes by identity and reads the archived bar back.
  use gated_timeframe <- result.try(
    result.map_error(timeframe.sourcebar_gate(timeframe, sourcebar), fn(_) {
      Nil
    }),
  )
  // Owner 2026-12-06: sourcebar_gate only validates and records the qualified
  // bar; it builds no databar. The birth is timeframe.working_databar_born —
  // it needs Timeframe.next_idx, so it stays in the timeframe module.
  let born_timeframe = timeframe.working_databar_born(gated_timeframe)
  // `working_databar` is THE bar in flight: its idx is the key the archive
  // step uses (Phase 10 S1, 10-00-PLAN §2). Read the final bar back by that
  // key, never by guessing the largest key in the dict.
  use working_databar <- result.try(case born_timeframe.working_databar {
    Some(working_databar) -> Ok(working_databar)
    None -> Error(Nil)
  })
  let processed_timeframe = timeframe.databar_processing(born_timeframe)
  case dict.get(processed_timeframe.databar_dict, working_databar.idx) {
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
