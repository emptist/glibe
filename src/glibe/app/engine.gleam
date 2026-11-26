//// The ONE App's native MVU callbacks — implements
//// `.planning/phases/08-gui-rewrite/08-01-PLAN.md` Task 2.
////
//// Official shape (app-lifecycle §1.3, §1.4; app.simple in plushie/app):
//// `init() -> #(model, Command(Event))`, `update(model, Event) -> #(model,
//// Command(Event))`, `view(model) -> List(Node)`. `Event` is used directly as
//// the message — there is NO closed `Msg`, no `from_event`, no wire identity
//// encoding. One App owns the model; `view` returns several `ui.window` nodes
//// that all share it.
////
//// The bodies are filled in 08-02 (input: `command.stream` → Stream branch)
//// and 08-03 (view + interaction). This file only pins the three signatures.
////
//// READS: `DashboardModel` (model.gleam) and plushie `Event`/`Node`/`Command`.
//// WRITES: `DashboardModel` — `init` builds it, `update` recomputes it,
//// `view` only reads it. No intermediate process, no publish channel (R58).

import bar_stream_chart
import gleam/dict
import gleam/option
import plushie/command.{type Command, Stream, none as cmd_none}
import plushie/event.{type Event, Stream as EventStream, StreamEvent}
import plushie/node.{type Node}
import plushie/prop/length
import plushie/ui
import plushie/widget/canvas
import plushie/widget/window

import gleam/dynamic.{type Dynamic}
import gleam/list
import gleam/order
import gleam/result
import gleam/string
import glibe/api/interval
import glibe/api/symbol
import glibe/app/chart_view
import glibe/app/model.{
  type BarArrived, type ChartKey, type ChartState, type DashboardModel, ChartKey,
  ChartState, DashboardModel, stream_tag,
}
import glibe/broker
import glibe/config
import glibe/databar.{type DataBar}
import glibe/desk
import glibe/id
import glibe/instrument
import glibe/live_feed
import glibe/timeframe
import glibe/trading/signal.{type Signal}

/// On the BEAM a `Dynamic` IS the term — the stdlib's own private `cast` is the
/// erlang identity BIF. The stream payload is a typed `BarArrived` (no parser,
/// no codec, core §0). This is the INPUT side of the one boundary.
@external(erlang, "gleam_stdlib", "identity")
fn from_dynamic(value: Dynamic) -> BarArrived

/// The one identity this app charts, bound at the composition root (same as
/// the old main: binance / BTCUSDT / 1m). `app.simple.init` takes no argument,
/// so the root's binding is expressed here as the app's fixed key.
fn the_key() -> ChartKey {
  ChartKey(
    broker_id: id.string_to_broker_id("binance"),
    symbol: symbol.string_to_symbol("BTCUSDT"),
    interval: interval.IntervalOneMinute,
  )
}

/// Build the one initial model and the input command: the official
/// `command.stream` is the sole input boundary. The initial chart is empty and
/// its state lives in the model, not in a widget (native MVU).
pub fn init() -> #(DashboardModel, Command(Event)) {
  let key = the_key()
  let state =
    ChartState(
      spec: bar_stream_chart.empty(
        bar_stream_chart.Geometry(width: 800.0, height: 600.0),
        bar_stream_chart.PriceScaleLinear,
      ),
      candle_pv: [],
      overlay_pv: [],
      volume_pv: [],
      kdj_pv: [],
      viewport: bar_stream_chart.default_viewport(0),
      mouse: option.None,
      dragging: False,
      drag_last_x: 0.0,
    )
  let model =
    DashboardModel(
      desk: desk.Desk(dict.new()),
      charts: dict.insert(dict.new(), key, state),
    )
  #(model, Stream(work: live_feed.stream(key), tag: stream_tag))
}

/// Handle one framework Event by recomputing the model. `Event` is the message
/// itself. Stream events carry arriving bars (08-02); widget/key/window events
/// change chart viewport/mouse (08-03). Non-matching events leave the model.
pub fn update(
  model: DashboardModel,
  event: Event,
) -> #(DashboardModel, Command(Event)) {
  case event {
    EventStream(StreamEvent(tag:, value:)) if tag == stream_tag -> {
      let arrived = from_dynamic(value)
      case ingest(model.desk, arrived) {
        Error(Nil) -> #(model, command_none())
        Ok(#(desk_value, bar)) -> {
          let pushed = push_bar(model.charts, arrived.key, bar)
          #(DashboardModel(desk: desk_value, charts: pushed), command_none())
        }
      }
    }
    // 08-03 fills the interaction branches; until then every other event is a
    // no-op that preserves the model (no bar lost, no effect invented).
    _ -> #(model, command_none())
  }
}

fn command_none() -> Command(Event) {
  cmd_none()
}

/// The pure domain ingest: route by identity keys, run sourcebar_gate →
/// processing → archive, write the Desk back through each owner's own pair,
/// and return the ONE archived bar. This is the retained domain logic (R33,
/// pure Desk → Desk); it reads no chart and holds no capability (R58).
fn ingest(
  desk_value: desk.Desk,
  arrived: BarArrived,
) -> Result(#(desk.Desk, DataBar), Nil) {
  let key = arrived.key
  let broker_value = desk.broker_at(desk_value, key.broker_id)
  let instrument_value = broker.instrument_at(broker_value, key.symbol)
  let timeframe_value = instrument.timeframe_at(instrument_value, key.interval)
  use settings <- result.try(
    result.map_error(config.for_interval_default(key.interval), fn(_) { Nil }),
  )
  use gated <- result.try(
    result.map_error(
      timeframe.sourcebar_gate(timeframe_value, arrived.sourcebar),
      fn(_) { Nil },
    ),
  )
  let processed = timeframe.databar_processing(gated, settings)
  case list.first(processed.databar_list) {
    Error(_) -> Error(Nil)
    Ok(bar) -> {
      let new_instrument =
        instrument.put_timeframe(instrument_value, key.interval, processed)
      let new_broker =
        broker.put_instrument(broker_value, key.symbol, new_instrument)
      let new_desk = desk.put_broker(desk_value, key.broker_id, new_broker)
      Ok(#(new_desk, bar))
    }
  }
}

/// Push the one archived bar into that chart's carried state: the package
/// generates exactly this bar's shapes and O(1) bounds; we translate only those
/// now and prepend. No accumulated list is walked (push-time translation).
fn push_bar(
  charts: dict.Dict(ChartKey, ChartState),
  key: ChartKey,
  bar: DataBar,
) -> dict.Dict(ChartKey, ChartState) {
  case dict.get(charts, key) {
    Error(Nil) -> charts
    Ok(state) -> {
      let #(spec, generated) =
        bar_stream_chart.push_generating(state.spec, to_chart_bar(bar))
      dict.insert(
        charts,
        key,
        ChartState(
          ..state,
          spec: spec,
          candle_pv: [chart_view.translate(generated.candle), ..state.candle_pv],
          overlay_pv: list.append(
            list.map(generated.overlays, chart_view.translate),
            state.overlay_pv,
          ),
          volume_pv: [chart_view.translate(generated.volume), ..state.volume_pv],
          kdj_pv: list.append(
            list.map(generated.kdj, chart_view.translate),
            state.kdj_pv,
          ),
        ),
      )
    }
  }
}

/// DataBar → package Bar: all measurement fields one-for-one; the 3-value
/// domain signal maps to the package's signal set (no signal → Hold).
fn to_chart_bar(bar: DataBar) -> bar_stream_chart.Bar {
  bar_stream_chart.Bar(
    idx: bar.idx,
    open: bar.open,
    high: bar.high,
    low: bar.low,
    close: bar.close,
    volume: bar.volume,
    sma_medium: bar.sma_medium,
    yin_leaf_cma: bar.yin_leaf_cma,
    yang_leaf_cma: bar.yang_leaf_cma,
    k: bar.k,
    d: bar.d,
    j: bar.j,
    bb_u3: bar.bb_u3,
    bb_l3: bar.bb_l3,
    signal: to_chart_signal(bar.signal),
  )
}

fn to_chart_signal(signal: Signal) -> bar_stream_chart.Signal {
  case signal {
    signal.SignalBuy -> bar_stream_chart.SignalBuy
    signal.SignalSell -> bar_stream_chart.SignalSell
    signal.SignalNoSignal -> bar_stream_chart.SignalHold
  }
}

/// Project the model into a list of top-level windows, one per chart. O(1)
/// assembly: it reads already-translated PropValue layers from the model and
/// never walks an accumulated shapes list. Filled in 08-03.
pub fn view(model: DashboardModel) -> List(Node) {
  dict.keys(model.charts)
  |> list.sort(by_key_label)
  |> list.map(fn(key) {
    let assert Ok(state) = dict.get(model.charts, key)
    window_for(key, state)
  })
}

/// A stable, readable window id from the chart's identity — a plain id, not a
/// `dashboard#` composite (the discarded scoped route). `EventTarget.window_id`
/// uses this same id to scope interaction events (08-03).
fn window_id(key: ChartKey) -> String {
  id.broker_id_to_string(key.broker_id)
  <> "-"
  <> symbol.to_string(key.symbol)
  <> "-"
  <> interval.to_string(key.interval)
}

fn by_key_label(a: ChartKey, b: ChartKey) -> order.Order {
  string.compare(window_id(a), window_id(b))
}

/// One window per chart, all reading the SAME model (official multi-window:
/// no separate window-manager state). O(1) assembly: the four data layers are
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
