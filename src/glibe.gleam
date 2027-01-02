//// App composition root and `main` home (owner 2026-11-27: app `main` lives
//// in this file). The ONE root `Desk` lives inside `main` as its local loop
//// state (R120.1, owner 2027-01-01 19:52: *"desk 可以放在整个项目的main函数里面"*).
////
//// Boundaries (R33 / R42 / R50 / R119 / R120 / R120.2):
//// - Nothing wraps above `Desk` and no worker holds a root `Desk` copy:
////   workers hold/compute their own `Timeframe`; completed slots come back
////   to `main` over its BEAM `Subject` channel and are merged serially.
//// - `merge_timeframe(..)` is pure spine write-back through each level's own
////   `put_*`; it contains NO SourceBar gate, NO `idx` guesswork and NO
////   `databar_dict` lookup.
//// - View updates do NOT wait for root `Desk` merge: `emit` is passed into
////   `timeframe.sourcebar_ingested(..)` and fires inside
////   `working_databar_archived(..)` at the archive instant (R119).

import gleam/dict
import gleam/erlang/process.{type Subject}
import glibe/api/interval.{type Interval}
import glibe/api/symbol.{type Symbol}
import glibe/broker
import glibe/desk.{type Desk, Desk}
import glibe/id.{type BrokerId}
import glibe/instrument
import glibe/timeframe.{type Timeframe}

/// Message carrying one completed `Timeframe` slot computation back to
/// `main`'s loop. Named fields, no tuple (R103); `interval` is the key in
/// `Instrument.timeframes` (R23 — `Timeframe` itself has no `interval` field).
pub type TimeframeSlotUpdate {
  TimeframeSlotUpdate(
    broker_id: BrokerId,
    symbol: Symbol,
    interval: Interval,
    timeframe: Timeframe,
  )
}

/// Typed failure of `merge_timeframe(..)` (R13 closed type, R21 constructor).
/// Broker birth belongs to `main` startup wiring, never to a bar-ingest
/// request; merging for an unregistered `broker_id` is reported explicitly.
pub type MergeError {
  MergeErrorBrokerMissing(BrokerId)
}

/// Merge one completed `Timeframe` slot update into the latest root `desk`
/// via `instrument.put_timeframe(..)` -> `broker.put_instrument(..)` ->
/// `desk.put_broker(..)` (pure spine write-back, R120). Sibling intervals,
/// sibling instruments and existing broker accounts are preserved.
/// Callers pass `main`'s CURRENT `desk` for each message (never an old `Desk`
/// snapshot computed by a worker), so concurrent updates never clobber.
pub fn merge_timeframe(
  desk: Desk,
  update: TimeframeSlotUpdate,
) -> Result(Desk, MergeError) {
  case desk.get_broker(desk, update.broker_id) {
    Error(Nil) -> Error(MergeErrorBrokerMissing(update.broker_id))
    Ok(found_broker) -> {
      let updated_instrument =
        broker.instrument_at(found_broker, update.symbol)
        |> instrument.put_timeframe(update.interval, update.timeframe)
      let updated_broker =
        broker.put_instrument(found_broker, update.symbol, updated_instrument)
      Ok(desk.put_broker(desk, update.broker_id, updated_broker))
    }
  }
}

/// Serial root-`Desk` merge loop running inside `main`'s BEAM process.
/// Mailbox ordering serializes concurrent worker completions: each update
/// is merged into the `desk` produced by the previous step.
fn desk_loop(desk: Desk, updates: Subject(TimeframeSlotUpdate)) -> Nil {
  let update = process.receive_forever(from: updates)
  let next_desk = case merge_timeframe(desk, update) {
    Ok(updated_desk) -> updated_desk
    Error(_) -> desk
  }
  desk_loop(next_desk, updates)
}

/// Entry point (`main`). Constructs the initial root `Desk` locally inside
/// `main` and runs the serial merge loop on `main`'s `Subject` (R120.1).
/// Domain modules never import this root module and never hold a `Desk` copy.
pub fn main() {
  let initial_desk = Desk(brokers: dict.new())
  let updates = process.new_subject()
  desk_loop(initial_desk, updates)
}
