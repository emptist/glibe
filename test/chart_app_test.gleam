//// Behaviour RED/GREEN tests for `src/view/chart_app.gleam` (22-15 UI-C).
//// Never opens a window: `main` is not called; `view` returns pure `Node` data.
//// Implements `.planning/phases/22-top-down-rebuild/22-15-PLAN.md` §4.

import bar_stream_chart
import gleam/dynamic
import gleam/int
import gleam/list
import gleam/option.{Some}
import gleam/time/timestamp
import glibe/action.{Buy, Sell}
import glibe/api/interval.{type Interval, IntervalFourHour, IntervalOneMinute}
import glibe/databar.{type DataBar, DataBar}
import plushie/app
import plushie/command
import plushie/event.{
  type Event, Click, EventTarget, Input, Stream, StreamEvent, Widget,
}
import plushie/node.{type Node}
import view/chart_app.{type Model}

fn sample_chart_bar(idx: Int, close: Float) -> bar_stream_chart.Bar {
  bar_stream_chart.Bar(
    idx: idx,
    open: close -. 1.0,
    high: close +. 1.0,
    low: close -. 2.0,
    close: close,
    volume: 100,
    sma_medium: close,
    yin_leaf_cma: close,
    yang_leaf_cma: close,
    k: 50.0,
    d: 50.0,
    j: 50.0,
    bb_u3: close +. 5.0,
    bb_l3: close -. 5.0,
    signal: bar_stream_chart.SignalBuy,
  )
}

fn sample_databar(idx: Int, close: Float) -> DataBar {
  DataBar(
    idx: idx,
    timestamp: timestamp.from_unix_seconds(1_700_000_000 + idx * 60),
    open: close -. 1.0,
    high: close +. 1.0,
    low: close -. 2.0,
    close: close,
    volume: 100,
    action: Buy,
    sma_tiny: close,
    sma_small: close,
    sma_medium: close,
    sma_large: close,
    sma_huge: close,
    bb_m: close,
    bb_u3: close +. 5.0,
    bb_l3: close -. 5.0,
    bb_u2: close +. 3.0,
    bb_u1: close +. 1.0,
    bb_l1: close -. 1.0,
    bb_l2: close -. 3.0,
    sigma_n: 20,
    sigma_mean: close,
    sigma_m2: 1.0,
    rsv: 50.0,
    k: 50.0,
    d: 50.0,
    j: 50.0,
    m: 50.0,
    kdj_h: close +. 1.0,
    kdj_h_idx: 10,
    kdj_l: close -. 2.0,
    kdj_l_idx: 10,
    yin_leaf_cma: close,
    yang_leaf_cma: close,
  )
}

fn model_with_30_bars_and_viewport(vp: bar_stream_chart.Viewport) -> Model {
  let chart30 = {
    let empty =
      bar_stream_chart.empty(
        bar_stream_chart.Geometry(1280.0, 860.0),
        bar_stream_chart.PriceScaleLinear,
      )
    push_chart_bars(empty, 30)
  }
  chart_app.Model(chart: chart30, viewport: vp, interval: IntervalOneMinute)
}

fn push_chart_bars(
  chart: bar_stream_chart.Chart,
  remaining: Int,
) -> bar_stream_chart.Chart {
  case remaining {
    0 -> chart
    n ->
      push_chart_bars(
        bar_stream_chart.push(
          chart,
          sample_chart_bar(30 - n, 100.0 +. int.to_float(n)),
        ),
        n - 1,
      )
  }
}

pub fn initial_model_has_zero_bars_default_viewport_and_interval_test() {
  let model = chart_app.initial_model(IntervalFourHour)
  assert model.interval == IntervalFourHour
  assert bar_stream_chart.len(model.chart) == 0
  assert model.viewport
    == bar_stream_chart.Viewport(first_visible: 0, visible_count: 0)
}

pub fn databar_pushed_grows_chart_immutably_and_keeps_viewport_test() {
  let m0 = chart_app.initial_model(IntervalOneMinute)
  let m1 = chart_app.databar_pushed(m0, sample_databar(0, 101.0))
  let m2 = chart_app.databar_pushed(m1, sample_databar(1, 12.5))
  assert bar_stream_chart.len(m0.chart) == 0
  assert bar_stream_chart.len(m1.chart) == 1
  assert bar_stream_chart.len(m2.chart) == 2
  // bar_stream_chart computes count = bar.idx + 1 (not a self-increment
  // counter, bar_stream_chart.gleam:393), so `len` alone cannot catch a chart
  // reset on contiguous idx 0,1. Accumulation is pinned by exact list shape
  // of the prepended candle shapes (one prepended per push, O(1) prepend).
  let assert [] = bar_stream_chart.candle_shapes(m0.chart)
  let assert [_] = bar_stream_chart.candle_shapes(m1.chart)
  let assert [_, _] = bar_stream_chart.candle_shapes(m2.chart)
  assert bar_stream_chart.latest_close(m2.chart) == Some(12.5)
  assert m2.interval == m0.interval
  assert m2.viewport == m0.viewport
  Nil
}

fn click_event(id: String) -> Event {
  Widget(
    Click(target: EventTarget(
      window_id: "glibe_chart",
      id: id,
      scope: [],
      full: "glibe_chart#" <> id,
    )),
  )
}

pub fn update_toolbar_buttons_route_to_exact_zoom_and_pan_steps_test() {
  let vp = bar_stream_chart.Viewport(first_visible: 5, visible_count: 20)
  let model = model_with_30_bars_and_viewport(vp)

  let #(zoomed_in, _) = chart_app.update(model, click_event("chart_zoom_in"))
  assert zoomed_in.viewport
    == bar_stream_chart.Viewport(first_visible: 6, visible_count: 18)

  let #(zoomed_out, _) = chart_app.update(model, click_event("chart_zoom_out"))
  assert zoomed_out.viewport
    == bar_stream_chart.Viewport(first_visible: 4, visible_count: 22)

  let #(panned_left, _) = chart_app.update(model, click_event("chart_pan_left"))
  assert panned_left.viewport
    == bar_stream_chart.Viewport(first_visible: 3, visible_count: 20)

  let #(panned_right, _) =
    chart_app.update(model, click_event("chart_pan_right"))
  assert panned_right.viewport
    == bar_stream_chart.Viewport(first_visible: 7, visible_count: 20)
}

pub fn update_other_button_and_non_click_events_keep_model_test() {
  let model =
    model_with_30_bars_and_viewport(bar_stream_chart.Viewport(
      first_visible: 5,
      visible_count: 20,
    ))
  let target =
    EventTarget(
      window_id: "glibe_chart",
      id: "some_other_button",
      scope: [],
      full: "glibe_chart#some_other_button",
    )
  let #(other_button_model, _) =
    chart_app.update(model, Widget(Click(target: target)))
  assert other_button_model == model

  let #(text_input_model, _) =
    chart_app.update(model, Widget(Input(target: target, value: "42")))
  assert text_input_model == model
}

fn collect_node_ids(node: Node) -> List(String) {
  [node.id, ..list.flatten(list.map(node.children, collect_ids_fn()))]
}

fn collect_ids_fn() -> fn(Node) -> List(String) {
  collect_node_ids
}

pub fn view_returns_window_with_four_toolbar_ids_and_reacts_to_model_test() {
  let model = chart_app.initial_model(IntervalOneMinute)
  let assert [root] = chart_app.view(model)
  assert root.id == "glibe_chart"
  let ids = collect_node_ids(root)
  assert list.contains(ids, "chart_zoom_in")
  assert list.contains(ids, "chart_zoom_out")
  assert list.contains(ids, "chart_pan_left")
  assert list.contains(ids, "chart_pan_right")

  let pushed = chart_app.databar_pushed(model, sample_databar(0, 101.0))
  assert chart_app.view(pushed) != chart_app.view(model)

  let _: app.App(Model, Event) = chart_app.chart_plushie_app(IntervalOneMinute)
  let _: fn(Interval) -> Model = chart_app.initial_model
  Nil
}

// --- 22-16 live feed seam and contiguous idx guard ---------------------------

pub fn databar_pushed_ignores_non_contiguous_or_duplicate_idx_test() {
  let m0 = chart_app.initial_model(IntervalOneMinute)
  let m1 = chart_app.databar_pushed(m0, sample_databar(0, 101.0))

  // Empty chart expects idx 0: first bar at idx 1 is a gap and is ignored.
  assert chart_app.databar_pushed(m0, sample_databar(1, 105.0)) == m0
  // Duplicate idx 0 and jump idx 2 after bar 0 are ignored untouched.
  assert chart_app.databar_pushed(m1, sample_databar(0, 999.0)) == m1
  assert chart_app.databar_pushed(m1, sample_databar(2, 105.0)) == m1
  assert bar_stream_chart.len(m1.chart) == 1
  let assert [_] = bar_stream_chart.candle_shapes(m1.chart)
  assert bar_stream_chart.latest_close(m1.chart) == Some(101.0)

  let m2 = chart_app.databar_pushed(m1, sample_databar(1, 102.5))
  assert bar_stream_chart.len(m2.chart) == 2
  let assert [_, _] = bar_stream_chart.candle_shapes(m2.chart)
  assert bar_stream_chart.latest_close(m2.chart) == Some(102.5)
  assert m2.viewport == m1.viewport
  assert m2.interval == m1.interval
  Nil
}

pub fn databar_feed_event_round_trips_databar_through_update_test() {
  let m0 = chart_app.initial_model(IntervalOneMinute)
  let bar0 = sample_databar(0, 101.0)
  let bar1 = DataBar(..sample_databar(1, 102.5), volume: 4242, action: Sell)

  let #(m1, cmd1) = chart_app.update(m0, chart_app.databar_feed_event(bar0))
  assert cmd1 == command.none()
  assert m1 == chart_app.databar_pushed(m0, bar0)
  assert bar_stream_chart.len(m1.chart) == 1

  let #(m2, cmd2) = chart_app.update(m1, chart_app.databar_feed_event(bar1))
  assert cmd2 == command.none()
  assert m2 == chart_app.databar_pushed(m1, bar1)
  assert bar_stream_chart.len(m2.chart) == 2
  let assert [_, _] = bar_stream_chart.candle_shapes(m2.chart)
  assert bar_stream_chart.latest_close(m2.chart) == Some(102.5)
  Nil
}

pub fn update_ignores_unrelated_stream_tag_and_non_bitarray_payload_test() {
  let m0 = chart_app.initial_model(IntervalOneMinute)
  let bar0 = sample_databar(0, 101.0)
  let #(m1, _) = chart_app.update(m0, chart_app.databar_feed_event(bar0))

  // Other stream tag carrying non-ETF bytes must never reach binary_to_term.
  let other_tag_event =
    Stream(StreamEvent(
      tag: "some_other_feed",
      value: dynamic.bit_array(<<1, 2, 3>>),
    ))
  let #(after_other_tag, _) = chart_app.update(m1, other_tag_event)
  assert after_other_tag == m1

  // A foreign tag carrying a VALID ETF payload for the contiguous next bar must
  // still be rejected by the tag guard alone (not saved only by try_call catch).
  let assert Stream(StreamEvent(tag: _, value: bar1_value)) =
    chart_app.databar_feed_event(sample_databar(1, 102.5))
  let wrong_tag_valid_etf =
    Stream(StreamEvent(tag: "some_other_feed", value: bar1_value))
  let #(after_wrong_tag_etf, _) = chart_app.update(m1, wrong_tag_valid_etf)
  assert after_wrong_tag_etf == m1

  // Private feed tag carrying a non-BitArray Dynamic is rejected by decoder.
  let non_bits_event =
    Stream(StreamEvent(
      tag: "chart_feed",
      value: dynamic.string("not a bit array"),
    ))
  let #(after_non_bits, _) = chart_app.update(m1, non_bits_event)
  assert after_non_bits == m1
  let assert [_] = bar_stream_chart.candle_shapes(after_non_bits.chart)
  Nil
}

pub fn chart_plushie_app_descriptor_init_and_update_accept_feed_events_test() {
  let descriptor = chart_app.chart_plushie_app(IntervalOneMinute)
  let init_fn = app.get_init(descriptor)
  let update_fn = app.get_update(descriptor)
  let #(m0, _) = init_fn(dynamic.nil())
  let bar0 = sample_databar(0, 101.0)
  let bar1 = sample_databar(1, 105.25)

  let #(m1, _) = update_fn(m0, chart_app.databar_feed_event(bar0))
  let #(m2, _) = update_fn(m1, chart_app.databar_feed_event(bar1))
  let #(m3, _) = update_fn(m2, chart_app.databar_feed_event(bar0))

  assert m3 == m2
  assert bar_stream_chart.len(m2.chart) == 2
  let assert [_, _] = bar_stream_chart.candle_shapes(m2.chart)
  assert bar_stream_chart.latest_close(m2.chart) == Some(105.25)
  assert list.length(app.get_view(descriptor)(m3)) == 1
  Nil
}
