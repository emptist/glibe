//// The ONE top-level Value. Implements
//// `.planning/BRIEF.md`.
////
//// R50 (owner, verbatim, review of this file): *"most of the code should
//// not be here"* and *"there will always be only one desk in the system"*.
//// This module now holds ONLY `Desk` and the read / write of the ONE Dict
//// `Desk` owns. `Broker` and its two Dicts are in `broker.gleam`,
//// `Instrument` and its Dict in `instrument.gleam`, provider-specific
//// `Account` types in `ib/account.gleam` and `binance/account.gleam` (R85),
//// id types in `id.gleam` (the root placeholder `account.gleam` was moved to
//// `deprecated/2026-12-29-placeholder-cleanup/`).
////
//// READS: `BrokerId`, `Broker`.
//// WRITES: `Desk.brokers`. `get_broker(..)` reads the broker under a key;
//// `put_broker(..)` writes the recomputed broker back under that key.
//// A missing key is `Nil` (core §6 / R37); see `id.gleam`.
////
//// R42 (owner, verbatim): *"但是他上面不再有东西，这是设计要求，
//// 没有其他原因。"* — nothing sits above `Desk`, so there is no
//// `AppConfig` wrapping it. R33 (owner, verbatim): *"Desk是顶层的唯一的
//// 一个Value，整个系统都在他里面，然后逐层嵌套，形成完整系统"*.
//// R50 adds ALWAYS EXACTLY ONE: no `DeskId`, no second Desk, no
//// collection of desks. Nothing sits above it to construct it either
//// (R42 / R49 / R50): `Desk` IS the Value, not a product of a
//// layer above it.
////
//// `timeframe_under` and `put_timeframe_under` are DELETED (R50): the
//// first had no caller, the second made the root do a leaf's work by
//// bypassing the lower levels' own write pairs.
//// R120.4 (22-20, `22-20-PLAN.md`): `merge_timeframe(..)` lives here because
//// it IS a pure `Desk` update (`Desk -> Desk`), and inside it every level
//// writes its OWN Dict only through that level's own `put_*` function
//// (`instrument.put_timeframe` -> `broker.put_instrument` -> `desk.put_broker`)
//// — it never reaches into a lower Dict directly. `desk_loop` (the
//// `receive_forever` mailbox loop) is process-side and stays next to `main`
//// in `src/glibe.gleam` (R33: no actor in this module).
////
//// R37 / R23: identity is the holder's key, so `Broker` never stores its
//// `BrokerId`. R36: no `Market` gap. R20: a dashboard is a VIEW of this
//// Value, not a level of the chain. R33 / R35: the system is ALREADY
//// LIVE; data moves → this Value is recomputed → the view is its
//// projection. No actor, scheduler, clock, poll or monitor belongs here.
////
//// Birth of a missing `Broker` belongs to composition-root startup wiring
//// in `main` (R64 / R86 / R120.2): `Broker` is a provider variant
//// (`BinanceBroker` or `IBBroker`), known where `main` registers a broker's
//// workers; per-bar SourceBar business lives in the `Timeframe` layer (R119).
//// This module provides only the pure `get_broker(..)` / `put_broker(..)`
//// pair over its ONE `brokers` Dict (R50); a missing key is `Error(Nil)`.
//// There is no `DeskId` and no second Desk.

import gleam/dict.{type Dict}
import glibe/api/interval.{type Interval}
import glibe/api/symbol.{type Symbol}
import glibe/broker.{type Broker}
import glibe/id.{type BrokerId}
import glibe/instrument
import glibe/timeframe.{type Timeframe}

/// The root of the chain. The whole system is nested inside this one Value.
/// A dashboard renders a VIEW of it; the `Desk` is the model, not the screen
/// (R20). R36: it holds `Broker` directly, with no gap.
pub type Desk {
  Desk(brokers: Dict(BrokerId, Broker))
}

/// READ down: the broker under this key.
pub fn get_broker(desk: Desk, id: BrokerId) -> Result(Broker, Nil) {
  let Desk(brokers) = desk
  dict.get(brokers, id)
}

/// WRITE: the recomputed broker back under this key.
pub fn put_broker(desk: Desk, id: BrokerId, broker: Broker) -> Desk {
  let Desk(brokers) = desk
  Desk(dict.insert(brokers, id, broker))
}

/// Message carrying one completed `Timeframe` slot computation back to
/// `main`'s loop. Named fields, no tuple (R103); `interval` is the key in
/// `Instrument.timeframes` (R23 — `Timeframe` itself has no `interval` field).
/// Workers send this contract to `main` by importing `glibe/desk` (never the
/// root entry module `glibe`).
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
/// `desk.put_broker(..)` (pure spine write-back of this `Desk` value, R120/R120.4).
/// Sibling intervals, sibling instruments and existing broker accounts are
/// preserved. Callers pass the root loop's CURRENT `desk` for each message
/// (never an old `Desk` snapshot computed by a worker), so concurrent updates
/// never clobber.
pub fn merge_timeframe(
  desk: Desk,
  update: TimeframeSlotUpdate,
) -> Result(Desk, MergeError) {
  case get_broker(desk, update.broker_id) {
    Error(Nil) -> Error(MergeErrorBrokerMissing(update.broker_id))
    Ok(found_broker) -> {
      let updated_instrument =
        broker.instrument_at(found_broker, update.symbol)
        |> instrument.put_timeframe(update.interval, update.timeframe)
      let updated_broker =
        broker.put_instrument(found_broker, update.symbol, updated_instrument)
      Ok(put_broker(desk, update.broker_id, updated_broker))
    }
  }
}
