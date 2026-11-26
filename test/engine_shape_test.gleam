//// Shape tests for the rewritten ONE-App GUI. Implements
//// `.planning/phases/08-gui-rewrite/08-01-PLAN.md` Task 3.
////
//// The type bindings pin the native MVU boundary: one App owns the model,
//// `view` reads chart state straight from it (no widget-state argument, no
//// CustomWidget round trip), and `Event` is the message itself (no closed Msg).
//// A drift in any signature fails to COMPILE here.
////
//// `init_returns_stream_command_test` calls the todo body on purpose: it is RED
//// until 08-02 fills `init`. That is the measured 08-01 RED (R56); the other
//// tests are green so the failure count is attributable to the empty body.

import bar_stream_chart
import gleam/dict
import gleam/option
import glibe/api/interval.{type Interval}
import glibe/api/symbol.{type Symbol, string_to_symbol}
import glibe/app/engine
import glibe/app/model.{
  type ChartKey, type ChartState, type DashboardModel, ChartKey, ChartState,
  DashboardModel,
}
import glibe/desk
import glibe/id.{type BrokerId, string_to_broker_id}
import plushie/command.{type Command, Stream}
import plushie/event.{type Event}
import plushie/node.{type Node}

/// The three callbacks have the official native-MVU shapes. In particular
/// `update` takes `Event` directly and `view` takes ONLY the model — so no
/// widget state, publisher subject, or identity codec can be threaded in.
pub fn init_signature_test() {
  let _init: fn() -> #(DashboardModel, Command(Event)) = engine.init
  Nil
}

pub fn update_signature_test() {
  let _update: fn(DashboardModel, Event) -> #(DashboardModel, Command(Event)) =
    engine.update
  Nil
}

pub fn view_signature_test() {
  let _view: fn(DashboardModel) -> List(Node) = engine.view
  Nil
}

fn key(broker: BrokerId, symbol: Symbol, interval: Interval) -> ChartKey {
  ChartKey(broker_id: broker, symbol: symbol, interval: interval)
}

fn empty_chart_state() -> ChartState {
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
}

/// A chart's state is readable straight from the model with a typed key — the
/// compiler proves `view` needs no widget-state parameter to reach it.
pub fn chart_state_readable_from_model_test() {
  let k =
    key(
      string_to_broker_id("binance"),
      string_to_symbol("BTCUSDT"),
      one_minute_interval(),
    )
  let state = empty_chart_state()
  let model =
    DashboardModel(
      desk: desk.Desk(dict.new()),
      charts: dict.insert(dict.new(), k, state),
    )
  case dict.get(model.charts, k) {
    Ok(found) -> {
      assert bar_stream_chart.len(found.spec) == 0
      Nil
    }
    Error(Nil) -> panic as "chart state must be reachable from the one model"
  }
}

fn one_minute_interval() -> Interval {
  let assert Ok(i) = interval.from_string("1m")
  i
}

/// RED until 08-02: `init` currently crashes on its todo body. The body must
/// return a Stream command (the sole input boundary), never `command.none()`.
pub fn init_returns_stream_command_test() {
  let #(_model, command) = engine.init()
  case command {
    Stream(work: _, tag: _) -> Nil
    _ -> panic as "init must return command.stream as the one input boundary"
  }
}
