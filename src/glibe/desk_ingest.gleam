//// <**human: this whole thing is a mess, why should you insert so many different things into one function, and why should this function be a separate module?**>
//// 
//// Ownership (contract `22-05-TIMEFRAME-CONTRACT.md` §4, implements
//// `.planning/phases/22-top-down-rebuild/22-08-PLAN.md` §1.7): merging this
//// cross-three-level route INTO `desk.gleam` was rejected by R50 (owner:
//// *"you ask a desk to do the things that should be done by the instrument?
//// are you mad?"*). This module holds ONLY the thin route
//// `ingest_sourcebar(desk, request)` and its request/error types: 2 params,
//// no tuple return, interval read from `sourcebar.interval(..)`, gate BEFORE
//// any holder birth, explicit `missing_broker` value used only on a miss, and
//// explicit rejection of bars dropped by `bar_admitted` so an older
//// `archived_databar` is never written back as if newly archived (defect D1).
////
//// READS: `Desk`, `IngestRequest`, `SourceBar`.
//// WRITES: returns a new `Desk` or an `IngestError` (pure `Desk -> Desk` work,
//// R33); each holder level is read and written by its own pair (R50).

import gleam/dict
import gleam/option.{None, Some}
import glibe/api/sourcebar.{type SourceBar, type SourceBarRejection}
import glibe/api/symbol.{type Symbol}
import glibe/broker.{type Broker}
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
  case timeframe.sourcebar_gate(request.sourcebar) {
    Error(rejection) -> Error(IngestErrorGateRejected(rejection))
    Ok(qualified) -> {
      let interval = sourcebar.interval(of: qualified)
      let found_broker = case desk.get_broker(desk, request.broker_id) {
        Ok(existing) -> existing
        Error(Nil) -> request.missing_broker
      }
      let found_instrument = broker.instrument_at(found_broker, request.symbol)
      let current_timeframe =
        instrument.timeframe_at(found_instrument, interval)
      let expected_idx = case current_timeframe.archived_databar {
        Some(archived) -> archived.idx + 1
        None -> 0
      }
      let processed_timeframe =
        timeframe.sourcebar_ingested(current_timeframe, qualified)
      case dict.get(processed_timeframe.databar_dict, expected_idx) {
        Error(_) -> Error(IngestErrorBarNotAdmitted)
        Ok(_) -> {
          let updated_instrument =
            instrument.put_timeframe(
              found_instrument,
              interval,
              processed_timeframe,
            )
          let updated_broker =
            broker.put_instrument(
              found_broker,
              request.symbol,
              updated_instrument,
            )
          Ok(desk.put_broker(desk, request.broker_id, updated_broker))
        }
      }
    }
  }
}
