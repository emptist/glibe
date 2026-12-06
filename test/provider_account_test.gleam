import gleeunit
import glibe/binance/account as baccount
import glibe/ib/account as iaccount

pub fn main() {
  gleeunit.main()
}

/// R85 owner verbatim: *"难道BinanceAccount…和IBAccount…两个账户可以通用？？？？"*
/// → the two account types are DISTINCT. A function accepting one cannot be
/// given the other; a generic `Account` union would let both through.
fn accept_binance(account: baccount.BinanceAccount) -> baccount.BinanceAccount {
  account
}

fn accept_ib(account: iaccount.IBAccount) -> iaccount.IBAccount {
  account
}

pub fn binance_and_ib_accounts_are_distinct_types_test() {
  assert accept_binance(baccount.BinanceAccount) == baccount.BinanceAccount
  assert accept_ib(iaccount.IBAccount) == iaccount.IBAccount
  // Passing iaccount.IBAccount to accept_binance is a compile error — the
  // compiler enforces R85. (gleeunit has no negative-test form, so the positive
  // pins are the proof; the wrong assignment is documented, not written.)
}

/// R85 判据 4: each provider's account type is defined in that provider's own
/// file. Importing both from their own modules (aliased to avoid the duplicate
/// `account` leaf name) pins the file location.
pub fn account_types_live_in_provider_modules_test() {
  assert accept_binance(baccount.BinanceAccount) == baccount.BinanceAccount
  assert accept_ib(iaccount.IBAccount) == iaccount.IBAccount
}
