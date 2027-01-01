//// Pure conversion from domain `DataBar` to the drawing input of
//// `bar_stream_chart`. Implements `.planning/phases/22-top-down-rebuild/22-15-PLAN.md`
//// (module UI-A) and `docs/DESIGN-2027-01-01-overall-architecture.md` §2/§5.
////
//// OWNERSHIP (R50 / R80): this module owns only the mapping from one domain
//// `DataBar` to `bar_stream_chart.Bar`. It owns no state, no chart instance,
//// no viewport, and no widget tree. Incremental `bar_stream_chart.push` is
//// called by `view/chart_app.databar_pushed(..)` (no forwarding wrapper here).
////
//// READS: the 15 fields of `data_bar` named in `databar_to_chart_bar(..)`'s `///`.
//// WRITES: one `bar_stream_chart.Bar` value returned to its caller. Touches no
//// `Desk`, no `dict`, no IO, no system clock. Pure domain (`src/glibe/`) never
//// imports this module (R116.6 one-way UI boundary).
////
//// R19 status: `databar_to_chart_bar(..)` and private `action_to_signal(..)`
//// bodies filled in 22-15 (Step B `926a049`, RED `d8b85b7`).

import bar_stream_chart
import glibe/action.{type Action, Buy, Hold, Sell, Watch}
import glibe/databar.{type DataBar}

/// Convert one domain `DataBar` into `bar_stream_chart.Bar`:
/// the 14 identically named fields (`idx`, `open`, `high`, `low`, `close`,
/// `volume`, `sma_medium`, `yin_leaf_cma`, `yang_leaf_cma`, `k`, `d`, `j`,
/// `bb_u3`, `bb_l3`) are copied verbatim; `action` becomes `signal` through
/// the four-state mapping `Buy -> SignalBuy`, `Hold -> SignalHold`,
/// `Sell -> SignalSell`, `Watch -> SignalWatch`. Other `DataBar` fields
/// (`sma_tiny`, `bb_m`, etc.) are not read by the chart and are not used.
pub fn databar_to_chart_bar(data_bar: DataBar) -> bar_stream_chart.Bar {
  bar_stream_chart.Bar(
    idx: data_bar.idx,
    open: data_bar.open,
    high: data_bar.high,
    low: data_bar.low,
    close: data_bar.close,
    volume: data_bar.volume,
    sma_medium: data_bar.sma_medium,
    yin_leaf_cma: data_bar.yin_leaf_cma,
    yang_leaf_cma: data_bar.yang_leaf_cma,
    k: data_bar.k,
    d: data_bar.d,
    j: data_bar.j,
    bb_u3: data_bar.bb_u3,
    bb_l3: data_bar.bb_l3,
    signal: action_to_signal(data_bar.action),
  )
}

/// Project a domain `Action` (closed four-state set, R112) onto the chart's
/// `bar_stream_chart.Signal` marker. The chart's extra `SignalCall` /
/// `SignalPut` option signals are never produced by domain `Action`.
fn action_to_signal(action: Action) -> bar_stream_chart.Signal {
  case action {
    Buy -> bar_stream_chart.SignalBuy
    Hold -> bar_stream_chart.SignalHold
    Sell -> bar_stream_chart.SignalSell
    Watch -> bar_stream_chart.SignalWatch
  }
}
