//// S12 probe: per-step settings slices (owner `<**human:>` on databar_processing).

import glibe/config.{type SmaSeries}

pub type SmaWindowSettings {
  SmaWindowSettings(series: SmaSeries, window_size: Int)
}

pub type BollingerSettings {
  BollingerSettings(
    sma_for_bbm: SmaSeries,
    window_size: Int,
    bb_multiplier: Float,
  )
}

pub type KdjSettings {
  KdjSettings(kdj_window_size: Int, kdj_k_period: Int, kdj_m_period: Int)
}

pub type BranchSettings {
  BranchSettings(branch_exit_leaf_size: Int)
}

/// Stand-in for revised `config.IntervalSettings` (slices, never one big bag).
pub type IntervalSlices {
  IntervalSlices(
    sma_tiny: SmaWindowSettings,
    sma_small: SmaWindowSettings,
    sma_medium: SmaWindowSettings,
    sma_large: SmaWindowSettings,
    sma_huge: SmaWindowSettings,
    bollinger: BollingerSettings,
    kdj: KdjSettings,
    branch: BranchSettings,
  )
}
