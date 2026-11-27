//// RED→GREEN tests for the input boundary. Implements
//// `.planning/phases/08-gui-rewrite/08-02-PLAN.md` Task 1.
////
//// A bar travels the ONE official path: `command.stream` → `Event.Stream` →
//// `update` writes the model. There is no publish channel, no CustomWidget and
//// no widget-state round trip. The assertions read only `DashboardModel`:
//// both `desk` and the chart's carried count change in the SAME update.

import bar_stream_chart
import gleam/dict
import gleam/dynamic.{type Dynamic}
import gleam/option
import gleam/time/timestamp
import glibe/api/interval
import glibe/api/sourcebar.{type SourceBar}
import glibe/api/symbol
import glibe/app/engine
import glibe/app/input.{type BarArrived, BarArrived, stream_tag}
import glibe/app/model.{
  type ChartKey, type DashboardModel, ChartKey, ChartState, DashboardModel,
}
import glibe/broker
import glibe/desk
import glibe/id
import glibe/instrument
import glibe/timeframe
import plushie/command.{Stream}
import plushie/event.{
  type Event, Stream as EventStream, StreamEvent, Timer, TimerEvent,
}

// On the BEAM a Dynamic IS the term (gleam_stdlib's own private `cast` is the
// erlang identity BIF). The mock boundary uses the same mechanism as production.
@external(erlang, "gleam_stdlib", "identity")
fn to_dynamic(value: anything) -> Dynamic

fn key() -> ChartKey {
  ChartKey(
    broker_id: id.string_to_broker_id("binance"),
    symbol: symbol.string_to_symbol("BTCUSDT"),
    interval: interval.IntervalOneMinute,
  )
}

fn bar(close: Float) -> SourceBar {
  sourcebar.SourceBarOneMinute(
    timestamp: timestamp.from_unix_seconds(1_499_040_000),
    open: close -. 1.0,
    high: close +. 1.0,
    low: close -. 2.0,
    close: close,
    volume: 100,
  )
}

fn empty_model() -> DashboardModel {
  let k = key()
  let spec =
    bar_stream_chart.empty(
      bar_stream_chart.Geometry(width: 800.0, height: 600.0),
      bar_stream_chart.PriceScaleLinear,
    )
  let state =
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
  DashboardModel(
    desk: desk.Desk(dict.new()),
    charts: dict.insert(dict.new(), k, state),
  )
}

fn stream_event(arrived: BarArrived, tag: String) -> Event {
  EventStream(StreamEvent(tag: tag, value: to_dynamic(arrived)))
}

pub fn init_returns_stream_test() {
  let #(_model, command) = engine.init()
  case command {
    Stream(work: _, tag: t) -> {
      assert t == stream_tag
      Nil
    }
    _ -> panic as "init must return command.stream with the shared tag"
  }
}

/// The real ingest: one arriving bar archives into the Desk AND pushes one
/// point into the chart, in the same update. RED until init/update are filled.
pub fn stream_bar_updates_desk_and_chart_test() {
  let k = key()
  let model = empty_model()
  let arrived = BarArrived(key: k, sourcebar: bar(101.0))
  let #(next, _command) =
    engine.update(model, stream_event(arrived, stream_tag))
  // Desk grew one archived bar under binance/BTCUSDT/1m.
  let assert Ok(broker) = desk.get_broker(next.desk, k.broker_id)
  let assert Ok(inst) = broker.get_instrument(broker, k.symbol)
  let assert Ok(tf) = instrument.get_timeframe(inst, k.interval)
  assert timeframe.bars_listed(tf.databar_list) == 1
  // Chart grew one carried point, read straight from the model.
  let assert Ok(chart) = dict.get(next.charts, k)
  assert bar_stream_chart.len(chart.spec) == 1
}

/// A Stream with a foreign tag is not our input: the model is untouched.
pub fn foreign_tag_stream_leaves_model_test() {
  let model = empty_model()
  let arrived = BarArrived(key: key(), sourcebar: bar(101.0))
  let #(next, _command) = engine.update(model, stream_event(arrived, "other"))
  assert next.desk == model.desk
  assert dict.size(next.charts) == dict.size(model.charts)
}

/// A non-Stream event is not an input bar: the model is untouched.
pub fn non_stream_event_leaves_model_test() {
  let model = empty_model()
  let #(next, _command) = engine.update(model, Timer(TimerEvent("tick", 0)))
  assert next.desk == model.desk
  assert dict.size(next.charts) == dict.size(model.charts)
}
