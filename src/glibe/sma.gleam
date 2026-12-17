//// The ONE pure moving-average computation, shared by the five SMA series and
//// by KDJ's M.
////
//// **WHAT THIS MODULE IS NOW (owner 2026-12-12)**: a single pure function,
//// `sma_value(..)`, over plain numbers — no `DataBar`, no `Dict`, no `Timeframe`.
//// It does not import `gleam/dict` and does not import `glibe/databar`.
////
//// **WHAT IT WAS, AND WHY IT IS GONE**:
////
//// This module used to own the NAME→field translation through three accessors
//// — `sma_of` / `set_sma_of` / `size_of` — copied from frozen glib
//// `sma.gleam:6-7` (*"`sma_of` / `set_sma_of` / `size_of` are the only three
//// places a name becomes a field"*). **That is glib's comment, not owner's
//// words** (owner 2026-12-12: *"应该不是我说的，我不可能说 sma_of, set_sma_of
//// 这种烂名字"*), and it does not survive here:
////   - `sma_of` and `size_of` each had ONE production caller, and both served
////     the same single need — the Bollinger centre line. Owner 2026-12-12:
////     *"其实不就是 config里面用enum设置了bbm用什么吗？… 需要那么横跨多个module
////     各种imports然后得到一个就在鼻子底下的数值？"* The translation is now
////     spelled out **in the step that uses it** (`timeframe.calc_bb(..)`), reading
////     `working_databar.sma_xxx` and `settings.sma_xxx_window_size` directly.
////   - `set_sma_of` had ZERO production callers: the five `calc_sma_*` steps
////     write the NAMED fields directly (`DataBar(..bar, sma_tiny: value)`),
////     which is what R88 asks for.
////
//// **WHY THE MODULE SURVIVES**: the recurrence is shared — the five SMA
//// series and KDJ's M run the same add-arriving / subtract-leaving mean.
//// One pure function, several callers, no duplication.
////
//// R50 (one module, one ownership relation): it owns the RECURRENCE, nothing
//// else. It reads no record and writes no record — the caller does both.
////
//// R19 status (2026-11-23, updated 2026-12-12): one body — `sma_value(..)`.
//// The three accessors and the two stream wrappers are gone; the black-box
//// chain (`sma_stream` / `sma_series`) was retired on 2026-12-11 because
//// production had no caller for it (R96).
////
//// THE TESTS WERE PROVEN TO BITE (owner 2026-11-23: *"GDLTDD 是非常有效的，
//// 能限制 AI 的缺陷"*). `test/sma_test.gleam` was written AFTER the bodies —
//// a GDLTDD slip — so it was proven by MUTATION instead: four deliberate
//// defects were injected one at a time and each was caught.
////   1. `sma_of` reading `SmaSmall` as `sma_medium`   → 5 failures
////   2. `set_sma_of` writing `SmaLarge` onto `sma_tiny` → 5 failures
////   3. `size_of` reading `SmaMedium`'s window as Small → 3 failures
////   4. `sma_of` degraded to "always reads sma_tiny"    → 5 failures
//// Baseline with no defect: 102 passed / 1 failure (the pre-existing Phase 03
//// `app_shape_test.from_event` todo). Every mutation run cleared `build/dev`
//// first — an incremental build served a stale binary once and nearly made a
//// mutation look like a false pass.
////
//// OWNER 2026-12-13 — **NO `dict.size(..)` CALL IS NEEDED**: the number of settled
//// bars is `working_databar.idx` (the ordinal is continuous from 0), and
//// the previous bar's ordinal is `archived_databar.idx`. `dict.size(..)` would
//// be O(n) where the idx is O(1), and it would make the caller compute a
//// number the module can derive itself. So `sma_value(..)` takes the count it
//// needs AS A NUMBER — the caller reads it off the bar it already has.
//// **WHY THE MODULE SURVIVES**: the recurrence is shared — the five SMA
//// series and KDJ's M run the same add-arriving / subtract-leaving mean.
//// One pure function, several callers, no duplication.
////
//// R50 (one module, one ownership relation): it owns the RECURRENCE, nothing
//// else. It reads no record and writes no record — the caller does both.
////
//// R19 status (2026-11-23, updated 2026-12-12): one body — `sma_value(..)`.
//// The three accessors and the two stream wrappers are gone; the black-box
//// chain (`sma_stream` / `sma_series`) was retired on 2026-12-11 because
//// production had no caller for it (R96).
////
//// THE TESTS WERE PROVEN TO BITE (owner 2026-11-23: *"GDLTDD 是非常有效的，
//// 能限制 AI 的缺陷"*). `test/sma_test.gleam` was written AFTER the bodies —
//// a GDLTDD slip — so it was proven by MUTATION instead: four deliberate
//// defects were injected one at a time and each was caught.
////   1. `sma_of` reading `SmaSmall` as `sma_medium`   → 5 failures
////   2. `set_sma_of` writing `SmaLarge` onto `sma_tiny` → 5 failures
////   3. `size_of` reading `SmaMedium`'s window as Small → 3 failures
////   4. `sma_of` degraded to "always reads sma_tiny"    → 5 failures
//// Baseline with no defect: 102 passed / 1 failure (the pre-existing Phase 03
//// `app_shape_test.from_event` todo). Every mutation run cleared `build/dev`
//// first — an incremental build served a stale binary once and nearly made a
//// mutation look like a false pass.
////
//// OWNER 2026-12-13 — **NO `dict.size(..)` CALL IS NEEDED**: the number of settled
//// bars is `working_databar.idx` (the ordinal is continuous from 0), and the
//// previous bar's ordinal is `archived_databar.idx`. `dict.size(..)` would be
//// O(n) where the idx is O(1), and it would make the caller compute a number
//// the module can derive itself. So `sma_value(..)` takes the count it needs AS
//// A NUMBER — the caller reads it off the bar it already has.

import gleam/int
import gleam/option.{type Option, None, Some}

/// THE PURE MOVING-AVERAGE STEP — the one recurrence every moving average in
/// the engine runs (the five SMA series, and KDJ's M).
///
///   `arriving`       — the value entering the window (a close, or K);
///   `previous_mean`  — the previous bar's carried mean, `None` when there is
///                       no previous bar;
///   `held`           — how many bars are ALREADY held. The caller reads it
///                       off `working_databar.idx` (the ordinal is continuous
///                       from 0), so no `dict.size(..)` is needed anywhere;
///   `leaving`        — the value dropping out of a full window, `None` during
///                       warm-up (and when the leaving bar is missing);
///   `window`         — the window size in bars.
///
/// Three branches, and the numbers do not move when the carriers change:
///   no previous bar  → the arriving value IS the mean;
///   warm-up          → (held * previous_mean + arriving) / (held + 1);
///   full window      → (window * previous_mean + arriving - leaving) / window.
pub fn sma_value(
  arriving: Float,
  previous_mean: Option(Float),
  held: Int,
  leaving: Option(Float),
  window: Int,
) -> Float {
  case previous_mean {
    // Nothing settled: the mean is this bar's own close.
    None -> arriving
    Some(prev) ->
      case held >= window {
        // Fewer settled than the span: divide by databars held, no leaving.
        False -> {
          let divisor = int.to_float(held)
          { divisor *. prev +. arriving } /. { divisor +. 1.0 }
        }
        // Full window: add arriving, subtract the bar that left. `sma_stream`
        // falls back to the previous mean when the leaving bar is missing.
        True -> {
          let divisor = int.to_float(window)
          let leaving_value = case leaving {
            Some(value) -> value
            None -> prev
          }
          { divisor *. prev +. arriving -. leaving_value } /. divisor
        }
      }
  }
}
