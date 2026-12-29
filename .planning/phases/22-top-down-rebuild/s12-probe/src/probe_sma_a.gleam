//// S12 SMA candidate A: wrap the 7 params (incl. 3 functions) into a rule record.

import glibe/databar.{type DataBar}
import glibe/timeframe.{type Timeframe}

pub type SmaRule {
  SmaRule(
    window_size: Int,
    raw_of: fn(DataBar) -> Float,
    mean_of: fn(DataBar) -> Float,
    set_mean: fn(DataBar, Float) -> DataBar,
  )
}

pub fn sma(timeframe: Timeframe, rule: SmaRule) -> DataBar {
  todo as "probe sma A"
}
