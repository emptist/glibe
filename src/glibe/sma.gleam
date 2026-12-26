//// The moving averages — the five SMA series and the O(1) recurrence they run.
////
//// WHY IT IS ONE MODULE (glib `sma.gleam` owns exactly the same thing: the
//// series' FIELDS and the recurrence): frozen glib has `sma.gleam` as a
//// separate file, and NAMING.md 1.19 / 1.20 (one class, one module) plus R50
//// (one module, one ownership relation) put the five series' fields here,
//// with the recurrence they share.
////
//// WHAT IT LOOKS LIKE NOW (owner 2026-12-25, verbatim): *"参数设计应该使用完整
//// type records，不应该拆成数字，如果为了抽象出一种方法而搞数字游戏，那不如不要
//// 抽象"*. The abstraction has TWO users — the five SMA series and KDJ's M — so
//// it stays; what goes is the number game. The recurrence used to be
//// `sma_value(arriving, previous_mean, held, leaving, window)` — FIVE bare
//// numbers — so every caller had to take the bar apart to feed it, and the
//// bar was put back together by the caller too. Now the recurrence takes the
//// records themselves and hands back the FINISHED bar.
////
//// glib's shape, with the carrier changed (list → dict, the previous bar
//// handed in — owner 2026-12-11, R94 §1.1):
////   glib `sma.gleam:60`  `sma(working, databar_list, size, raw_of, mean_of,
////                          set_mean) -> DataBar`   ← the recurrence
////   glib `sma.gleam:94`  `sma_series(working, databar_list, settings, name)`
////                                                     ← one series, wired up
//// glib's name→field TRANSLATION (`sma_of` / `set_sma_of` / `size_of`) is NOT
//// copied: owner 2026-12-12, verbatim: *"我不可能说 sma_of, set_sma_of 这种烂名字"*
//// ⇒ the series' field and window are spelled out HERE, in the one place that
//// uses them.

import gleam/dict.{type Dict}
import gleam/int
import gleam/option.{type Option, None, Some}
import glibe/config.{
  type IndicatorNumbers, type SmaSeries, SmaHuge, SmaLarge, SmaMedium, SmaSmall,
  SmaTiny,
}
import glibe/databar.{type DataBar, DataBar}

/// ONE series — the moving average of the closes, written onto THAT series'
/// field (glib `sma.gleam:94`, the translation spelled out instead of hidden
/// behind `sma_of` / `set_sma_of` / `size_of`).
///
///   `working_databar`  — the bar being worked;
///   `archived_databar` — the PREVIOUS bar, carrying that series' mean;
///   `databar_dict`     — the settled bars, keyed by idx: the bar that LEAVES
///                        the window is further back than the previous bar;
///   `settings`         — the indicator numbers, whole: this series' window;
///   `series`           — WHICH series this is (`config.sma_for_bbm` names it).
pub fn sma_series(
  working_databar: DataBar,
  archived_databar: Option(DataBar),
  databar_dict: Dict(Int, DataBar),
  settings: IndicatorNumbers,
  series: SmaSeries,
) -> DataBar {
  let mean_of = fn(databar: DataBar) -> Float {
    case series {
      SmaTiny -> databar.sma_tiny
      SmaSmall -> databar.sma_small
      SmaMedium -> databar.sma_medium
      SmaLarge -> databar.sma_large
      SmaHuge -> databar.sma_huge
    }
  }
  let set_mean = fn(databar: DataBar, value: Float) -> DataBar {
    case series {
      SmaTiny -> DataBar(..databar, sma_tiny: value)
      SmaSmall -> DataBar(..databar, sma_small: value)
      SmaMedium -> DataBar(..databar, sma_medium: value)
      SmaLarge -> DataBar(..databar, sma_large: value)
      SmaHuge -> DataBar(..databar, sma_huge: value)
    }
  }
  let window = case series {
    SmaTiny -> settings.sma_tiny_window_size
    SmaSmall -> settings.sma_small_window_size
    SmaMedium -> settings.sma_medium_window_size
    SmaLarge -> settings.sma_large_window_size
    SmaHuge -> settings.sma_huge_window_size
  }
  sma(
    working_databar,
    archived_databar,
    databar_dict,
    window,
    fn(databar) { databar.close },
    mean_of,
    set_mean,
  )
}

/// THE RECURRENCE — glib `sma.gleam:60-67`, with the carrier changed: the
/// settled bars are a `Dict` keyed by idx (not a list), and the previous bar is
/// HANDED IN (owner 2026-12-11, R94 §1.1).
///
/// The mean is the O(1) sliding one: add the arriving value, subtract the one
/// that left the window — never the mean of an array (UC-64). Three branches,
/// and the numbers do not move when the carriers change:
///   no previous bar  → the arriving value IS the mean;
///   warm-up          → (held * previous_mean + arriving) / (held + 1);
///   full window      → (window * previous_mean + arriving - leaving) / window.
///
///   `raw_of`    — reads the value to average off a bar (the close for the
///                 five series, K for KDJ's M);
///   `mean_of`   — reads the carried mean off a settled bar;
///   `set_mean`  — writes the new mean onto the bar in hand.
pub fn sma(
  working_databar: DataBar,
  archived_databar: Option(DataBar),
  databar_dict: Dict(Int, DataBar),
  window: Int,
  raw_of: fn(DataBar) -> Float,
  mean_of: fn(DataBar) -> Float,
  set_mean: fn(DataBar, Float) -> DataBar,
) -> DataBar {
  let arriving = raw_of(working_databar)
  // The previous bar comes in as an ARGUMENT (owner 2026-12-09, R94 §1.1): it
  // is the bar the archive step HELD, and it carries the mean this bar
  // continues from. The dict lookup stays as the fallback, so a broken
  // invariant shows up as a wrong mean, not a crash (core §7).
  let previous_mean = case archived_databar {
    Some(previous) -> Some(mean_of(previous))
    None ->
      case dict.get(databar_dict, working_databar.idx - 1) {
        Ok(previous) -> Some(mean_of(previous))
        Error(_) -> None
      }
  }
  // Owner 2026-12-13: the number of settled bars is the working bar's own
  // ordinal (`working_databar.idx`) — the ordinal is continuous from 0, so it
  // IS the count. A `dict.size(..)` CALL would be O(n) where this is O(1), and
  // it would make the caller compute a number the module can derive itself.
  let held = working_databar.idx
  // The bar LEAVING the window is read from the dict: it is further back than
  // the previous bar, and the window's own definition needs it (R93 §3.1.1
  // class B — R94 §2: "not a defect").
  let leaving = case dict.get(databar_dict, working_databar.idx - window) {
    Ok(old) -> Some(raw_of(old))
    Error(_) -> None
  }
  let value = case previous_mean {
    // Nothing settled: the mean is this bar's own value.
    None -> arriving
    Some(previous) ->
      case held >= window {
        // Fewer settled than the span: divide by the bars held, no leaving.
        False -> {
          let divisor = int.to_float(held)
          { divisor *. previous +. arriving } /. { divisor +. 1.0 }
        }
        // Full window: add arriving, subtract the bar that left.
        True -> {
          let divisor = int.to_float(window)
          let leaving_value = case leaving {
            Some(value) -> value
            None -> previous
          }
          { divisor *. previous +. arriving -. leaving_value } /. divisor
        }
      }
  }
  set_mean(working_databar, value)
}
