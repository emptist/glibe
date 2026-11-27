//// RED→GREEN tests for chart interaction. Implements
//// `.planning/phases/08-gui-rewrite/08-03-PLAN.md` Task 1.
////
//// Interaction is native MVU: widget/key events are handled directly in
//// `update`, which changes ONLY `model.charts` viewport/mouse/dragging. The
//// Desk and the already-generated candle shapes never change. Windows are
//// scoped by `EventTarget.window_id` (plain id, no discarded `dashboard#`
//// composite). An event aimed at an unknown window changes no chart (R82).

import bar_stream_chart
import gleam/dict
import gleam/list
import gleam/option
import glibe/api/interval
import glibe/api/symbol
import glibe/app/engine
import glibe/app/model.{
  type ChartKey, type ChartState, type DashboardModel, ChartKey, ChartState,
  DashboardModel,
}
import glibe/desk
import glibe/id
import plushie/event.{
  type Event, type EventTarget, type Modifiers, EventTarget, Key, KeyEvent,
  KeyPressed, LeftButton, Modifiers, Mouse, Move, Press, Release, Scroll,
  Standard, Widget,
}
import plushie/node.{type Node}

fn key(symbol_name: String) -> ChartKey {
  ChartKey(
    broker_id: id.string_to_broker_id("binance"),
    symbol: symbol.string_to_symbol(symbol_name),
    interval: interval.IntervalOneMinute,
  )
}

fn window_id(k: ChartKey) -> String {
  "binance-" <> symbol.to_string(k.symbol) <> "-1m"
}

fn state_with_bars(n: Int) -> ChartState {
  let spec =
    bar_stream_chart.empty(
      bar_stream_chart.Geometry(width: 800.0, height: 600.0),
      bar_stream_chart.PriceScaleLinear,
    )
  let spec = push_n(spec, n)
  ChartState(
    spec: spec,
    candle_pv: [],
    overlay_pv: [],
    volume_pv: [],
    kdj_pv: [],
    viewport: bar_stream_chart.default_viewport(bar_stream_chart.len(spec)),
    mouse: option.None,
    dragging: False,
    drag_last_x: 0.0,
  )
}

fn push_n(spec: bar_stream_chart.Chart, n: Int) -> bar_stream_chart.Chart {
  case n {
    0 -> spec
    _ ->
      push_n(
        bar_stream_chart.push(
          spec,
          bar_stream_chart.Bar(
            idx: n,
            open: 100.0,
            high: 101.0,
            low: 99.0,
            close: 100.5,
            volume: 100,
            sma_medium: 100.2,
            yin_leaf_cma: 100.1,
            yang_leaf_cma: 100.3,
            k: 50.0,
            d: 50.0,
            j: 50.0,
            bb_u3: 101.0,
            bb_l3: 99.0,
            signal: bar_stream_chart.SignalHold,
          ),
        ),
        n - 1,
      )
  }
}

fn two_chart_model() -> DashboardModel {
  let btc = key("BTCUSDT")
  let eth = key("ETHUSDT")
  DashboardModel(
    desk: desk.Desk(dict.new()),
    charts: dict.from_list([
      #(btc, state_with_bars(20)),
      #(eth, state_with_bars(20)),
    ]),
  )
}

fn target(wid: String) -> EventTarget {
  EventTarget(window_id: wid, id: wid <> "-canvas", scope: [], full: wid)
}

fn mods() -> Modifiers {
  Modifiers(shift: False, ctrl: False, alt: False, logo: False, command: False)
}

fn scroll_event(wid: String, delta_y: Float) -> Event {
  Widget(Scroll(
    target: target(wid),
    x: 100.0,
    y: 100.0,
    delta_x: 0.0,
    delta_y: delta_y,
    pointer: Mouse,
    modifiers: mods(),
    unit: option.None,
    captured: False,
  ))
}

fn move_event(wid: String, x: Float, y: Float) -> Event {
  Widget(Move(
    target: target(wid),
    x: x,
    y: y,
    pointer: Mouse,
    finger: option.None,
    modifiers: mods(),
    captured: False,
  ))
}

fn press_event(wid: String, x: Float) -> Event {
  Widget(Press(
    target: target(wid),
    x: x,
    y: 100.0,
    button: LeftButton,
    pointer: Mouse,
    finger: option.None,
    modifiers: mods(),
    captured: False,
  ))
}

fn release_event(wid: String) -> Event {
  Widget(Release(
    target: target(wid),
    x: 100.0,
    y: 100.0,
    button: LeftButton,
    pointer: Mouse,
    finger: option.None,
    modifiers: mods(),
    captured: False,
    lost: option.None,
  ))
}

fn key_event(k: String, wid: String) -> Event {
  Key(KeyEvent(
    event_type: KeyPressed,
    window_id: wid,
    key: k,
    modified_key: k,
    modifiers: mods(),
    physical_key: option.None,
    location: Standard,
    text: option.None,
    repeat: False,
    captured: False,
  ))
}

fn viewport_count(model: DashboardModel, k: ChartKey) -> Int {
  let assert Ok(s) = dict.get(model.charts, k)
  s.viewport.visible_count
}

fn mouse_of(
  model: DashboardModel,
  k: ChartKey,
) -> option.Option(#(Float, Float)) {
  let assert Ok(s) = dict.get(model.charts, k)
  s.mouse
}

fn candle_count(model: DashboardModel, k: ChartKey) -> Int {
  let assert Ok(s) = dict.get(model.charts, k)
  list.length(s.candle_pv)
}

/// Multi-window view: one window per chart, all reading the same model; the
/// view is pure (model unchanged). Shape pin via type binding.
pub fn view_multiple_windows_test() {
  let _view: fn(DashboardModel) -> List(Node) = engine.view
  let model = two_chart_model()
  let windows = engine.view(model)
  assert list.length(windows) == 2
  assert model == two_chart_model()
}

/// Scroll zooms ONLY the targeted chart's viewport; desk and candle shapes
/// are unchanged. RED until the Scroll branch is filled.
pub fn scroll_zooms_only_target_chart_test() {
  let btc = key("BTCUSDT")
  let eth = key("ETHUSDT")
  let model = two_chart_model()
  let before_btc = viewport_count(model, btc)
  let before_candles = candle_count(model, btc)
  let #(next, _) = engine.update(model, scroll_event(window_id(btc), -1.0))
  assert viewport_count(next, btc) != before_btc
  assert viewport_count(next, eth) == viewport_count(model, eth)
  assert candle_count(next, btc) == before_candles
  assert next.desk == model.desk
}

/// Move sets crosshair mouse on the target chart only.
pub fn move_sets_crosshair_only_target_test() {
  let btc = key("BTCUSDT")
  let eth = key("ETHUSDT")
  let model = two_chart_model()
  let #(next, _) =
    engine.update(model, move_event(window_id(btc), 120.0, 130.0))
  assert mouse_of(next, btc) == option.Some(#(120.0, 130.0))
  assert mouse_of(next, eth) == option.None
  assert next.desk == model.desk
}

/// Press/Release toggle dragging on the target chart only.
pub fn press_release_toggle_dragging_test() {
  let btc = key("BTCUSDT")
  let model = two_chart_model()
  let #(pressed, _) = engine.update(model, press_event(window_id(btc), 200.0))
  let #(released, _) = engine.update(pressed, release_event(window_id(btc)))
  let assert Ok(p) = dict.get(pressed.charts, btc)
  let assert Ok(r) = dict.get(released.charts, btc)
  assert p.dragging
  assert !r.dragging
}

/// Arrow keys navigate the target chart's viewport only.
pub fn arrow_key_navigates_only_target_test() {
  let btc = key("BTCUSDT")
  let eth = key("ETHUSDT")
  let model = two_chart_model()
  let before = viewport_count(model, btc)
  let #(next, _) = engine.update(model, key_event("ArrowRight", window_id(btc)))
  assert viewport_count(next, btc) != before
  assert viewport_count(next, eth) == viewport_count(model, eth)
}

/// R82: an event aimed at a window that has no chart changes NOTHING. This
/// fails if scoping ever stops being enforced (not a tautological string test).
pub fn wrong_window_changes_no_chart_test() {
  let model = two_chart_model()
  let #(after_scroll, _) =
    engine.update(model, scroll_event("no-such-window", -1.0))
  let #(after_move, _) =
    engine.update(model, move_event("no-such-window", 5.0, 5.0))
  let #(after_key, _) =
    engine.update(model, key_event("ArrowLeft", "no-such-window"))
  assert after_scroll.charts == model.charts
  assert after_move.charts == model.charts
  assert after_key.charts == model.charts
}
