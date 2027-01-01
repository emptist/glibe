//// GDLTDD RED — R119 (owner 2027-01-01 19:38, verbatim):
////   *"至于update view的触发点，可以直接放在 working_databar_archived() 里面去调用
////   或者用通俗说法，所谓 emit event"*
////   *"一个timeframe的变化，相对于instument来说，是他的一组 timeframe_dict 之一变动了"*
////
//// Pins the emit event contract of `working_databar_archived(..)` and its outer
//// pipe `sourcebar_ingested(..)`:
////   - `emit` is called INSIDE `working_databar_archived` and ONLY on the branch
////     that actually archives a `Some(working_databar)` (empty working slot or
////     gate-rejected bar emits ZERO events).
////   - The callback receives the NEWLY built `Timeframe` already in the quiescent
////     state: `working_databar == None`, `archived_databar == Some(just_archived)`
////     and `databar_dict` already holding this bar — NOT the pre-archive record.
////   - Emission happens AT the archive instant, before the next bar arrives: two
////     consecutive bars emit two ordered snapshots (first snapshot still has
////     `databar_dict` size 1), not a post-Desk post-hoc notification.

import fixture
import gleam/dict
import gleam/erlang/process
import gleam/option.{None, Some}
import gleam/time/timestamp
import glibe/api/interval
import glibe/api/sourcebar.{SourceBarOneMinute}
import glibe/api/symbol
import glibe/broker.{BinanceBroker}
import glibe/desk.{Desk}
import glibe/desk_ingest
import glibe/id
import glibe/instrument
import glibe/timeframe.{type Timeframe}

fn bar_at(offset_seconds: Int, close: Float) -> sourcebar.SourceBar {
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

fn collect_into(subject: process.Subject(Timeframe)) -> fn(Timeframe) -> Nil {
  fn(archived_timeframe: Timeframe) {
    process.send(subject, archived_timeframe)
  }
}

fn seed_broker() -> broker.Broker {
  BinanceBroker(instruments: dict.new(), accounts: dict.new())
}

pub fn working_databar_archived_emits_quiescent_timeframe_once_test() {
  let subject = process.new_subject()
  let assert Ok(qualified) = timeframe.sourcebar_gate(bar_at(0, 101.0))
  let with_working =
    timeframe.sourcebar_to_databar(fixture.timeframe_with(None, []), qualified)
  let assert Some(working_bar) = with_working.working_databar

  let returned =
    timeframe.working_databar_archived(with_working, collect_into(subject))

  let assert Ok(emitted) = process.receive(from: subject, within: 10)
  assert emitted == returned
  assert emitted.working_databar == None
  assert emitted.archived_databar == Some(working_bar)
  assert dict.size(emitted.databar_dict) == 1
  assert process.receive(from: subject, within: 10) == Error(Nil)
}

pub fn working_databar_archived_empty_working_never_emits_test() {
  let subject = process.new_subject()
  let empty_working = fixture.timeframe_with(None, [])

  let returned =
    timeframe.working_databar_archived(empty_working, collect_into(subject))

  assert returned == empty_working
  assert process.receive(from: subject, within: 10) == Error(Nil)
}

pub fn sourcebar_ingested_emits_once_with_archived_databar_at_hand_test() {
  let subject = process.new_subject()
  let returned =
    timeframe.sourcebar_ingested(
      fixture.timeframe_with(None, []),
      bar_at(0, 101.0),
      collect_into(subject),
    )

  let assert Ok(emitted) = process.receive(from: subject, within: 10)
  let assert Some(archived) = emitted.archived_databar
  assert archived.idx == 0
  assert archived.close == 101.0
  assert emitted.working_databar == None
  assert emitted == returned
  assert process.receive(from: subject, within: 10) == Error(Nil)
}

pub fn sourcebar_ingested_emit_sees_snapshot_before_next_bar_arrives_test() {
  let subject = process.new_subject()
  let emit = collect_into(subject)
  let tf1 =
    timeframe.sourcebar_ingested(
      fixture.timeframe_with(None, []),
      bar_at(0, 101.0),
      emit,
    )
  let _tf2 = timeframe.sourcebar_ingested(tf1, bar_at(60, 103.0), emit)

  let assert Ok(first_snap) = process.receive(from: subject, within: 10)
  assert first_snap.working_databar == None
  assert dict.size(first_snap.databar_dict) == 1
  let assert Some(bar0) = first_snap.archived_databar
  assert bar0.idx == 0
  assert bar0.close == 101.0

  let assert Ok(second_snap) = process.receive(from: subject, within: 10)
  assert second_snap.working_databar == None
  assert dict.size(second_snap.databar_dict) == 2
  let assert Some(bar1) = second_snap.archived_databar
  assert bar1.idx == 1
  assert bar1.close == 103.0

  assert process.receive(from: subject, within: 10) == Error(Nil)
}

pub fn sourcebar_gate_rejected_bar_never_reaches_archive_emit_test() {
  let subject = process.new_subject()
  let forming =
    SourceBarOneMinute(
      timestamp: timestamp.from_unix_seconds(1_499_040_060),
      open: 100.0,
      high: 102.0,
      low: 99.0,
      close: 101.0,
      volume: 10,
      closed: Some(False),
    )
  assert timeframe.sourcebar_gate(forming)
    == Error(sourcebar.SourceBarRejectionNotClosed)
  assert process.receive(from: subject, within: 10) == Error(Nil)
}

pub fn desk_ingest_route_also_emits_at_archive_point_once_test() {
  let subject = process.new_subject()
  let emit = collect_into(subject)
  let broker_id = id.string_to_broker_id("broker-1")
  let sym = symbol.string_to_symbol("BTCUSD")
  let req = fn(bar) {
    desk_ingest.IngestRequest(
      broker_id: broker_id,
      symbol: sym,
      missing_broker: seed_broker(),
      sourcebar: bar,
    )
  }

  let forming =
    SourceBarOneMinute(
      timestamp: timestamp.from_unix_seconds(1_499_040_060),
      open: 100.0,
      high: 102.0,
      low: 99.0,
      close: 101.0,
      volume: 10,
      closed: Some(False),
    )
  let assert Error(desk_ingest.IngestErrorGateRejected(_)) =
    desk_ingest.ingest_sourcebar(Desk(dict.new()), req(forming), emit)
  assert process.receive(from: subject, within: 10) == Error(Nil)

  let assert Ok(desk1) =
    desk_ingest.ingest_sourcebar(Desk(dict.new()), req(bar_at(0, 101.0)), emit)
  let assert Ok(emitted) = process.receive(from: subject, within: 10)
  assert emitted.working_databar == None
  let assert Some(emitted_bar) = emitted.archived_databar
  assert emitted_bar.idx == 0
  let assert Ok(found_broker) = desk.get_broker(desk1, broker_id)
  let assert Ok(found_instrument) = broker.get_instrument(found_broker, sym)
  let assert Ok(in_desk_tf) =
    instrument.get_timeframe(found_instrument, interval.IntervalOneMinute)
  assert emitted == in_desk_tf
  assert process.receive(from: subject, within: 10) == Error(Nil)
}
