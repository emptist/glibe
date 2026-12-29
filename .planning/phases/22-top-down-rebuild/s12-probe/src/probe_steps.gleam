//// S12 probe: inner pipe steps as `fn(Timeframe, Slice) -> Timeframe`, partially applied.

import glibe/timeframe.{type Timeframe}
import probe_settings.{
  type BollingerSettings, type BranchSettings, type KdjSettings,
  type SmaWindowSettings,
}

pub fn sma_step(
  timeframe: Timeframe,
  settings: SmaWindowSettings,
) -> Timeframe {
  todo as "probe"
}

pub fn bb_step(timeframe: Timeframe, settings: BollingerSettings) -> Timeframe {
  todo as "probe"
}

pub fn kdj_step(timeframe: Timeframe, settings: KdjSettings) -> Timeframe {
  todo as "probe"
}

pub fn leaves_step(
  timeframe: Timeframe,
  settings: BranchSettings,
) -> Timeframe {
  todo as "probe"
}

pub fn branches_step(
  timeframe: Timeframe,
  settings: BranchSettings,
) -> Timeframe {
  todo as "probe"
}
