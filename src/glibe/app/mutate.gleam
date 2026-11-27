//// The UPDATE of the ONE App — implements 08-02 (stream) + 08-03 (interaction).
////
//// STRICT MVU LAYERING (owner 2026-11-27): this module is the ONLY writer of
//// `DashboardModel`. Every state transition — an arriving bar ingested into
//// the Desk and one chart, and every pointer/key/wheel interaction — lives
//// here. It contains NO view code (no `Node`/`ui.window`/`PropValue` construction)
//// and NO domain rewriting; the Desk writes go through the domain's own pairs.
////
//// A widget/key event is scoped by `window_id` to exactly one ChartKey. An
//// event whose window has no chart changes nothing (R82). Interaction changes
//// ONLY `model.charts` viewport/mouse/dragging — never the Desk, never the
//// already-carried candle shapes.
////
//// READS: `DashboardModel`/`ChartState`/`ChartKey` (model), `BarArrived`/
//// `stream_tag` (input), plushie `Event`, bar_stream_chart viewport ops.
//// WRITES: `DashboardModel` — the one model value, returned to `engine`.

import bar_stream_chart
import gleam/dict
import gleam/dynamic.{type Dynamic}
import gleam/list
import gleam/option
import gleam/result
import glibe/api/interval
import glibe/api/symbol
import glibe/app/chart_view
import glibe/app/input.{type BarArrived, stream_tag}
import glibe/app/model.{
  type ChartKey, type ChartState, type DashboardModel, ChartKey, ChartState,
  DashboardModel,
}
import glibe/app/view
import glibe/broker
import glibe/config
import glibe/databar.{type DataBar}
import glibe/desk
import glibe/id
import glibe/instrument
import glibe/live_feed
import glibe/timeframe
import glibe/trading/signal.{type Signal}
import plushie/command.{type Command, Stream, none as cmd_none}
import plushie/event.{
  type Event, Key, KeyEvent, KeyPressed, Move, Press, Release, Scroll,
  Stream as EventStream, StreamEvent, Widget,
}

/// Canvas width in pixels — the coordinate basis for zoom/pan, matching the
/// `ui.canvas` width in `view.gleam`. Derived from view geometry, not a setting.
const canvas_width: Float = 800.0

/// On the BEAM a `Dynamic` IS the term — the stdlib's private `identity` is the
/// erlang identity BIF. The stream payload is a typed `BarArrived` (no parser,
/// no codec; core §0). This is the INPUT side of the one boundary.
@external(erlang, "gleam_stdlib", "identity")
fn from_dynamic(value: Dynamic) -> BarArrived

/// The one identity this app charts, bound at the composition root (same as
/// the original main: binance / BTCUSDT / 1m). `app.simple.init` takes no
/// argument, so the root's binding is expressed as the app's fixed key.
pub fn the_key() -> ChartKey {
  ChartKey(
    broker_id: id.string_to_broker_id("binance"),
    symbol: symbol.string_to_symbol("BTCUSDT"),
    interval: interval.IntervalOneMinute,
  )
}

/// Build the one initial model and the input command: the official
/// `command.stream` is the sole input boundary. The initial chart is empty and
/// its state lives in the model.
pub fn initial() -> #(DashboardModel, Command(Event)) {
  let key = the_key()
  let state = empty_chart_state()
  let model =
    DashboardModel(
      desk: desk.Desk(dict.new()),
      charts: dict.insert(dict.new(), key, state),
    )
  #(model, Stream(work: live_feed.stream(key), tag: stream_tag))
}

/// Recompute the model from one framework Event. `Event` is the message itself.
/// Stream events carry arriving bars; widget/key events change one chart's
/// viewport/mouse/dragging. Anything else preserves the model.
pub fn apply(
  model: DashboardModel,
  event: Event,
) -> #(DashboardModel, Command(Event)) {
  case event {
    EventStream(StreamEvent(tag:, value:)) if tag == stream_tag ->
      on_bar(model, value)
    Widget(Scroll(target:, x:, delta_y:, ..)) ->
      scope(model, target.window_id, fn(state) {
        let total = bar_stream_chart.len(state.spec)
        ChartState(
          ..state,
          viewport: bar_stream_chart.zoom_at(
            state.viewport,
            total,
            canvas_width,
            delta_y,
            x,
          ),
        )
      })
    Widget(Move(target:, x:, y:, ..)) -> {
      case view.key_of_window(model.charts, target.window_id) {
        Error(Nil) -> unchanged(model)
        Ok(key) -> #(move_chart(model, key, x, y), cmd_none())
      }
    }
    Widget(Press(target:, x:, ..)) ->
      scope(model, target.window_id, fn(state) {
        ChartState(..state, dragging: True, drag_last_x: x)
      })
    Widget(Release(target:, ..)) ->
      scope(model, target.window_id, fn(state) {
        ChartState(..state, dragging: False)
      })
    Key(KeyEvent(event_type: KeyPressed, key:, window_id:, ..)) ->
      scope(model, window_id, fn(state) { navigate(state, key) })
    _ -> unchanged(model)
  }
}

fn unchanged(model: DashboardModel) -> #(DashboardModel, Command(Event)) {
  #(model, cmd_none())
}

/// Apply a pure state change to the ONE chart whose window matches, or change
/// nothing when the event targets an unknown window (R82).
fn scope(
  model: DashboardModel,
  window_id: String,
  change: fn(ChartState) -> ChartState,
) -> #(DashboardModel, Command(Event)) {
  case view.key_of_window(model.charts, window_id) {
    Error(Nil) -> unchanged(model)
    Ok(key) -> {
      let assert Ok(state) = dict.get(model.charts, key)
      let charts = dict.insert(model.charts, key, change(state))
      #(DashboardModel(..model, charts: charts), cmd_none())
    }
  }
}

/// Move sets the crosshair on the target chart; while dragging it also pans the
/// viewport by the pixel delta and advances the drag anchor.
fn move_chart(
  model: DashboardModel,
  key: ChartKey,
  x: Float,
  y: Float,
) -> DashboardModel {
  let assert Ok(state) = dict.get(model.charts, key)
  let updated = case state.dragging {
    True -> {
      let total = bar_stream_chart.len(state.spec)
      let dx = x -. state.drag_last_x
      ChartState(
        ..state,
        viewport: bar_stream_chart.pan_by_pixels(
          state.viewport,
          total,
          canvas_width,
          dx,
        ),
        mouse: option.Some(#(x, y)),
        drag_last_x: x,
      )
    }
    False -> ChartState(..state, mouse: option.Some(#(x, y)))
  }
  DashboardModel(..model, charts: dict.insert(model.charts, key, updated))
}

/// Keyboard navigation: Up/Down zoom, Left/Right pan, centred on the viewport.
fn navigate(state: ChartState, key: String) -> ChartState {
  let total = bar_stream_chart.len(state.spec)
  let vp = case key {
    "ArrowUp" ->
      bar_stream_chart.zoom_step(state.viewport, total, bar_stream_chart.ZoomIn)
    "ArrowDown" ->
      bar_stream_chart.zoom_step(
        state.viewport,
        total,
        bar_stream_chart.ZoomOut,
      )
    "ArrowLeft" ->
      bar_stream_chart.pan_step(state.viewport, total, bar_stream_chart.PanLeft)
    "ArrowRight" ->
      bar_stream_chart.pan_step(
        state.viewport,
        total,
        bar_stream_chart.PanRight,
      )
    _ -> state.viewport
  }
  ChartState(..state, viewport: vp)
}

/// Decode one input payload and run the pure Desk→Desk ingest + chart push.
fn on_bar(
  model: DashboardModel,
  value: Dynamic,
) -> #(DashboardModel, Command(Event)) {
  let arrived = from_dynamic(value)
  case ingest(model.desk, arrived) {
    Error(Nil) -> unchanged(model)
    Ok(#(desk_value, bar)) -> {
      let pushed = push_bar(model.charts, arrived.key, bar)
      #(DashboardModel(desk: desk_value, charts: pushed), cmd_none())
    }
  }
}

fn empty_chart_state() -> ChartState {
  let spec =
    bar_stream_chart.empty(
      bar_stream_chart.Geometry(width: 800.0, height: 600.0),
      bar_stream_chart.PriceScaleLinear,
    )
  ChartState(
    spec: spec,
    candle_pv: [],
    overlay_pv: [],
    volume_pv: [],
    kdj_pv: [],
    viewport: bar_stream_chart.default_viewport(0),
    mouse: option.None,
    dragging: False,
    drag_last_x: 0.0,
  )
}

/// The pure domain ingest: route by identity keys, run sourcebar_gate →
/// processing → archive, write the Desk back through each owner's own pair,
/// and return the ONE archived bar. Pure Desk → Desk (R33), no GUI.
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
