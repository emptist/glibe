//// Plushie MVU shell for the live candlestick chart window.
//// Implements `.planning/phases/22-top-down-rebuild/22-15-PLAN.md` (module UI-C)
//// and `docs/DESIGN-2027-01-01-overall-architecture.md` §2/§5 (R116.6 UI = Plushie
//// + `bar_stream_chart`).
////
//// OWNERSHIP (R50 / R81): owns the chart window's local view model and the
//// three MVU callbacks `update` / `view` plus the application constructor.
//// `Model` holds only UI-local state (`bar_stream_chart.Chart` incremental
//// shape state, `Viewport`, displayed `Interval`); it is NOT a copy or shadow
//// of the domain `Desk` (R33 / R116.5).
////
//// READS: `model` and incoming Plushie `Event`; `databar_pushed(..)` reads one
//// domain `DataBar` handed in by the caller. WRITES: returns updated `Model`
//// and/or `Command` values; no IO, no system clock, no domain mutation.
////
//// DETAIL BOUNDARY (R116.7): candle/overlay canvas shape translation from
//// `bar_stream_chart` `ChartShapes` into Plushie canvas `PropValue`s belongs
//// to the post-architecture detail GDLTDD phase. This shell renders the
//// window, toolbar (real zoom/pan controls wired to `bar_stream_chart`),
//// and state text; candle drawing is intentionally not half-baked here.

import bar_stream_chart
import glibe/api/interval.{type Interval}
import glibe/databar.{type DataBar}
import plushie/app
import plushie/command
import plushie/event.{type Event}
import plushie/node.{type Node}

/// Local view state of one chart window: the incrementally grown chart, the
/// visible bar window (`viewport`), and which `interval` this window shows.
pub type Model {
  Model(
    chart: bar_stream_chart.Chart,
    viewport: bar_stream_chart.Viewport,
    interval: Interval,
  )
}

/// Initial model for a window showing `interval`: empty linear-scale chart
/// (`Geometry(1280.0, 860.0)`), `bar_stream_chart.default_viewport(0)`, and
/// `interval` itself.
pub fn initial_model(interval: Interval) -> Model {
  todo as "22-15 chart_app.initial_model; RED next"
}

/// Push one newly arrived `data_bar` into the chart's incremental state
/// (`bar_stream_chart.push`). Preserves `model.viewport` and `model.interval`
/// so a user's zoom/pan position is never overwritten by incoming bars.
/// Called by the L6 data pump / wiring boundary with the newest `DataBar`.
pub fn databar_pushed(model: Model, data_bar: DataBar) -> Model {
  todo as "22-15 chart_app.databar_pushed; RED next"
}

/// Handle Plushie toolbar clicks: `"chart_zoom_in"`, `"chart_zoom_out"`,
/// `"chart_pan_left"`, `"chart_pan_right"` delegate to `bar_stream_chart`
/// `zoom_step` / `pan_step` over the current chart length (`len` is O(1)).
/// Any other widget interaction or non-click event leaves `model` unchanged.
pub fn update(model: Model, event: Event) -> #(Model, command.Command(Event)) {
  todo as "22-15 chart_app.update; RED next"
}

/// Pure view projection (`Model -> List(Node)`, Plushie 0.6.0 contract):
/// one `ui.window("glibe_chart", ...)` containing a column with the four
/// zoom/pan buttons (ids matching `update(..)`) and a state text line.
/// Pure function of `model` (R35); local wall-clock formatting belongs to
/// projection only if ever needed (R30), and none is used here.
pub fn view(model: Model) -> List(Node) {
  todo as "22-15 chart_app.view; RED next"
}

/// Bundle `initial_model`, `update` and `view` into a Plushie `app.simple`
/// application for a window displaying `interval`.
pub fn chart_application(interval: Interval) -> app.App(Model, Event) {
  todo as "22-15 chart_app.chart_application; RED next"
}

/// Entry point for `gleam run -m view/chart_app`: starts a default 1-minute
/// chart window and blocks until it closes; on start failure prints the
/// Plushie error description to stderr without panicking. Requires the
/// precompiled renderer fetched by `gleam run -m plushie/download` (no Rust).
pub fn main() -> Nil {
  todo as "22-15 chart_app.main; GREEN with chart_app bodies"
}
