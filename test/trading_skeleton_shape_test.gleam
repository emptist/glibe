//// Shape tests for the 22-04 pure skeletons (`Action`, `price_filter`,
//// `trading_management`). Implements task 22-04 of
//// `.planning/phases/22-top-down-rebuild/22-00-MASTER-PLAN.md`.
////
//// SKELETON RULE: every test here either binds a function reference to an
//// explicitly annotated type or constructs values from the closed types and
//// matches them exhaustively. NO test calls a `todo` body — behavioural RED
//// arrives in 22-06 (`Action` codec + strategy) and 22-10 (price filter +
//// account entry) in test-only commits BEFORE their GREEN bodies.

import gleam/list
import glibe/action.{type Action, Buy, Hold, Sell, Watch}
import glibe/broker.{type Broker}
import glibe/id
import glibe/trading/price_filter.{type PriceCheckRequest, type PriceCheckResult}
import glibe/trading/trading_management.{type AccountEntry}

/// `action.to_string` and `action.from_string` keep the codec signatures pinned
/// to `Action` (not the legacy 3-state `Signal`); if either signature drifts
/// from the explicit annotation below, `gleam check` rejects this file.
pub fn action_codec_signature_shape_test() {
  let encoders: List(fn(Action) -> String) = [action.to_string]
  let decoders: List(fn(String) -> Result(Action, Nil)) = [action.from_string]
  assert list.length(encoders) == 1
  assert list.length(decoders) == 1
}

/// The four-value closed set `Action` (R112 S1): an exhaustive `case` with NO
/// `_` arm proves the set has exactly these four constructors and compiles.
pub fn action_closed_set_exhaustive_test() {
  let all_actions = [Buy, Hold, Sell, Watch]
  let rank = fn(action: Action) -> Int {
    case action {
      Buy -> 1
      Hold -> 2
      Sell -> 3
      Watch -> 4
    }
  }
  assert list.map(all_actions, rank) == [1, 2, 3, 4]
}

/// `price_filter` types and signatures: `check` takes one `PriceCheckRequest`
/// record (R107) and returns the two-outcome `PriceCheckResult` closed set.
pub fn price_filter_shape_test() {
  let checkers: List(fn(PriceCheckRequest) -> PriceCheckResult) = [
    price_filter.check,
  ]
  assert list.length(checkers) == 1
  assert price_filter.default_tolerance == 0.002

  let request =
    price_filter.PriceCheckRequest(
      side: price_filter.PriceSideBuy,
      price: 501.0,
      reference_cma: 500.0,
      tolerance: price_filter.default_tolerance,
    )
  let side_name = case request.side {
    price_filter.PriceSideBuy -> "buy"
    price_filter.PriceSideSell -> "sell"
  }
  assert side_name == "buy"
  assert request.price == 501.0
  assert request.reference_cma == 500.0

  let pass = price_filter.PriceCheckSilent
  let hold = price_filter.PriceCheckVoiceConfirmation
  let label = fn(result: PriceCheckResult) -> Int {
    case result {
      price_filter.PriceCheckSilent -> 1
      price_filter.PriceCheckVoiceConfirmation -> 2
    }
  }
  assert label(pass) == 1
  assert label(hold) == 2
}

/// `trading_management.AccountEntry` is the single entry type for both the
/// automatic and manual paths; `account_id` is readable on both variants, and
/// `account_entry_applied` is `fn(Broker, AccountEntry) -> Broker`.
pub fn account_entry_shape_test() {
  let entries: List(fn(Broker, AccountEntry) -> Broker) = [
    trading_management.account_entry_applied,
  ]
  assert list.length(entries) == 1

  let account_id: id.AccountId = id.string_to_account_id("acc-1")
  let strategy_entry =
    trading_management.AccountEntryStrategy(account_id:, action: Buy)
  let manual_entry =
    trading_management.AccountEntryManual(
      account_id:,
      request: price_filter.PriceCheckRequest(
        side: price_filter.PriceSideSell,
        price: 498.0,
        reference_cma: 500.0,
        tolerance: price_filter.default_tolerance,
      ),
    )
  assert strategy_entry.account_id == account_id
  assert manual_entry.account_id == account_id

  let kind = fn(entry: AccountEntry) -> Int {
    case entry {
      trading_management.AccountEntryStrategy(..) -> 1
      trading_management.AccountEntryManual(..) -> 2
    }
  }
  assert list.map([strategy_entry, manual_entry], kind) == [1, 2]
}
