//// <**human: this whole thing is a mess, why should you insert so many different things into one function, and why should this function be a separate module?**>
//// 
//// PHASE 22 CONTRACT (22-05; implements `.planning/phases/22-top-down-rebuild/22-00-MASTER-PLAN.md`):
//// S12 ownership ruling is `.planning/phases/22-top-down-rebuild/22-05-TIMEFRAME-CONTRACT.md`
//// §4: merging this cross-three-level route INTO `desk.gleam` was rejected by R50
//// (owner: *"you ask a desk to do the things that should be done by the instrument?
//// are you mad?"*). This module stays as a THIN ROUTE only (target replacement
//// `ingest_sourcebar(desk: Desk, request: IngestRequest) -> Result(Desk, IngestError)`,
//// 2 params, no tuple return, `interval` taken from `sourcebar.interval(..)` instead
//// of a duplicate parameter, gate BEFORE any holder birth, `desk.get_broker` with an
//// explicit missing-broker value instead of `broker_at`, and explicit rejection of
//// bars dropped by `bar_admitted` so an older `archived_databar` is never returned
//// as if newly archived — defect D1 in the contract). The `feed` body below is
//// unchanged in 22-05 and is replaced via RED -> GREEN in 22-08.
////
//// Historical origin (pure domain Desk->Desk ingest): `.planning/phases/09-clean-up-vu/09-01-PLAN.md` Task 1.
////
//// This holds the pure Desk→Desk ingest previously located at
//// `app/mutate.gleam:240-269`. It routes one qualified `SourceBar` by the three
//// domain identity keys through `sourcebar_gate(..)` → `databar_processing(..)` → the
//// three `put_*` write pairs, and returns the ONE archived `DataBar`. It is
//// domain state work (R33, G1/G5), the glibe counterpart of glib
//// `trading/ingest.gleam:57-71`.
////
//// READS: `Desk`, the three identity types, `SourceBar`, the interval settings.
//// WRITES: a new `Desk`; readers/writers named on each `///` (R47).

import gleam/option.{None, Some}
import gleam/result
import glibe/api/interval.{type Interval}
import glibe/api/sourcebar.{type SourceBar, type SourceBarRejection}
import glibe/api/symbol.{type Symbol}
import glibe/broker.{type Broker}
import glibe/databar.{type DataBar}
import glibe/desk.{type Desk}
import glibe/id.{type BrokerId}
import glibe/instrument
import glibe/timeframe

/// The inputs `ingest_sourcebar` needs to route ONE arriving `SourceBar`:
/// `broker_id` and `symbol` are the `Desk` and `Broker` holder keys; the
/// interval comes from `sourcebar.interval(of: sourcebar)` (never a duplicate
/// parameter); `missing_broker` is the provider-chosen `Broker` constructor
/// value used ONLY if `Desk.brokers` has no entry for `broker_id` (R86/R64).
/// READS: all four fields by `ingest_sourcebar`. WRITES: never mutated.
pub type IngestRequest {
  IngestRequest(
    broker_id: BrokerId,
    symbol: Symbol,
    missing_broker: Broker,
    sourcebar: SourceBar,
  )
}

/// Typed business failure of `ingest_sourcebar` (R13 closed set, R21 prefix;
/// never `Error(Nil)` for distinct failure kinds). `IngestErrorGateRejected`
/// carries the price checker's `SourceBarRejection` and leaves `Desk` untouched;
/// `IngestErrorBarNotAdmitted` reports an inner-pipe admission drop and never
/// returns or writes back a stale `archived_databar` (defect D1).
pub type IngestError {
  IngestErrorGateRejected(SourceBarRejection)
  IngestErrorBarNotAdmitted
}

/// ONE thin route across the three holder levels (contract §4): gate the
/// `SourceBar` FIRST (`timeframe.sourcebar_gate`), then resolve/birth holders
/// by each level's own read/birth pair, run `timeframe.sourcebar_ingested`,
/// confirm a bar landed at the expected idx (never an old `archived_databar`
/// standing in for a dropped bar — D1), and write back with each level's own
/// `put_*`. Pure `Desk -> Result(Desk, IngestError)` value work (R33/R50).
/// READS: `desk`, `request`. WRITES: returns a new `Desk` or an `IngestError`.
pub fn ingest_sourcebar(
  desk: Desk,
  request: IngestRequest,
) -> Result(Desk, IngestError) {
  todo as "22-08 ingest_sourcebar thin route pending RED"
}

/// Feed ONE qualified SourceBar into the Desk at the identity
/// `(broker_id, symbol, interval)`. Runs the single domain door and processing
/// line, writes the recomputed Timeframe back up through Instrument → Broker →
/// Desk, and returns the archived databar.
/// READS: `desk` and its three owner Dicts; WRITES: a new `Desk`.
/// Owner 2026-12-05: this layer does NOT touch idx. The conversion step
/// numbers the bar with the archived bar's ordinal plus one (owner 2026-12-15)
/// and passes it into `to_databar(..)`; SourceBar carries no ordinal.
/// Phase 10 S1: the returned bar is the one the ARCHIVE STEP HELD — the
/// archive step wrote `archived_databar: Some(working_databar)` and
/// `databar_dict: dict.insert(.., working_databar.idx, working_databar)` in
/// ONE update (one value, two places), so the field IS the bar this call is
/// about. R110 (owner 2026-12-29): a record in hand is the answer — a lookup
/// that only recovers what the record already carries is dead weight, so
/// nothing is looked up and no `max_idx` / `dict.size(..) - 1` guessing is
/// possible either. `Error(Nil)` on a rejected bar, missing settings, or a
/// missing archived bar.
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
  // Owner 2026-12-11 (R95): the gate is a DOOR — it takes the bar and hands
  // back the qualified one (or rejects it). It holds no state and takes no
  // Timeframe. The three steps after it are the timeframe's own pipe:
  // convert -> process -> archive.
  use qualified <- result.try(
    result.map_error(timeframe.sourcebar_gate(sourcebar), fn(_) { Nil }),
  )
  let processed_timeframe = timeframe.sourcebar_ingested(timeframe, qualified)
  // The bar that was just archived IS the one this call is about — the
  // archive step held it (R93 §3). Read it off the FIELD, not out of the
  // dict: the archive step wrote that field and the dict entry in ONE update
  // (one value, two places), so the field IS the entry (R110 — a record in
  // hand is the answer; the lookup that recovered it was dead weight).
  use archived_databar <- result.try(case processed_timeframe.archived_databar {
    Some(archived_databar) -> Ok(archived_databar)
    None -> Error(Nil)
  })
  let updated_instrument =
    instrument.put_timeframe(instrument, interval, processed_timeframe)
  let updated_broker = broker.put_instrument(broker, symbol, updated_instrument)
  let updated_desk = desk.put_broker(desk, broker_id, updated_broker)
  Ok(#(updated_desk, archived_databar))
}
