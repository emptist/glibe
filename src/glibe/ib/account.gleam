//// IB's OWN account type. Implements `.planning/phases/16-top-down-structure/16-02-PLAN.md`.
////
//// WORK OF THIS MODULE: hold the `IBAccount` type definition — R85 owner
//// verbatim *"各经纪商账户的类型定义应该在她自己的文件里面"*. It is a DIFFERENT
//// type from `binance/account.BinanceAccount`: R85 *"难道BinanceAccount…和
//// IBAccount…两个账户可以通用？？？？"* → no common/generic Account value.
////
//// IDENTITY: `AccountId` is the key in `Broker.accounts`, held by the broker;
//// this value does not know its own key (R37). IB's account is owned by IB's
//// broker variant. An account has no level below it (R37).
////
//// FIELDS: none yet (R26/R32). No field ⇒ no read/write here; the constructor
//// IS the birth (R64), no `new`/`create` (R49). IB-specific facts (net
//// liquidation, buying power, margin) are added when a real consumer appears.
////
//// READS / WRITES (R47): nothing reads a field yet. Its holder is the `Broker`
//// variant `IBBroker`, whose accounts Dict is read/written by `broker.gleam` (R50).

/// IB's own account value. Identity is the broker-held key, never a field (R37).
pub type IBAccount {
  IBAccount
}
