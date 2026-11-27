//// The VIEW of the ONE App — implements 08-03, the projection half of native MVU.
////
//// STRICT MVU LAYERING (owner 2026-11-27): this module contains ONLY projection
//// code — model → `List(Node)`. It never writes the model and never touches the
//// Desk or the domain. All state transitions are in `mutate.gleam`; all state
//// TYPES are in `model.gleam`; the input wire value is in `input.gleam`.
////
//// Official multi-window shape (composition-patterns §1.4): `view` returns a
//// list of top-level `ui.window` nodes that all share the ONE model — no
//// separate window-manager state, no second App. Each chart's four data layers
//// are carried `PropValue` lists; `view` wraps each in one affine group and
//// computes only the package's constant-size axes/crosshair — O(1) assembly.
////
//// READS: `DashboardModel` / `ChartState` (model.gleam). WRITES: nothing.

import bar_stream_chart
import gleam/dict
import gleam/list
import gleam/order
import gleam/string
import glibe/api/interval
import glibe/api/symbol
import glibe/app/chart_view
import glibe/app/model.{type ChartKey, type ChartState, type DashboardModel}
import glibe/id
import plushie/node.{type Node}
import plushie/prop/length
import plushie/ui
import plushie/widget/canvas
import plushie/widget/window

/// Project the model into a list of top-level windows, one per chart, sorted by
/// a stable id. O(1): reads carried PropValue layers and never walks an
/// accumulated shapes list. Pure — the model is unchanged.
pub fn nodes(model: DashboardModel) -> List(Node) {
  dict.keys(model.charts)
  |> list.sort(by_key_label)
  |> list.map(fn(key) {
    let assert Ok(state) = dict.get(model.charts, key)
    window_for(key, state)
  })
}

/// A stable, readable window id from the chart's identity — a plain id, used by
/// both this view and `mutate`'s event scoping. No composite route.
pub fn window_id(key: ChartKey) -> String {
  id.broker_id_to_string(key.broker_id)
  <> "-"
  <> symbol.to_string(key.symbol)
  <> "-"
  <> interval.to_string(key.interval)
}

/// Find the chart a widget event targets, by its `window_id`. Returns `Error`
/// for an unknown window so `mutate` can ignore events aimed at no chart (R82).
pub fn key_of_window(
  charts: dict.Dict(ChartKey, ChartState),
  window_id: String,
) -> Result(ChartKey, Nil) {
  list.find(dict.keys(charts), fn(k) { window_id_of(k) == window_id })
}

fn window_id_of(key: ChartKey) -> String {
  window_id(key)
}

fn by_key_label(a: ChartKey, b: ChartKey) -> order.Order {
  string.compare(window_id(a), window_id(b))
}

/// One window per chart, all reading the SAME model. The four data layers are
/// carried PropValue lists, wrapped in one affine group each; only axes and
/// crosshair are computed from the package's constant-size frame.
fn window_for(key: ChartKey, state: ChartState) -> Node {
  let total = bar_stream_chart.len(state.spec)
  let frame =
    bar_stream_chart.frame(
      state.spec,
      bar_stream_chart.Viewport(
        first_visible: state.viewport.first_visible,
        visible_count: state.viewport.visible_count,
      ),
      state.mouse,
    )
  let layers = case total {
    0 -> dict.new()
    _ ->
      dict.from_list([
        #("axes", chart_view.translate_list(frame.axes)),
        #("candles", [
          chart_view.affine_group(state.candle_pv, frame.candles, "candles"),
        ]),
        #("overlays", [
          chart_view.affine_group(state.overlay_pv, frame.overlays, "overlays"),
        ]),
        #("volume", [
          chart_view.affine_group(state.volume_pv, frame.volume, "volume"),
        ]),
        #("kdj", [chart_view.affine_group(state.kdj_pv, frame.kdj, "kdj")]),
        #("crosshair", chart_view.translate_list(frame.crosshair)),
      ])
  }
  let canvas_node =
    ui.canvas(
      window_id(key) <> "-canvas",
      length.Fixed(800.0),
      length.Fixed(600.0),
      [
        canvas.Layers(layers),
        canvas.Interactive(True),
        canvas.OnMove(True),
        canvas.OnScroll(True),
      ],
    )
  ui.window(
    window_id(key),
    [
      window.Title(
        symbol.to_string(key.symbol) <> " " <> interval.to_string(key.interval),
      ),
    ],
    [canvas_node],
  )
}
