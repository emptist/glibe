//// Optional cross-holder slot write-back route. Position re-pinned by R119
//// (owner 2027-01-01 19:38): a single bar's processing belongs to the
//// `Timeframe` level — *"比如Desk，需要惊动Desk吗？…一个timeframe的变化，相对于
//// instument来说，是他的一组 timeframe_dict 之一变动了"* — and the UI trigger
//// (`emit`) fires INSIDE `working_databar_archived(..)`, NOT by a caller after
//// `ingest_sourcebar(..)` returns `Ok(Desk)`. So live concurrent ingest enters
//// directly at `timeframe.sourcebar_ingested(..)` (after
//// `timeframe.sourcebar_gate(..)`) on each `Timeframe` at its own pace (R59).
//// This module is kept (R116.3: do not delete unused functions) only as a thin
//// cross-three-holder slot read/write tool (`ingest_sourcebar(..)` writes back
//// through each level's own pair, R50); it passes `emit` straight through to
//// `timeframe.sourcebar_ingested(..)` so view updates never depend on the `Desk`
//// round-trip. This thin-route shape was the AI option B of `22-05` §4, not an
//// owner-coined function name.
////
//// READS: `Desk`, `IngestRequest`, `SourceBar`.
//// WRITES: returns a new `Desk` or an `IngestError`; `emit` fires only inside
//// the archive step on a real archive (never on gate/admission rejection).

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
/// `put_*`. Returns `Result(Desk, IngestError)` value work; `emit` is threaded
/// unchanged into `timeframe.sourcebar_ingested(..)` and fires once inside
/// `working_databar_archived(..)` per real archive (R119), never here after
/// returning `Ok(desk)`. READS: `desk`, `request`. WRITES: returns a new `Desk`
/// or an `IngestError`; calls `emit` via the archive step on real archive.
pub fn ingest_sourcebar(
  desk: Desk,
  request: IngestRequest,
  emit: fn(timeframe.Timeframe) -> Nil,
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
        timeframe.sourcebar_ingested(current_timeframe, qualified, emit)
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
