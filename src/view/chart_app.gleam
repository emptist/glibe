//// Plushie MVU shell for the live candlestick chart window.
//// Implements `.planning/phases/22-top-down-rebuild/22-15-PLAN.md` (module UI-C)
//// and `docs/DESIGN-2027-01-01-overall-architecture.md` §2/§5 (R116.6 UI = Plushie
//// + `bar_stream_chart`).
////
//// BEAM / ELIXIR MEANING OF `app` HERE (R117, owner 2027-01-01 15:04 law):
//// `app` is read strictly in the BEAM/Elixir sense, never as a SwiftUI `App`.
//// Three distinct layers:
////   1. OTP `application` is a code/supervision loading unit (`otp_app` in hex
////      manifests, `.app` resource file). Nothing in this file is an OTP
////      `.app` loader or a global container.
////   2. Plushie `app.App(model, msg)` (`plushie/app.gleam:77`) is an opaque
////      descriptor value of MVU callbacks. `plushie.start(app, opts)`
////      (`plushie.gleam:182`) launches one descriptor under an OTP
////      `RestForOne` supervisor as an independent `Instance(model)` with its
////      own Bridge, Runtime actor, and renderer child process.
////   3. Concurrency follows `try_plushie` (`try_plushie.gleam:4-5,769`): each
////      instrument/interval view that must run independently gets its OWN
////      instance via its own `plushie.start` call (as in multi-instance
////      concurrent actors), NOT one SwiftUI-style process-wide `App` scene
////      holding global UI state.
////
//// OWNERSHIP (R50 / R81): owns the chart window's local view model and the
//// three MVU callbacks `update` / `view` plus the application descriptor.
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
////
//// LIVE FEED SEAM (22-16, L5 <- L6 boundary, R117 / R33): a running Plushie
//// window's `Model` is owned by its `Runtime` actor and changes ONLY inside
//// `update`. External producers holding `plushie.Instance(Model)` (one
//// `plushie.start` per instrument/interval view, R117) inject one archived
//// domain `DataBar` with the official public API
//// `plushie.dispatch_event(instance, databar_feed_event(bar))`. The event is
//// a Plushie `Stream(StreamEvent(tag, value: Dynamic))` (`event.gleam:49,310`)
//// carrying the bar as an Erlang ETF `BitArray` wrapped by stdlib
//// `dynamic.bit_array` (the same zero-codec `term_to_binary` / `binary_to_term`
//// BIFs as `sourcebar_export.gleam:58-64` — no JSON codec, no unchecked
//// `Dynamic` cast external, no timer, no poll, no system clock). The private
//// stream tag and `decode.run(value, decode.bit_array)` check keep unrelated
//// or non-`BitArray` payloads away from `binary_to_term`.
////
//// R19 status: 22-15 bodies GREEN (`bddcf63`); 22-16 live-feed seam in Step B.

import bar_stream_chart
import gleam/int
import gleam/io
import glibe/api/interval.{type Interval, IntervalOneMinute}
import glibe/databar.{type DataBar}
import plushie
import plushie/app
import plushie/command
import plushie/event.{type Event, Click, EventTarget, Widget}
import plushie/node.{type Node}
import plushie/ui
import plushie/widget/window
import view/chart_projection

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
  Model(
    chart: bar_stream_chart.empty(
      bar_stream_chart.Geometry(width: 1280.0, height: 860.0),
      bar_stream_chart.PriceScaleLinear,
    ),
    viewport: bar_stream_chart.default_viewport(0),
    interval: interval,
  )
}

/// Push one newly arrived `data_bar` into the chart's incremental state
/// (`bar_stream_chart.push`). Preserves `model.viewport` and `model.interval`
/// so a user's zoom/pan position is never overwritten by incoming bars.
/// Called by the L6 data pump / wiring boundary with the newest `DataBar`.
///
/// Library note: `bar_stream_chart` sets its internal `count` to `bar.idx + 1`
/// (`bar_stream_chart.gleam:393`, *"the bar carries its own position"*), so
/// `len` mirrors the last bar's `idx + 1` and expects contiguous `idx` from 0;
/// accumulated per-bar history lives in `candle_shapes` (one prepend per bar).
///
/// CONTIGUOUS `idx` GUARD (22-16): `bar_stream_chart.push` prepends shapes and
/// overwrites `count` unconditionally (it never deduplicates), so this
/// boundary pushes ONLY when `data_bar.idx == bar_stream_chart.len(model.chart)`
/// (empty chart expects first bar `idx == 0`). A duplicate (`idx < len`) or a
/// gap/out-of-order bar (`idx > len`) returns `model` unchanged. Ordering and
/// gap backfill belong to the L6 pump, never to this UI shell.
pub fn databar_pushed(model: Model, data_bar: DataBar) -> Model {
  Model(
    ..model,
    chart: bar_stream_chart.push(
      model.chart,
      chart_projection.databar_to_chart_bar(data_bar),
    ),
  )
}

/// Handle Plushie toolbar clicks: `"chart_zoom_in"`, `"chart_zoom_out"`,
/// `"chart_pan_left"`, `"chart_pan_right"` delegate to `bar_stream_chart`
/// `zoom_step` / `pan_step` over the current chart length (`len` is O(1)).
/// Also handles the live-feed event produced by `databar_feed_event(..)`:
/// `Stream(StreamEvent(tag:, value:))` with the private feed tag decodes the
/// ETF `BitArray` via `decode.bit_array` and calls `databar_pushed(..)`.
/// Any other button, stream tag, non-`BitArray` payload or non-click event
/// leaves `model` unchanged and returns `command.none()`.
pub fn update(model: Model, event: Event) -> #(Model, command.Command(Event)) {
  case event {
    Widget(Click(target: EventTarget(id: button_id, ..))) ->
      case button_id {
        "chart_zoom_in" -> #(
          Model(
            ..model,
            viewport: bar_stream_chart.zoom_step(
              model.viewport,
              bar_stream_chart.len(model.chart),
              bar_stream_chart.ZoomIn,
            ),
          ),
          command.none(),
        )
        "chart_zoom_out" -> #(
          Model(
            ..model,
            viewport: bar_stream_chart.zoom_step(
              model.viewport,
              bar_stream_chart.len(model.chart),
              bar_stream_chart.ZoomOut,
            ),
          ),
          command.none(),
        )
        "chart_pan_left" -> #(
          Model(
            ..model,
            viewport: bar_stream_chart.pan_step(
              model.viewport,
              bar_stream_chart.len(model.chart),
              bar_stream_chart.PanLeft,
            ),
          ),
          command.none(),
        )
        "chart_pan_right" -> #(
          Model(
            ..model,
            viewport: bar_stream_chart.pan_step(
              model.viewport,
              bar_stream_chart.len(model.chart),
              bar_stream_chart.PanRight,
            ),
          ),
          command.none(),
        )
        _ -> #(model, command.none())
      }
    _ -> #(model, command.none())
  }
}

/// Pure view projection (`Model -> List(Node)`, Plushie 0.6.0 contract):
/// one `ui.window("glibe_chart", ...)` containing a column with the four
/// zoom/pan buttons (ids matching `update(..)`) and a state text line.
/// Pure function of `model` (R35); no wall-clock read (R30).
pub fn view(model: Model) -> List(Node) {
  let bar_count_text = int.to_string(bar_stream_chart.len(model.chart))
  let title_text =
    "glibe " <> interval.to_string(model.interval) <> " bars=" <> bar_count_text
  let state_text =
    "interval="
    <> interval.to_string(model.interval)
    <> " first_visible="
    <> int.to_string(model.viewport.first_visible)
    <> " visible_count="
    <> int.to_string(model.viewport.visible_count)

  [
    ui.window("glibe_chart", [window.Title(title_text)], [
      ui.column("chart_toolbar_column", [], [
        ui.button_("chart_zoom_in", "Zoom in"),
        ui.button_("chart_zoom_out", "Zoom out"),
        ui.button_("chart_pan_left", "Pan left"),
        ui.button_("chart_pan_right", "Pan right"),
        ui.text_("chart_state_text", state_text),
      ]),
    ]),
  ]
}

/// Build the Plushie `Event` that feeds one newly archived domain `data_bar`
/// into a running chart window's `Runtime` loop. External producers call
/// `plushie.dispatch_event(instance, databar_feed_event(bar))` on the specific
/// `Instance(Model)` started for this instrument/interval (multi-instance
/// isolation, R117). The bar travels as an Erlang ETF `BitArray` inside
/// `Stream(StreamEvent(tag:, value: dynamic.bit_array(..)))` under a private
/// stream tag; no JSON codec and no system clock are involved.
pub fn databar_feed_event(data_bar: DataBar) -> Event {
  todo as "22-16 chart_app.databar_feed_event ETF BitArray Stream event; RED next"
}

/// Bundle `initial_model`, `update` and `view` into a Plushie `App` descriptor
/// value (`plushie/app.simple`) for a window displaying `interval`. This is a
/// plain immutable value: pass it to `plushie.start` to create an independent
/// supervised instance (call `plushie.start` per independent instrument /
/// interval instance for concurrent windows, per R117 / `try_plushie`).
pub fn chart_plushie_app(interval: Interval) -> app.App(Model, Event) {
  app.simple(fn() { #(initial_model(interval), command.none()) }, update, view)
}

/// Entry point for `gleam run -m view/chart_app`: launches ONE default
/// 1-minute chart window instance via `plushie.start` (under its own OTP
/// supervisor) and blocks until it closes; on start failure prints the
/// Plushie error description to stderr without panicking. Requires the
/// precompiled renderer fetched by `gleam run -m plushie/download` (no Rust).
pub fn main() -> Nil {
  case
    plushie.start(
      chart_plushie_app(IntervalOneMinute),
      plushie.default_start_opts(),
    )
  {
    Ok(instance) -> plushie.wait(instance)
    Error(start_error) ->
      io.println_error(plushie.start_error_to_string(start_error))
  }
}
