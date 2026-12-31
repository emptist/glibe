//// Tests for 22-10 price filter check.

import glibe/trading/price_filter.{
  type PriceCheckResult, type PriceSide, PriceCheckRequest, PriceCheckSilent,
  PriceCheckVoiceConfirmation, PriceSideBuy, PriceSideSell,
}

fn run(
  side: PriceSide,
  price: Float,
  cma: Float,
  tol: Float,
) -> PriceCheckResult {
  price_filter.check(PriceCheckRequest(
    side: side,
    price: price,
    reference_cma: cma,
    tolerance: tol,
  ))
}

pub fn buy_at_cma_silent_test() {
  assert run(PriceSideBuy, 500.0, 500.0, price_filter.default_tolerance)
    == PriceCheckSilent
}

pub fn buy_below_cma_silent_test() {
  assert run(PriceSideBuy, 495.0, 500.0, price_filter.default_tolerance)
    == PriceCheckSilent
}

pub fn buy_upper_bound_exact_is_silent_test() {
  let upper = 500.0 *. { 1.0 +. price_filter.default_tolerance }
  assert run(PriceSideBuy, upper, 500.0, price_filter.default_tolerance)
    == PriceCheckSilent
  assert run(PriceSideBuy, 501.0, 500.0, price_filter.default_tolerance)
    == PriceCheckSilent
}

pub fn buy_just_above_upper_bound_voice_test() {
  let upper = 500.0 *. { 1.0 +. price_filter.default_tolerance }
  assert run(PriceSideBuy, upper +. 0.01, 500.0, price_filter.default_tolerance)
    == PriceCheckVoiceConfirmation
  assert run(PriceSideBuy, 502.0, 500.0, price_filter.default_tolerance)
    == PriceCheckVoiceConfirmation
}

pub fn sell_at_cma_and_lower_bound_silent_test() {
  let lower = 500.0 *. { 1.0 -. price_filter.default_tolerance }
  assert run(PriceSideSell, 500.0, 500.0, price_filter.default_tolerance)
    == PriceCheckSilent
  assert run(PriceSideSell, lower, 500.0, price_filter.default_tolerance)
    == PriceCheckSilent
  assert run(PriceSideSell, 505.0, 500.0, price_filter.default_tolerance)
    == PriceCheckSilent
}

pub fn sell_just_below_lower_bound_voice_test() {
  let lower = 500.0 *. { 1.0 -. price_filter.default_tolerance }
  assert run(
      PriceSideSell,
      lower -. 0.01,
      500.0,
      price_filter.default_tolerance,
    )
    == PriceCheckVoiceConfirmation
  assert run(PriceSideSell, 498.0, 500.0, price_filter.default_tolerance)
    == PriceCheckVoiceConfirmation
}

pub fn explicit_tolerance_field_is_used_test() {
  assert run(PriceSideBuy, 504.0, 500.0, 0.01) == PriceCheckSilent
  assert run(PriceSideBuy, 506.0, 500.0, 0.01) == PriceCheckVoiceConfirmation
  assert run(PriceSideBuy, 500.6, 500.0, 0.001) == PriceCheckVoiceConfirmation
  let lower_custom = 500.0 *. { 1.0 -. 0.01 }
  assert run(PriceSideSell, lower_custom, 500.0, 0.01) == PriceCheckSilent
  assert run(PriceSideSell, lower_custom -. 0.01, 500.0, 0.01)
    == PriceCheckVoiceConfirmation
}
