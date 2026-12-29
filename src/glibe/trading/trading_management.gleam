//// Trading management under `Broker >>> Account` (owner L6375 verbatim:
//// *"the Account managing system must find its place in Broker >>> Account,
//// so Account module"*; owner L5966: strategy itself does NOT include
//// *"trading management"*). Implements task 22-04 of
//// `.planning/phases/22-top-down-rebuild/22-00-MASTER-PLAN.md`.
////
//// OWNERSHIP & BOUNDARIES:
//// - Account state lives on `Broker` (`Broker.accounts` per provider,
////   `broker.get_binance_account` / `put_binance_account` / `get_ib_account` /
////   `put_ib_account`), NOT on `Timeframe` (S3/S4/S7) and never as a generic
////   cross-provider `Account` value (R85: `BinanceAccount` ≠ `IBAccount`).
//// - Strategy produces `Action` (analysis phase, written on the bar, R39);
////   `desk` watches and decides cross-interval conflicts (owner L7182 *"Neither
////   signal nor action is perfect, desk watches and decides"* and L7536 *"the desk
////   will decide what to do"*). This module receives the entry and applies it to
////   `Broker` as a pure value transform (R33: LIVE pure domain transforms, no
////   actor / clock / socket here).
//// - ONE entry type for BOTH automatic and manual paths (master plan 22-10):
////   `AccountEntryStrategy` for a decided `Action`, `AccountEntryManual` for a
////   manual price command that MUST pass `price_filter.check(..)` first
////   (owner L2739-2740 *"其实就是先拦住"*). Only `PriceCheckSilent` reaches the
////   account part; `PriceCheckVoiceConfirmation` stops before the account
////   (account value in `broker` unchanged). Post-confirmation execution price
////   is NOT handled here (owner Q64 parked, `glib/docs/QUESTIONS.md:20`).
//// - Type name `AccountEntry` and function name `account_entry_applied` are
////   named from owner's "Account managing system" + "trading management"
////   vocabulary (R102: field/param names reuse type vocabulary); they are NOT
////   claimed as owner verbatim English identifiers. No `Order`/`Fill`/`Execution`
////   types (master plan §3.2).
////
//// KNOWN SKELETON GAP FOR CHECKPOINT B (do NOT hide with a fake body):
//// `BinanceAccount` and `IBAccount` are currently 0-field records, and owner's
//// quantity rule (`glib/docs/RULINGS.md:2718` *"现价购买现价出售数量和价格，则通过glib
//// 计算完成，例如现价购买 spy 半仓，系统会自行计算"*) needs account balance/position
//// fields plus position proportion on the request to compute share quantity.
//// `AccountEntryStrategy` therefore carries ONLY `account_id` + `action` for now;
//// adding balance/position fields (R32: added when their real consumer exists)
//// and quantity proportion are decided with the owner at Checkpoint B / in 22-05
//// contract before 22-10 fills the `Buy`/`Sell` account bodies.
////
//// READS: `Broker.accounts` (via `broker` getters); `Action`; `PriceCheckRequest`.
//// WRITES: updated provider `Account` inside `Broker.accounts` (via `broker`
//// putters); manual path leaves them untouched when price filter stops it.
////
//// R19 / GDLTDD status: SKELETON ONLY — `account_entry_applied` is `todo` until
//// 22-10 RED.

import glibe/action.{type Action}
import glibe/broker.{type Broker}
import glibe/id.{type AccountId}
import glibe/trading/price_filter.{type PriceCheckRequest}

/// One entry into account trading management, shared by the automatic and manual
/// paths. Both variants carry `account_id` (the key in `Broker.accounts`, R37) and
/// keep `action` / `request` as whole types (R107).
pub type AccountEntry {
  /// Automatic path: an `Action` decided for `account_id` (after desk's judgement).
  AccountEntryStrategy(account_id: AccountId, action: Action)
  /// Manual path: a manual price command for `account_id`, price-filtered first.
  AccountEntryManual(account_id: AccountId, request: PriceCheckRequest)
}

/// Apply one `AccountEntry` to `broker` as a pure `Broker -> Broker` update.
///
/// Spec to be pinned by 22-10 RED:
/// - `AccountEntryManual` runs `price_filter.check(request, ...)` FIRST; when it
///   returns `PriceCheckVoiceConfirmation` the account under `account_id` is NOT
///   touched (returned `broker` equals input `broker`). Only `PriceCheckSilent`
///   proceeds to the manual account step (post-confirmation fill price is Q64-parked).
/// - `AccountEntryStrategy` applies the decided `Action` at `account_id`:
///   `Hold` / `Watch` change no position; `Buy` / `Sell` execute through the
///   owning provider account on `Broker` once its balance/position fields and
///   quantity proportion contract (see module `////` gap note) are settled.
/// - `account_id` is looked up in `broker` ONLY here in the account layer — never
///   a `Timeframe` field or a `databar_dict` lookup.
pub fn account_entry_applied(broker: Broker, entry: AccountEntry) -> Broker {
  todo as "22-04 account_entry_applied skeleton; RED in 22-10 after Checkpoint B"
}
