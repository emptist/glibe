//// Composition-root merge runtime for the ONE root `Desk` (implements
//// `.planning/phases/22-top-down-rebuild/22-19-PLAN.md`, R120.3).
////
//// Why this module exists instead of `src/glibe.gleam` (entry module) or
//// `src/glibe/desk.gleam`:
//// - `TimeframeSlotUpdate` is the worker -> root-holder message contract.
////   Keeping it in the entry module `glibe` would force future worker
////   modules to `import glibe` while `main` imports workers (cycle).
//// - `merge_timeframe(..)` crosses three levels via their OWN public
////   `put_*` pairs (`instrument.put_timeframe` -> `broker.put_instrument`
////   -> `desk.put_broker`). It must NOT live in `src/glibe/desk.gleam`:
////   R50 forbids a `Desk` module function walking from `Desk` down to
////   `Timeframe` ("you ask a desk to do the things that should be done
////   by the instrument?", `docs/RULINGS.md` R50).
//// - Boundary (R33 / R42 / R50 / R119 / R120 / R120.3):
////   workers hold/compute only `Timeframe`; completed slots come back to
////   `main`'s process over its BEAM `Subject` and are merged serially by
////   `desk_loop(..)` (tail-recursive on `main`'s process stack — no new
////   process spawned, no module-level mutable state, no `Desk` copies).
//// - View updates do NOT wait for root `Desk` merge: `emit` fires inside
////   `working_databar_archived(..)` at the archive instant (R119).

import gleam/erlang/process.{type Subject}
import glibe/api/interval.{type Interval}
import glibe/api/symbol.{type Symbol}
import glibe/broker
import glibe/desk.{type Desk}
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
/// Tail-recursive on the calling process (`main`): mailbox ordering
/// serializes concurrent worker completions, each merged into the `desk`
/// produced by the previous step. `Error` keeps current `desk`.
pub fn desk_loop(desk: Desk, updates: Subject(TimeframeSlotUpdate)) -> Nil {
  let update = process.receive_forever(from: updates)
  let next_desk = case merge_timeframe(desk, update) {
    Ok(updated_desk) -> updated_desk
    Error(_) -> desk
  }
  desk_loop(next_desk, updates)
}
