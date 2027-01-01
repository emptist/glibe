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

import bar_stream_chart
import glibe/action.{type Action}
import glibe/databar.{type DataBar}

/// Convert one domain `DataBar` into `bar_stream_chart.Bar`:
/// the 14 identically named fields (`idx`, `open`, `high`, `low`, `close`,
/// `volume`, `sma_medium`, `yin_leaf_cma`, `yang_leaf_cma`, `k`, `d`, `j`,
/// `bb_u3`, `bb_l3`) are copied verbatim; `action` becomes `signal` through
/// the four-state mapping `Buy -> SignalBuy`, `Hold -> SignalHold`,
/// `Sell -> SignalSell`, `Watch -> SignalWatch`. Other `DataBar` fields
/// (`sma_tiny`, `bb_m`, etc.) are not read by the chart and are not used.
pub fn databar_to_chart_bar(data_bar: DataBar) -> bar_stream_chart.Bar {
  todo as "22-15 chart_projection.databar_to_chart_bar; RED next"
}

/// Project a domain `Action` (closed four-state set, R112) onto the chart's
/// `bar_stream_chart.Signal` marker. The chart's extra `SignalCall` /
/// `SignalPut` option signals are never produced by domain `Action`.
fn action_to_signal(action: Action) -> bar_stream_chart.Signal {
  todo as "22-15 chart_projection.action_to_signal; GREEN with databar_to_chart_bar"
}
