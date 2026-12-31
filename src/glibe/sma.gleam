//// The moving averages — the five SMA series and the O(1) recurrence they run.
////
//// WHY IT IS ONE MODULE (glib `sma.gleam` owns the series' fields and the
//// recurrence they run): R50 (one module, one ownership relation) puts the
//// five series' fields here, with the recurrence they share.
////
//// SHAPE (contract `22-05-TIMEFRAME-CONTRACT.md` §5.2, plan `22-08-PLAN.md` §1.3):
//// the pure Float recurrence is ONE 1-record function `sma_mean` with zero
//// closure parameters, and each module reads and writes its OWN `DataBar`
//// fields (`sma_series` writes the five `sma_*` fields; `kdj` writes `m` from
//// `k`). No `raw_of` / `mean_of` / `set_mean` closures cross modules.

import gleam/dict.{type Dict}
import gleam/int
import gleam/option.{type Option, None, Some}
import glibe/config.{
  type SmaWindowSettings, MovingAverageHuge, MovingAverageLarge,
  MovingAverageMedium, MovingAverageSmall, MovingAverageTiny,
}
import glibe/databar.{type DataBar, DataBar}

/// The five inputs to one O(1) moving-average step, carried as ONE record
/// (R107). `held` is the working bar's own `idx` (continuous from 0, so it IS
/// the count of settled bars — no `dict.size(..)` O(n) walk). `previous_mean`
/// comes off `archived_databar` (`None` when there is no previous bar).
/// `leaving` is `Some` when the window's far-end bar is present in the dict.
pub type SmaMeanInput {
  SmaMeanInput(
    window_size: Int,
    held: Int,
    previous_mean: Option(Float),
    arriving: Float,
    leaving: Option(Float),
  )
}

/// The O(1) moving average of the closes for ONE series (`settings.series`),
/// written onto THAT series' `sma_*` field on the bar in hand.
///
///   `working_databar`  — the bar being worked;
///   `archived_databar` — the PREVIOUS bar held by the archive step (R110);
///   `databar_dict`     — settled bars by idx, read ONLY for the bar leaving
///                        the window (class B — further back than previous);
///   `settings`         — `SmaWindowSettings` slice (`series` + `window_size`).
///
/// WRITES: only `settings.series`' own `sma_*` field on `working_databar`.
pub fn sma_series(
  working_databar: DataBar,
  archived_databar: Option(DataBar),
  databar_dict: Dict(Int, DataBar),
  settings: SmaWindowSettings,
) -> DataBar {
  let window = settings.window_size
  let previous_mean = case archived_databar {
    Some(previous) ->
      Some(case settings.series {
        MovingAverageTiny -> previous.sma_tiny
        MovingAverageSmall -> previous.sma_small
        MovingAverageMedium -> previous.sma_medium
        MovingAverageLarge -> previous.sma_large
        MovingAverageHuge -> previous.sma_huge
      })
    None -> None
  }
  let leaving = case dict.get(databar_dict, working_databar.idx - window) {
    Ok(old) -> Some(old.close)
    Error(_) -> None
  }
  let value =
    sma_mean(SmaMeanInput(
      window_size: window,
      held: working_databar.idx,
      previous_mean: previous_mean,
      arriving: working_databar.close,
      leaving: leaving,
    ))
  case settings.series {
    MovingAverageTiny -> DataBar(..working_databar, sma_tiny: value)
    MovingAverageSmall -> DataBar(..working_databar, sma_small: value)
    MovingAverageMedium -> DataBar(..working_databar, sma_medium: value)
    MovingAverageLarge -> DataBar(..working_databar, sma_large: value)
    MovingAverageHuge -> DataBar(..working_databar, sma_huge: value)
  }
}

/// THE RECURRENCE — pure Float arithmetic over `SmaMeanInput`, no record
/// unpacking outside it and no closures. Three branches (unchanged formula):
///   `previous_mean` None → `arriving`;
///   `held < window_size` (warm-up) → `(held*prev + arriving)/(held + 1)`;
///   full window → `(window*prev + arriving - leaving)/window` (`leaving=None`
///   falls back to `previous`, identical to the old body).
/// READS: every field of `input`. WRITES: returns one `Float` mean.
pub fn sma_mean(input: SmaMeanInput) -> Float {
  case input.previous_mean {
    None -> input.arriving
    Some(previous) ->
      case input.held >= input.window_size {
        False -> {
          let divisor = int.to_float(input.held)
          { divisor *. previous +. input.arriving } /. { divisor +. 1.0 }
        }
        True -> {
          let divisor = int.to_float(input.window_size)
          let leaving_value = case input.leaving {
            Some(value) -> value
            None -> previous
          }
          { divisor *. previous +. input.arriving -. leaving_value } /. divisor
        }
      }
  }
}
