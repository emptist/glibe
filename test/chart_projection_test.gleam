//// Behaviour RED/GREEN tests for `src/view/chart_projection.gleam` (22-15 UI-A).
//// Implements `.planning/phases/22-top-down-rebuild/22-15-PLAN.md` §4.

import bar_stream_chart
import gleam/time/timestamp
import glibe/action.{type Action, Buy, Hold, Sell, Watch}
import glibe/databar.{type DataBar, DataBar}
import view/chart_projection

fn base_databar() -> DataBar {
  DataBar(
    idx: 42,
    timestamp: timestamp.from_unix_seconds(1_700_000_000),
    open: 10.5,
    high: 12.0,
    low: 9.5,
    close: 11.25,
    volume: 1234,
    action: Buy,
    sma_tiny: 999.0,
    sma_small: 77.0,
    sma_medium: 11.0,
    sma_large: 66.0,
    sma_huge: 55.0,
    bb_m: 888.0,
    bb_u3: 13.5,
    bb_l3: 8.5,
    bb_u2: 14.0,
    bb_u1: 14.5,
    bb_l1: 7.5,
    bb_l2: 7.0,
    sigma_n: 20,
    sigma_mean: 11.0,
    sigma_m2: 4.0,
    rsv: 61.0,
    k: 55.0,
    d: 52.5,
    j: 60.0,
    m: 51.0,
    kdj_h: 12.0,
    kdj_h_idx: 40,
    kdj_l: 9.0,
    kdj_l_idx: 38,
    yin_leaf_cma: 10.75,
    yang_leaf_cma: 11.5,
  )
}

pub fn databar_to_chart_bar_maps_fifteen_fields_and_ignores_non_chart_fields_test() {
  let expected =
    bar_stream_chart.Bar(
      idx: 42,
      open: 10.5,
      high: 12.0,
      low: 9.5,
      close: 11.25,
      volume: 1234,
      sma_medium: 11.0,
      yin_leaf_cma: 10.75,
      yang_leaf_cma: 11.5,
      k: 55.0,
      d: 52.5,
      j: 60.0,
      bb_u3: 13.5,
      bb_l3: 8.5,
      signal: bar_stream_chart.SignalBuy,
    )
  assert chart_projection.databar_to_chart_bar(base_databar()) == expected
}

fn check_action_signal(
  action: Action,
  expected: bar_stream_chart.Signal,
) -> Nil {
  let convert: fn(DataBar) -> bar_stream_chart.Bar =
    chart_projection.databar_to_chart_bar
  assert convert(DataBar(..base_databar(), action: action)).signal == expected
  Nil
}

pub fn databar_to_chart_bar_maps_all_four_actions_test() {
  check_action_signal(Buy, bar_stream_chart.SignalBuy)
  check_action_signal(Hold, bar_stream_chart.SignalHold)
  check_action_signal(Sell, bar_stream_chart.SignalSell)
  check_action_signal(Watch, bar_stream_chart.SignalWatch)
  Nil
}
