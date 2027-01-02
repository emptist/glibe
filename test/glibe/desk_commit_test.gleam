//// GDLTDD RED — R120 / R120.1 / R120.2 (owner 2027-01-01 19:49 + 19:52):
////   *"牵一发而动全身，最后肯定要用gleam经典的type value更新模式更新到 Desk"*
////   *"什么时候变整体Desk"* / *"比如sourcebar为什么直接放到Desk里面去了，不是很奇怪吗？"*
////   *"desk 可以放在整个项目的main函数里面"*
////
//// Pins the root-`Desk` merge contract at the composition root (`src/glibe.gleam`)
//// together with the Timeframe-level SourceBar entry (R119):
////   - `merge_timeframe(..)` is PURE spine write-back of an already computed
////     `Timeframe` into the latest root `Desk` via each level's own `put_*`
////     (no SourceBar gate, no `databar_dict` lookup, no broker birth).
////   - Passing the previous merge's output `desk` for each new slot update
////     never drops sibling intervals or sibling instruments computed in
////     parallel from an older snapshot.
////   - Missing `broker_id` in root `Desk` is an explicit typed `MergeError`,
////     never a defaulted `Broker` or a silent no-op.
////   - The full path `sourcebar_gate(..)` -> `sourcebar_ingested(.., emit)` ->
////     `merge_timeframe(..)` stores in `Desk` the exact `Timeframe` snapshot
////     that was emitted at the archive instant; gate-rejected bars never
////     reach either view emit or `Desk`.

import desk_runtime.{
  type MergeError, type TimeframeSlotUpdate, MergeErrorBrokerMissing,
  TimeframeSlotUpdate,
}
import fixture
import gleam/dict
import gleam/erlang/process
import gleam/option.{None, Some}
import gleam/time/timestamp
import glibe/api/interval.{type Interval, IntervalOneMinute, IntervalThreeMinute}
import glibe/api/sourcebar.{type SourceBar, SourceBarOneMinute}
import glibe/api/symbol.{type Symbol}
import glibe/broker
import glibe/desk.{type Desk, Desk}
import glibe/id.{type BrokerId}
import glibe/instrument
import glibe/timeframe.{type Timeframe, Timeframe}

fn bar_at(offset_seconds: Int, close: Float) -> SourceBar {
  SourceBarOneMinute(
    timestamp: timestamp.from_unix_seconds(1_499_040_000 + offset_seconds),
    open: close -. 1.0,
    high: close +. 2.0,
    low: close -. 2.0,
    close: close,
    volume: 10,
    closed: Some(True),
  )
}

fn ignore_emit(t: Timeframe) -> Nil {
  let _ = t
  Nil
}

fn read_slot(
  desk_value: Desk,
  broker_id: BrokerId,
  sym: Symbol,
  iv: Interval,
) -> Result(Timeframe, Nil) {
  case desk.get_broker(desk_value, broker_id) {
    Error(Nil) -> Error(Nil)
    Ok(b) ->
      case broker.get_instrument(b, sym) {
        Error(Nil) -> Error(Nil)
        Ok(inst) -> instrument.get_timeframe(inst, iv)
      }
  }
}

pub fn merge_timeframe_type_shape_and_error_closed_set_test() {
  let _merge: fn(Desk, TimeframeSlotUpdate) -> Result(Desk, MergeError) =
    desk_runtime.merge_timeframe
  let err: MergeError =
    MergeErrorBrokerMissing(id.string_to_broker_id("broker-x"))
  let label = case err {
    MergeErrorBrokerMissing(_) -> "broker-missing"
  }
  assert label == "broker-missing"
}

pub fn merge_timeframe_writes_target_slot_and_keeps_sibling_interval_test() {
  let broker_id = id.string_to_broker_id("broker-1")
  let sym = symbol.string_to_symbol("BTCUSD")
  let desk0 = fixture.desk_with_one_timeframe()

  let sibling_tf =
    Timeframe(..fixture.timeframe_with(None, []), sourcebar_list: [
      bar_at(60, 102.0),
    ])
  let assert Ok(b0) = desk.get_broker(desk0, broker_id)
  let sibling_inst =
    instrument.put_timeframe(
      broker.instrument_at(b0, sym),
      IntervalThreeMinute,
      sibling_tf,
    )
  let desk1 =
    desk.put_broker(
      desk0,
      broker_id,
      broker.put_instrument(b0, sym, sibling_inst),
    )

  let assert Ok(qualified) = timeframe.sourcebar_gate(bar_at(0, 101.0))
  let processed =
    timeframe.sourcebar_ingested(
      fixture.timeframe_with(None, []),
      qualified,
      ignore_emit,
    )

  let assert Ok(merged) =
    desk_runtime.merge_timeframe(
      desk1,
      TimeframeSlotUpdate(
        broker_id: broker_id,
        symbol: sym,
        interval: IntervalOneMinute,
        timeframe: processed,
      ),
    )

  assert read_slot(merged, broker_id, sym, IntervalOneMinute) == Ok(processed)
  assert read_slot(merged, broker_id, sym, IntervalThreeMinute)
    == Ok(sibling_tf)
}

pub fn merge_timeframe_serial_merge_keeps_parallel_workers_slots_test() {
  let broker_id = id.string_to_broker_id("broker-1")
  let sym_a = symbol.string_to_symbol("BTCUSD")
  let sym_b = symbol.string_to_symbol("ETHUSD")
  let desk0 = fixture.desk_with_one_timeframe()

  let assert Ok(q_a) = timeframe.sourcebar_gate(bar_at(0, 101.0))
  let tf_a =
    timeframe.sourcebar_ingested(
      fixture.timeframe_with(None, []),
      q_a,
      ignore_emit,
    )
  let assert Ok(q_b) = timeframe.sourcebar_gate(bar_at(0, 205.0))
  let tf_b =
    timeframe.sourcebar_ingested(
      fixture.timeframe_with(None, []),
      q_b,
      ignore_emit,
    )

  // Workers A and B each computed from their own pre-merge snapshot. `main`
  // merges them one by one, ALWAYS feeding the latest returned `desk`.
  let assert Ok(desk_after_a) =
    desk_runtime.merge_timeframe(
      desk0,
      TimeframeSlotUpdate(
        broker_id: broker_id,
        symbol: sym_a,
        interval: IntervalOneMinute,
        timeframe: tf_a,
      ),
    )
  let assert Ok(desk_after_b) =
    desk_runtime.merge_timeframe(
      desk_after_a,
      TimeframeSlotUpdate(
        broker_id: broker_id,
        symbol: sym_b,
        interval: IntervalOneMinute,
        timeframe: tf_b,
      ),
    )

  assert read_slot(desk_after_b, broker_id, sym_a, IntervalOneMinute)
    == Ok(tf_a)
  assert read_slot(desk_after_b, broker_id, sym_b, IntervalOneMinute)
    == Ok(tf_b)
}

pub fn merge_timeframe_unregistered_broker_errors_without_changing_desk_test() {
  let broker_id = id.string_to_broker_id("broker-unregistered")
  let sym = symbol.string_to_symbol("BTCUSD")
  let empty_desk = Desk(brokers: dict.new())

  assert desk_runtime.merge_timeframe(
      empty_desk,
      TimeframeSlotUpdate(
        broker_id: broker_id,
        symbol: sym,
        interval: IntervalOneMinute,
        timeframe: fixture.timeframe_with(None, []),
      ),
    )
    == Error(MergeErrorBrokerMissing(broker_id))
}

pub fn timeframe_entry_and_desk_merge_share_exact_archive_snapshot_test() {
  let broker_id = id.string_to_broker_id("broker-1")
  let sym = symbol.string_to_symbol("BTCUSD")
  let desk0 = fixture.desk_with_one_timeframe()
  let emit_subject = process.new_subject()
  let emit = fn(t: Timeframe) { process.send(emit_subject, t) }

  let forming =
    SourceBarOneMinute(
      timestamp: timestamp.from_unix_seconds(1_499_040_000),
      open: 100.0,
      high: 102.0,
      low: 99.0,
      close: 101.0,
      volume: 10,
      closed: Some(False),
    )
  assert timeframe.sourcebar_gate(forming)
    == Error(sourcebar.SourceBarRejectionNotClosed)
  assert process.receive(from: emit_subject, within: 10) == Error(Nil)
  assert read_slot(desk0, broker_id, sym, IntervalOneMinute)
    == Ok(fixture.timeframe_with(None, []))

  let assert Ok(qualified) = timeframe.sourcebar_gate(bar_at(0, 101.0))
  let initial_tf = case read_slot(desk0, broker_id, sym, IntervalOneMinute) {
    Ok(tf) -> tf
    Error(Nil) -> fixture.timeframe_with(None, [])
  }
  let processed = timeframe.sourcebar_ingested(initial_tf, qualified, emit)
  let assert Ok(emitted) = process.receive(from: emit_subject, within: 10)
  assert emitted == processed
  assert emitted.working_databar == None
  let assert Some(emitted_bar) = emitted.archived_databar
  assert emitted_bar.idx == 0

  let assert Ok(merged_desk) =
    desk_runtime.merge_timeframe(
      desk0,
      TimeframeSlotUpdate(
        broker_id: broker_id,
        symbol: sym,
        interval: IntervalOneMinute,
        timeframe: processed,
      ),
    )
  assert read_slot(merged_desk, broker_id, sym, IntervalOneMinute)
    == Ok(emitted)
}
