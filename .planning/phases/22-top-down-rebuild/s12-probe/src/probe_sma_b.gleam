//// S12 SMA candidate B: pure Float recurrence on a named record (no fn params),
//// field written by the owning module (sma writes sma_*; kdj writes m itself).

import gleam/option.{type Option}
import glibe/databar.{type DataBar}
import glibe/timeframe.{type Timeframe}
import probe_settings.{type SmaWindowSettings}

pub type SmaMeanInput {
  SmaMeanInput(
    window_size: Int,
    held: Int,
    previous_mean: Option(Float),
    arriving: Float,
    leaving: Option(Float),
  )
}

pub fn sma_mean(input: SmaMeanInput) -> Float {
  todo as "probe sma_mean"
}

pub fn sma_series(
  timeframe: Timeframe,
  settings: SmaWindowSettings,
) -> DataBar {
  todo as "probe sma_series"
}
/// Shape helper proving kdj can compute its own `m` without passing any setter fn.
