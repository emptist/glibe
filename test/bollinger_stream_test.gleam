//// Behavior tests for Welford's O(1) σ recurrence. Implements
//// `.planning/BRIEF.md`. These pin `sigma_add(..)` / `sigma_remove(..)` directly —
//// before them the operators were covered only through `sigma_stream(..)`
//// (TEST-AUDIT 2026-11-27).

import glibe/bollinger

pub fn sigma_add_then_remove_returns_to_original_state_test() {
  let #(sigma_n_1, sigma_mean_1, sigma_m2_1) =
    bollinger.sigma_add(0, 0.0, 0.0, 10.0)
  assert sigma_n_1 == 1
  assert sigma_mean_1 == 10.0
  assert sigma_m2_1 == 0.0

  let #(sigma_n_0, _sigma_mean_at_empty, sigma_m2_0) =
    bollinger.sigma_remove(sigma_n_1, sigma_mean_1, sigma_m2_1, 10.0)
  assert sigma_n_0 == 0
  assert sigma_m2_0 == 0.0
  // At n=0 the mean is not consumed: sigma_stream returns sigma 0.0 for an
  // empty window. What must hold is that adding a fresh observation from this
  // empty state starts a new mean correctly (Gleam Float /0 yields 0, core §3).
  let #(sigma_n_2, sigma_mean_2, sigma_m2_2) =
    bollinger.sigma_add(sigma_n_0, 0.0, sigma_m2_0, 4.0)
  assert sigma_n_2 == 1
  assert sigma_mean_2 == 4.0
  assert sigma_m2_2 == 0.0
}

pub fn sigma_add_matches_naive_mean_test() {
  let #(sigma_n_1, sigma_mean_1, sigma_m2_1) =
    bollinger.sigma_add(0, 0.0, 0.0, 2.0)
  let #(sigma_n_2, sigma_mean_2, sigma_m2_2) =
    bollinger.sigma_add(sigma_n_1, sigma_mean_1, sigma_m2_1, 4.0)
  let #(sigma_n_3, sigma_mean_3, sigma_m2_3) =
    bollinger.sigma_add(sigma_n_2, sigma_mean_2, sigma_m2_2, 6.0)

  assert sigma_n_3 == 3
  assert sigma_mean_3 == 4.0
  // Σ(x - mean)² = (2-4)² + (4-4)² + (6-4)² = 8.0
  assert sigma_m2_3 == 8.0
}
