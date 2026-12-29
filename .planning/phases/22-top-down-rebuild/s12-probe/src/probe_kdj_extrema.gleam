//// S12 KdjExtrema record replacing the 4-tuple `#(Float, Int, Float, Int)` (R103/R107).

import gleam/dict.{type Dict}
import glibe/databar.{type DataBar}
import glibe/timeframe.{type Timeframe}
import probe_settings.{type KdjSettings}

pub type KdjExtrema {
  KdjExtrema(kdj_h: Float, kdj_h_idx: Int, kdj_l: Float, kdj_l_idx: Int)
}

/// Window range record so fold_window does not take 4 positional args (R107).
pub type KdjWindow {
  KdjWindow(databar_dict: Dict(Int, DataBar), start_idx: Int, end_idx: Int)
}

pub fn kdj_stream(timeframe: Timeframe, settings: KdjSettings) -> DataBar {
  todo as "probe kdj_stream"
}

pub fn rsv_extrema(timeframe: Timeframe, settings: KdjSettings) -> KdjExtrema {
  todo as "probe rsv_extrema"
}

pub fn batch_window(timeframe: Timeframe, settings: KdjSettings) -> KdjExtrema {
  todo as "probe batch_window"
}

pub fn fold_window(window: KdjWindow, extrema: KdjExtrema) -> KdjExtrema {
  todo as "probe fold_window"
}

pub fn fold_extrema(extrema: KdjExtrema, databar: DataBar) -> KdjExtrema {
  todo as "probe fold_extrema"
}
