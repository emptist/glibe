//// S12 call-site probes: compile real pipe shapes and candidate call sites against glibe types.

import gleam/dict
import glibe/api/sourcebar.{type SourceBar}
import glibe/api/symbol.{type Symbol}
import glibe/broker.{type Broker, BinanceBroker}
import glibe/config.{SmaTiny}
import glibe/databar.{type DataBar}
import glibe/desk.{type Desk}
import glibe/id.{type BrokerId}
import glibe/timeframe.{type Timeframe}
import probe_ingest_b
import probe_kdj_extrema
import probe_settings
import probe_sma_a
import probe_sma_b
import probe_steps

pub fn inner_pipe_callsite(
  timeframe: Timeframe,
  slices: probe_settings.IntervalSlices,
) -> Timeframe {
  timeframe
  |> probe_steps.sma_step(slices.sma_tiny)
  |> probe_steps.sma_step(slices.sma_small)
  |> probe_steps.sma_step(slices.sma_medium)
  |> probe_steps.sma_step(slices.sma_large)
  |> probe_steps.sma_step(slices.sma_huge)
  |> probe_steps.bb_step(slices.bollinger)
  |> probe_steps.kdj_step(slices.kdj)
  |> probe_steps.leaves_step(slices.branch)
  |> probe_steps.branches_step(slices.branch)
  |> strategy_pipe_step
}

fn strategy_pipe_step(timeframe: Timeframe) -> Timeframe {
  // stand-in for 1-arg `|> apply_manual_strategy` after partially applied steps
  timeframe
}

pub fn sma_a_callsite(timeframe: Timeframe) -> DataBar {
  probe_sma_a.sma(
    timeframe,
    probe_sma_a.SmaRule(
      window_size: 7,
      raw_of: fn(b) { b.close },
      mean_of: fn(b) { b.sma_tiny },
      set_mean: fn(b, v) { databar.DataBar(..b, sma_tiny: v) },
    ),
  )
}

pub fn sma_b_callsite(timeframe: Timeframe) -> DataBar {
  probe_sma_b.sma_series(
    timeframe,
    probe_settings.SmaWindowSettings(series: SmaTiny, window_size: 7),
  )
}

pub fn kdj_callsite(timeframe: Timeframe) -> DataBar {
  probe_kdj_extrema.kdj_stream(
    timeframe,
    probe_settings.KdjSettings(
      kdj_window_size: 7,
      kdj_k_period: 3,
      kdj_m_period: 10,
    ),
  )
}

pub fn ingest_b_callsite(
  desk: Desk,
  broker_id: BrokerId,
  symbol: Symbol,
  sourcebar: SourceBar,
) -> Result(Desk, probe_ingest_b.IngestError) {
  let seed: Broker =
    BinanceBroker(instruments: dict.new(), accounts: dict.new())
  probe_ingest_b.ingest_sourcebar(
    desk,
    probe_ingest_b.IngestRequest(
      broker_id: broker_id,
      symbol: symbol,
      missing_broker: seed,
      sourcebar: sourcebar,
    ),
  )
}
