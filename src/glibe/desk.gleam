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
//// That is why NO function here walks from `Desk` down to `Timeframe`.
//// `timeframe_under` and `put_timeframe_under` are DELETED (R50): the
//// first had no caller, the second made the root do a leaf's work.
//// Each level calls its OWN read / write pair (R38); a caller holding
//// the keys reaches the owning `Instrument` level by level.
////
//// R37 / R23: identity is the holder's key, so `Broker` never stores its
//// `BrokerId`. R36: no `Market` gap. R20: a dashboard is a VIEW of this
//// Value, not a level of the chain. R33 / R35: the system is ALREADY
//// LIVE; data moves → this Value is recomputed → the view is its
//// projection. No actor, scheduler, clock, poll or monitor belongs here.
////
//// R65 §3 / R69 §3 (owner): production had NO birth point for the nested
//// chain, so a Desk starting empty (`mutate.initial`) could never process one
//// bar. `broker_at(..)` below is the birth point at THIS level: it reads the
//// `brokers` Dict and, on a miss, writes the `Broker` constructor directly at
//// the point of need (R64 — the constructor IS the birth, no `new`). The
//// recomputed broker is written back by `put_broker(..)` in the same route (R50).
//// The same rule is applied at the two levels below: `broker.instrument_at(..)`
//// and `instrument.timeframe_at(..)`. No type changes (shape A′, R65 §4).
////
//// R19 status (2026-12-29 核正): `get_broker(..)` / `put_broker(..)` filled;
//// `broker_at(..)` returns the stored `Broker` on a hit, but its miss branch
//// is a `todo` (`16-04/17` provider-variant birth under R86 — one of the 9
//// WAE baseline warnings, see `.planning/GDLTDD.md`). The Desk holds ONE
//// `brokers` Dict; there is no `DeskId` and no second Desk.

import gleam/dict.{type Dict}
import glibe/broker.{type Broker}
import glibe/id.{type BrokerId}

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

/// READ down: the broker under this key. The caller writes any recomputed
/// broker back with `put_broker(..)` in the same step (R50).
///
/// MISS BIRTH IS UNRESOLVED (16-04): R86 made `Broker` a provider variant, so
/// an empty holder must be either `BinanceBroker` or `IBBroker`. Which one is
/// a real decision owner has not stated — `BrokerId` carries no provider
/// identity (id.gleam), so this function cannot know. Per R64 a value is born
/// where it is owned: the provider is known at the feed boundary, which is
/// Phase 17's job. This birth is deliberately left as `todo`, NOT a fabricated
/// default — fabricating one would be inventing an owner decision.
pub fn broker_at(desk: Desk, id: BrokerId) -> Broker {
  let Desk(brokers) = desk
  case dict.get(brokers, id) {
    Ok(broker) -> broker
    Error(Nil) -> todo as "16-04/17: provider birth belongs to feed (R64, R86)"
  }
}

/// WRITE: the recomputed broker back under this key.
pub fn put_broker(desk: Desk, id: BrokerId, broker: Broker) -> Desk {
  let Desk(brokers) = desk
  Desk(dict.insert(brokers, id, broker))
}
