//// Plushie MVU shell for the live candlestick chart window.
//// Implements `.planning/phases/22-top-down-rebuild/22-15-PLAN.md` (module UI-C)
//// and `docs/DESIGN-2027-01-01-overall-architecture.md` §2/§5 (R116.6 UI = Plushie
//// + `bar_stream_chart`).
////
//// BEAM / ELIXIR MEANING OF `app` HERE (R117, owner 2027-01-01 15:04 law):
//// `app` is read strictly in the BEAM/Elixir sense, never as a SwiftUI `App`.
//// Three distinct layers:
////   1. Elixir `Application` (R117.3) is an OTP behaviour (`use Application`
////      with `start/2` returning a root supervisor) declared via `mod:` in
////      `def application`, started/stopped once per node by the OTP application
////      controller with dependency ordering and env config. It is NOT a
////      multi-instance handle: a same-name OTP application has ONE lifecycle
////      per BEAM node. Nothing in this file is an Elixir `Application`.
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
//// three MVU callbacks `update` / `view` plus `chart_plushie_app` (the Plushie
//// `App` descriptor value).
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
//// LIVE FEED SEAM (22-16, L5 <- L6 boundary, R117 / R118 / R119): a running Plushie
//// window's `Model` is owned by its `Runtime` actor and changes ONLY inside
//// `update`. The model-to-view control trigger fires INSIDE
//// `timeframe.working_databar_archived(..)` via its `emit` closure parameter at
//// the quiescent archive instant (`archived_databar` holds the new complete
//// `DataBar`, `working_databar` is `None`, next `SourceBar` not yet arrived;
//// R118/R119, owner 2027-01-01). The `emit` closure is baked at the wiring site
//// (channel captured in closure, R58; `timeframe.gleam` imports no UI), reads
//// `emitted_timeframe.archived_databar` directly (no dict lookup, no `idx`-diff
//// polling, never waits on a `Desk` write-back), and injects that bar into the
//// target window's `plushie.Instance(Model)` (one `plushie.start` per
//// instrument/interval view, R117) with the official public API
//// `plushie.dispatch_event(instance, databar_feed_event(bar))`. The event is
//// a Plushie `Stream(StreamEvent(tag, value: Dynamic))` (`event.gleam:49,310`)
//// carrying the bar as an Erlang ETF `BitArray` wrapped by stdlib
//// `dynamic.bit_array` (the same zero-codec `term_to_binary` / `binary_to_term`
//// BIFs as `sourcebar_export.gleam:58-64` — no JSON codec, no unchecked
//// `Dynamic` cast external, no timer, no poll, no system clock). The private
//// stream tag, `decode.run(value, decode.bit_array)` check and Plushie runtime's
//// own `platform.try_call` guard (BEAM `try/catch`, the same guard Plushie uses
//// around user `update` callbacks) keep unrelated, non-`BitArray` or non-ETF
//// payloads from ever crashing the window `Runtime` actor.
////
//// R19 status: 22-15 bodies GREEN (`bddcf63`); 22-16 live-feed seam GREEN.

import bar_stream_chart
import gleam/dynamic
import gleam/dynamic/decode
import gleam/int
import gleam/io
import glibe/api/interval.{type Interval, IntervalOneMinute}
import glibe/databar.{type DataBar}
import plushie
import plushie/app
import plushie/command
import plushie/event.{
  type Event, Click, EventTarget, Stream, StreamEvent, Widget,
}
import plushie/node.{type Node}
import plushie/platform
import plushie/ui
import plushie/widget/window
import view/chart_projection

// Private stream tag for this window's domain-bar feed (never typed by callers:
// external producers construct the event with `databar_feed_event(..)`).
const chart_feed_stream_tag: String = "chart_feed"

// Erlang native term serialization BIFs — the exact two externals already used
// by `src/glibe/sourcebar_export.gleam:58-64` (R89 zero-codec term round-trip).
// `binary_to_term` is only called on `BitArray` values that (a) passed
// `decode.run(value, decode.bit_array)` and (b) arrived under this module's
// private `chart_feed_stream_tag`, which only `databar_feed_event` produces.
@external(erlang, "erlang", "term_to_binary")
fn term_to_binary(term: a) -> BitArray

@external(erlang, "erlang", "binary_to_term")
fn binary_to_term(bits: BitArray) -> DataBar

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
  case data_bar.idx == bar_stream_chart.len(model.chart) {
    True ->
      Model(
        ..model,
        chart: bar_stream_chart.push(
          model.chart,
          chart_projection.databar_to_chart_bar(data_bar),
        ),
      )
    False -> model
  }
}

/// Handle Plushie toolbar clicks: `"chart_zoom_in"`, `"chart_zoom_out"`,
/// `"chart_pan_left"`, `"chart_pan_right"` delegate to `bar_stream_chart`
/// `zoom_step` / `pan_step` over the current chart length (`len` is O(1)).
/// Also handles the live-feed event produced by `databar_feed_event(..)`:
/// `Stream(StreamEvent(tag:, value:))` with the private feed tag checks
/// `decode.bit_array` and unwraps ETF inside `platform.try_call` (on BEAM a
/// `String` is also a `BitArray`, so non-ETF bytes would make `binary_to_term`
/// raise `Badarg` without `try_call`; with it they are cleanly ignored).
/// Any other button, stream tag, invalid payload or non-click event leaves
/// `model` unchanged and returns `command.none()`.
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
    Stream(StreamEvent(tag: tag, value: value)) ->
      case tag == chart_feed_stream_tag {
        True ->
          case decode.run(value, decode.bit_array) {
            Ok(bits) ->
              case platform.try_call(fn() { binary_to_term(bits) }) {
                Ok(data_bar) -> #(
                  databar_pushed(model, data_bar),
                  command.none(),
                )
                Error(_) -> #(model, command.none())
              }
            Error(_) -> #(model, command.none())
          }
        False -> #(model, command.none())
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
/// into a running chart window's `Runtime` loop. The wiring-site `emit` closure
/// passed into `timeframe.working_databar_archived(..)` calls
/// `plushie.dispatch_event(instance, databar_feed_event(bar))` on the specific
/// `Instance(Model)` started for this instrument/interval (multi-instance
/// isolation, R117) ONLY when `working_databar_archived(..)` emits — i.e. at the
/// quiescent point where the new `archived_databar` is written and
/// `working_databar` is cleared to `None` (R118/R119), never on `None` or
/// rejected bars.
/// The bar travels as an Erlang ETF `BitArray` inside
/// `Stream(StreamEvent(tag:, value: dynamic.bit_array(..)))` under a private
/// stream tag; no JSON codec and no system clock are involved.
pub fn databar_feed_event(data_bar: DataBar) -> Event {
  Stream(StreamEvent(
    tag: chart_feed_stream_tag,
    value: dynamic.bit_array(term_to_binary(data_bar)),
  ))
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
