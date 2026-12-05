//// RED tests for the process-state container. Implements
//// `.planning/phases/15-state-dict/15-01-PLAN.md` Task 1 step ④.
////
//// These pin what the four functions promise before their bodies exist:
////   - `empty` holds no entry;
////   - `neutral` is the all-zero 13-slot state (mixed Int/Float shape);
////   - `read` misses an unseeded key but returns the exact state written;
////   - `write` replaces one key's state without disturbing another's.
////
//// The shape tests bind values to explicit types: if the tuple or key set
//// drifts, the compiler rejects this file (R42 07:39).

import gleam/dict
import gleam/list
import glibe/indicator_state.{
  type IndicatorKey, type IndicatorState, type StateDict,
}

/// The container is empty before anything is seeded.
pub fn empty_has_no_entries_test() {
  assert dict.size(indicator_state.empty()) == 0
}

/// read on an empty dict misses every key — including one that exists in the
/// closed set (a key's existence in the type is not entry existence in the dict).
pub fn read_misses_unseeded_key_test() {
  assert indicator_state.read(
      indicator_state.empty(),
      indicator_state.IndicatorKeyKdj,
    )
    == Error(Nil)
}

/// neutral is all-zero, with the correct mixed type at each slot: five Float
/// means, sigma (Int, Float, Float), two Int idx, three Float K/D/M.
pub fn neutral_is_all_zero_test() {
  let state: IndicatorState = indicator_state.neutral()
  assert state == #(0.0, 0.0, 0.0, 0.0, 0.0, 0, 0.0, 0.0, 0, 0, 0.0, 0.0, 0.0)
}

/// write then read returns the exact state, byte for byte.
pub fn write_then_read_roundtrip_test() {
  let state: IndicatorState = #(
    1.0,
    2.0,
    3.0,
    4.0,
    5.0,
    6,
    7.0,
    8.0,
    9,
    10,
    11.0,
    12.0,
    13.0,
  )
  let dict: StateDict =
    indicator_state.write(
      indicator_state.empty(),
      indicator_state.IndicatorKeyBollinger,
      state,
    )
  assert indicator_state.read(dict, indicator_state.IndicatorKeyBollinger)
    == Ok(state)
}

/// Two keys coexist in the ONE dict; writing the second does not overwrite the
/// first. This is the "one entry per indicator" promise of R92.
pub fn two_indicators_coexist_test() {
  let kdj: IndicatorState = #(
    0.0,
    0.0,
    0.0,
    0.0,
    0.0,
    0,
    0.0,
    0.0,
    42,
    43,
    50.0,
    50.0,
    50.0,
  )
  let sma: IndicatorState = #(
    1.5,
    2.5,
    3.5,
    4.5,
    5.5,
    0,
    0.0,
    0.0,
    0,
    0,
    0.0,
    0.0,
    0.0,
  )
  let dict: StateDict =
    indicator_state.empty()
    |> indicator_state.write(indicator_state.IndicatorKeyKdj, kdj)
    |> indicator_state.write(indicator_state.IndicatorKeySmaTiny, sma)
  assert dict.size(dict) == 2
  assert indicator_state.read(dict, indicator_state.IndicatorKeyKdj) == Ok(kdj)
  assert indicator_state.read(dict, indicator_state.IndicatorKeySmaTiny)
    == Ok(sma)
}

/// Re-writing one key replaces its value and leaves the dict size unchanged.
pub fn write_replaces_existing_key_test() {
  let first: IndicatorState = indicator_state.neutral()
  let second: IndicatorState = #(
    9.0,
    0.0,
    0.0,
    0.0,
    0.0,
    0,
    0.0,
    0.0,
    0,
    0,
    0.0,
    0.0,
    0.0,
  )
  let dict: StateDict =
    indicator_state.empty()
    |> indicator_state.write(indicator_state.IndicatorKeyKdj, first)
    |> indicator_state.write(indicator_state.IndicatorKeyKdj, second)
  assert dict.size(dict) == 1
  assert indicator_state.read(dict, indicator_state.IndicatorKeyKdj)
    == Ok(second)
}

/// Every closed-set key is usable — binding the full set pins exhaustiveness.
pub fn all_keys_usable_test() {
  let keys: List(IndicatorKey) = [
    indicator_state.IndicatorKeySmaTiny,
    indicator_state.IndicatorKeySmaSmall,
    indicator_state.IndicatorKeySmaMedium,
    indicator_state.IndicatorKeySmaLarge,
    indicator_state.IndicatorKeySmaHuge,
    indicator_state.IndicatorKeyBollinger,
    indicator_state.IndicatorKeyKdj,
  ]
  let dict: StateDict =
    list.fold(keys, indicator_state.empty(), fn(acc, key) {
      indicator_state.write(acc, key, indicator_state.neutral())
    })
  assert dict.size(dict) == 7
}
