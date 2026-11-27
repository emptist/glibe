//// The state of the ONE App — implements
//// `.planning/phases/08-gui-rewrite/08-01-PLAN.md` Task 1.
////
//// Native MVU (official app-lifecycle §1.3, Elm architecture §1.1): the App's
//// `model` owns BOTH the domain `Desk` and every chart's visual state. `update`
//// writes them; `view` reads them. There is no widget state, no scoped
//// CustomWidget route, no publish mailbox — those were the discarded glibe GUI
//// layer (ISSUE §3: zero original value, rewritten from source).
////
//// STRICT MVU LAYERING (owner 2026-11-27): this module holds ONLY state TYPES.
//// There is not one `view` or `update` function here. All state transitions
//// live in `mutate.gleam`; all projection lives in `view.gleam`; the input wire
//// value lives in `input.gleam`. That separation is what lets the GUI layer be
//// deleted or swapped without touching this model or the domain `Desk`.
////
//// R50/R80: one ownership relation here — the App model owns `(Desk, Charts)`.
//// The Desk stays a pure `Desk → Desk` value (R33); this module does not reach
//// into it. A dashboard is a VIEW of the Desk (R20), never a level inside it.
////
//// READS: the domain identity types (`BrokerId`, `Symbol`, `Interval`) and
//// `desk.Desk`; the `bar_stream_chart.Chart`/`Viewport` and `plushie` PropValue
//// types. The four `*_pv` fields are CACHED view data (a `PropValue` list made
//// once at push time, read by `view` in O(1)) — they are state, not view code.
//// WRITES: `DashboardModel.desk` and `DashboardModel.charts`, only through
//// `mutate.gleam`. Each value's readers/writers are named on its `///` (R47).

import bar_stream_chart.{type Chart, type Viewport}
import gleam/dict.{type Dict}
import gleam/option.{type Option}
import glibe/api/interval.{type Interval}
import glibe/api/symbol.{type Symbol}
import glibe/desk.{type Desk}
import glibe/id.{type BrokerId}
import plushie/node.{type PropValue}

/// The identity of one chart: which broker spells which symbol at which
/// interval. A named record, not a string composite key (R23: the interval is
/// in the key, but the key itself is a type). Built from the domain identity
/// types directly — never from the discarded `wire.ChartIdentity`.
/// READ by `engine.update` to route an arriving bar and by `engine.view` to key
/// a window; WRITTEN nowhere (a value, not a state).
pub type ChartKey {
  ChartKey(broker_id: BrokerId, symbol: Symbol, interval: Interval)
}

/// All visual state of one chart, owned by the App model.
/// `spec` carries the O(1) bounds/count and generates each arriving bar's IR;
/// the four `*_pv` layers are translated to `PropValue` once at push time and
/// prepended (carried, never re-mapped in `view`). `viewport`/`mouse`/
/// `dragging`/`drag_last_x` are interaction state.
/// WRITTEN by `engine.update` (Stream + interaction branches); READ by
/// `engine.view`. Every layer is a typed list of renderer properties.
pub type ChartState {
  ChartState(
    spec: Chart,
    candle_pv: List(PropValue),
    overlay_pv: List(PropValue),
    volume_pv: List(PropValue),
    kdj_pv: List(PropValue),
    viewport: Viewport,
    mouse: Option(#(Float, Float)),
    dragging: Bool,
    drag_last_x: Float,
  )
}

/// The ONE App model. A dashboard is a VIEW of the `Desk` (R20); the charts live
/// beside it in the same model so `view` needs no widget-state round trip.
/// WRITTEN by `engine.update`; READ by `engine.view`. Exactly one value exists
/// per App (R50) — no `AppConfig` wrapper, no second model.
pub type DashboardModel {
  DashboardModel(desk: Desk, charts: Dict(ChartKey, ChartState))
}
