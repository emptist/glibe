//// One broker and the two dictionaries it holds. Implements
//// `.planning/BRIEF.md`.
////
//// R50 (owner, verbatim, review of `desk.gleam`): *"should be in its own
//// file"* on this type and on `get_instrument(..)` / `put_instrument(..)`.
//// `get_account` / `put_account` come here by the SAME rule — they read
//// and write `Broker.accounts`, whose holder is `Broker`, not `Desk`.
//// The owner did not label those two individually; this is the rule he
//// stated applied one level further, not a new name.
////
//// READS: `Symbol`, `AccountId`, `Instrument`, `Account`.
//// WRITES: `Broker.instruments` and `Broker.accounts`. Every function here
//// takes a `Broker` as its subject; none takes a `Desk`. A missing key
//// is `Nil` (core §6 / R37); see `id.gleam`.
////
//// R20 / R37: `Desk ▸ Broker ▸ Instrument ▸ Timeframe`; a level of the
//// main chain has TWO ownership relations, up and down. `Broker` is
//// keyless: its `BrokerId` is the key in `Desk.brokers`, held by `Desk`.
//// R33 / R36: a broker also holds a group of accounts; `Account` is not a
//// level of the chain. No `Market` sits above `Broker` — neither
//// direction of that relation holds (R36).
//// R34: a broker IS an api provider seen from another angle; no separate
//// provider / data-source framework is layered on top.
////
//// R65 §3 / R69 §3 (owner): the nested chain had NO birth point, so a Desk
//// starting empty could never process one bar. `instrument_at(..)` is the birth
//// point at THIS level: it reads `Broker.instruments` and, on a miss, writes
//// the `Instrument` constructor directly at the point of need (R64 — no
//// `new`). The recomputed instrument is put back by `put_instrument(..)` in the
//// same route (R50). The same rule is applied one level down
//// (`instrument.timeframe_at(..)`); one level up (`Broker` miss birth) the
//// provider-specific `missing_broker` comes from the ingest route. No type changes.
////
//// R19 status: 5 bodies filled — `instrument_at(..)` (RED→GREEN via
//// `test/runtime_publish_test.gleam`), `get_instrument(..)` / `put_instrument(..)`
//// and `get_account` / `put_account`, the read/write pairs of this layer
//// (R50: a function goes with the Dict it reads and writes). No `todo` remains.

import gleam/dict.{type Dict}
import glibe/api/symbol.{type Symbol}
import glibe/binance/account as baccount
import glibe/ib/account as iaccount
import glibe/id.{type AccountId}
import glibe/instrument.{type Instrument, Instrument}

/// A broker IS the provider's identity (R86 owner verbatim: *"难道你用一个
/// 抽象的Broker去做交易？"*). One variant per provider; each variant holds its
/// OWN account type (R85: baccount.BinanceAccount and iaccount.IBAccount are NOT interchangeable).
/// There is no generic `Broker(instruments, accounts)` shell any more.
///
/// The `accounts` field has a DIFFERENT type per variant, so Gleam forbids
/// reading `broker.accounts` directly (gleam-core §3; compiler-verified in
/// 16-01-FINDINGS). Every account read/write must match the variant.
/// `instruments` is identical in both variants, so it IS directly readable.
///
/// R86 判据 3 asks each provider's Broker be defined in its own folder, but
/// Gleam forbids extensible variants (core §1) — all ctors of one type must
/// live in one file. This is the language-forced deviation, recorded in
/// 16-01-FINDINGS; the provider ACCOUNT types do live in their own folders.
pub type Broker {
  BinanceBroker(
    instruments: Dict(Symbol, Instrument),
    accounts: Dict(AccountId, baccount.BinanceAccount),
  )
  IBBroker(
    instruments: Dict(Symbol, Instrument),
    accounts: Dict(AccountId, iaccount.IBAccount),
  )
}

/// READ down: the instrument under this name. `instruments` is common to both
/// variants (same name/position/type), so it is directly readable (core §3).
pub fn get_instrument(
  broker: Broker,
  symbol: Symbol,
) -> Result(Instrument, Nil) {
  dict.get(broker.instruments, symbol)
}

/// READ down, with the birth of an empty holder on a miss: the instrument
/// under this name, or a fresh `Instrument` written directly here (R64 — no
/// `new`). It reads `broker.instruments`; `put_instrument(..)` writes it back (R50).
pub fn instrument_at(broker: Broker, symbol: Symbol) -> Instrument {
  case dict.get(broker.instruments, symbol) {
    Ok(instrument) -> instrument
    Error(Nil) -> Instrument(dict.new())
  }
}

/// WRITE: the recomputed instrument back under this name. Each variant is
/// rebuilt with its OWN accounts dict (which cannot be read generically).
pub fn put_instrument(
  broker: Broker,
  symbol: Symbol,
  instrument: Instrument,
) -> Broker {
  case broker {
    BinanceBroker(instruments: instruments, accounts: accounts) ->
      BinanceBroker(dict.insert(instruments, symbol, instrument), accounts)
    IBBroker(instruments: instruments, accounts: accounts) ->
      IBBroker(dict.insert(instruments, symbol, instrument), accounts)
  }
}

/// READ down: Binance's account under this key. A non-Binance broker has no
/// Binance account, so it returns Error(Nil) (R85: accounts are not common).
pub fn get_binance_account(
  broker: Broker,
  id: AccountId,
) -> Result(baccount.BinanceAccount, Nil) {
  case broker {
    BinanceBroker(accounts: accounts, ..) -> dict.get(accounts, id)
    IBBroker(..) -> Error(Nil)
  }
}

/// WRITE: Binance's recomputed account back under this key. Other variants
/// are returned unchanged (no cross-provider account write, R85).
pub fn put_binance_account(
  broker: Broker,
  id: AccountId,
  account: baccount.BinanceAccount,
) -> Broker {
  case broker {
    BinanceBroker(instruments: instruments, accounts: accounts) ->
      BinanceBroker(instruments, dict.insert(accounts, id, account))
    ib -> ib
  }
}

/// READ down: IB's account under this key (R85: not interchangeable).
pub fn get_ib_account(
  broker: Broker,
  id: AccountId,
) -> Result(iaccount.IBAccount, Nil) {
  case broker {
    IBBroker(accounts: accounts, ..) -> dict.get(accounts, id)
    BinanceBroker(..) -> Error(Nil)
  }
}

/// WRITE: IB's recomputed account back under this key.
pub fn put_ib_account(
  broker: Broker,
  id: AccountId,
  account: iaccount.IBAccount,
) -> Broker {
  case broker {
    IBBroker(instruments: instruments, accounts: accounts) ->
      IBBroker(instruments, dict.insert(accounts, id, account))
    binance -> binance
  }
}
