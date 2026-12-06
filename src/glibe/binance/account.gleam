//// Binance's OWN account type. Implements `.planning/phases/16-top-down-structure/16-02-PLAN.md`.
////
//// WORK OF THIS MODULE: hold the `BinanceAccount` type definition — R85 owner
//// verbatim *"各经纪商账户的类型定义应该在她自己的文件里面"* (each provider's
//// account type defined in that provider's own file). It is NOT a variant of a
//// generic `Account` type (R85 *"难道…两个账户可以通用？？？？"*).
////
//// IDENTITY: `AccountId` is the key in `Broker.accounts`, held by the broker;
//// this value does not know its own key (R37). `BinanceAccount` is owned by
//// Binance's broker variant. Being an account, it has no level below it (R37).
////
//// FIELDS: none yet. R26/R32 — a field is added only when its real consumer
//// appears, one at a time; owner 2026-10-31 struck invented provisional fields
//// (*"based on this to invent fields is not expected behaviour … keep things
//// clean"*). No field ⇒ no read/write inside this module; the constructor IS
//// the birth (R64), no `new`/`create` (R49). Diagnostics / balance / margin
//// belong here when a real consumer needs them, not before.
////
//// READS / WRITES (R47): nothing reads a field of this value yet. Its holder
//// is the `Broker` variant `BinanceBroker`, whose accounts Dict is read/written
//// by `broker.gleam` (R50 — the function goes with the Dict it acts on).

/// Binance's own account value. Its identity (`AccountId`) is a key held by
/// the broker, never a field here (R37). No fields until a real consumer exists (R26).
pub type BinanceAccount {
  BinanceAccount
}
