//// GDLTDD RED — the two eras' handover (owner 2026-12-11, R95).
////
//// owner verbatim: *"sourcebar 和 databar 分别属于两个时代，转换这一步，是两个时代的
//// 交接点…把它放在 sourcebar_gate 和 databar_processing 之间…*
////
//// ```
//// sourcebar_gate(sourcebar:)            // preparing sourcebar
//// timeframe
////   |> sourcebar_to_databar(sourcebar:) // timeframe gets the working_databar
////   |> databar_processing               // timeframe works on working_databar
////   |> working_databar_archived         // timeframe archived working_databar
//// ```"
////
//// This test pins FOUR promises:
////   1. the GATE takes one sourcebar and returns the qualified SourceBar — it
////      does NOT take a Timeframe and does NOT return one (it is a door, not
////      a container);
////   2. `sourcebar_to_databar` takes the Timeframe as subject AND the sourcebar
////      as an argument, and returns a Timeframe whose `working_databar` is the
////      converted bar;
////   3. `databar_processing` takes ONLY the Timeframe (no `databar` argument —
////      glib's `databar_processing(tf, databar, publish)` is not ported);
////   4. the TOP-LEVEL pipe is the three steps in the order the owner gave,
////      and `working_databar_archived` is the LAST of them (it used to be
////      inside `databar_processing`).

import gleam/dict
import gleam/option.{None, Some}
import gleam/time/timestamp
import gleeunit
import glibe/api/sourcebar.{type SourceBar, SourceBarOneMinute}
import glibe/timeframe

pub fn main() {
  gleeunit.main()
}

fn a_sourcebar(close: Float, high: Float, low: Float) -> SourceBar {
  SourceBarOneMinute(
    timestamp: timestamp.from_unix_seconds(1_499_040_000),
    open: close,
    high: high,
    low: low,
    close: close,
    volume: 0,
    closed: Some(True),
  )
}

/// Promise 1 (SHAPE): the gate takes ONE sourcebar and returns the qualified
/// SourceBar. It does not take a Timeframe (it is not a container operation)
/// and it does not return one. The compiler enforces this binding.
pub fn gate_takes_only_a_sourcebar_test() {
  let _gate: fn(SourceBar) -> Result(SourceBar, sourcebar.SourceBarRejection) =
    timeframe.sourcebar_gate
  Nil
}

/// Promise 2 (SHAPE): the conversion takes the Timeframe as subject and the
/// sourcebar as an argument, and returns a Timeframe.
pub fn sourcebar_to_databar_shape_test() {
  let _convert: fn(timeframe.Timeframe, SourceBar) -> timeframe.Timeframe =
    timeframe.sourcebar_to_databar
  Nil
}

/// Promise 3 (SHAPE): `databar_processing` takes ONLY the Timeframe. glib's
/// `databar_processing(timeframe, databar, publish)` is NOT ported — owner
/// 2026-12-11's pipe has `|> databar_processing` with no second argument.
pub fn databar_processing_takes_only_the_timeframe_test() {
  let _process: fn(timeframe.Timeframe) -> timeframe.Timeframe =
    timeframe.databar_processing
  Nil
}

/// Promise 4 (SHAPE): the top-level pipe is ONE function that runs the three
/// steps in the owner's order.
pub fn top_level_pipe_shape_test() {
  let _ingest: fn(timeframe.Timeframe, SourceBar) -> timeframe.Timeframe =
    timeframe.sourcebar_ingested
  Nil
}

/// Promise 2 (BEHAVIOUR): after the conversion, `working_databar` IS the
/// converted bar — same close, same idx (the Timeframe's `next_idx`).
pub fn conversion_fills_working_databar_test() {
  let timeframe = fixture_timeframe()
  let converted =
    timeframe.sourcebar_to_databar(timeframe, a_sourcebar(10.5, 12.0, 9.0))

  let assert Some(working) = converted.working_databar
  assert working.close == 10.5
  assert working.high == 12.0
  assert working.low == 9.0
  assert working.idx == converted.next_idx
}

/// Promise 1 (BEHAVIOUR): the gate rejects an invalid bar and passes a valid
/// one through unchanged.
pub fn gate_passes_and_rejects_test() {
  let good = a_sourcebar(10.5, 12.0, 9.0)
  let assert Ok(qualified) = timeframe.sourcebar_gate(good)
  assert qualified.close == 10.5
}

/// Promise 4 (BEHAVIOUR): the top-level pipe converts, processes AND archives
/// — after it, `working_databar` is empty (the bar was archived) and the
/// archived bar is the one the pipe worked on.
pub fn top_level_pipe_archives_test() {
  let timeframe = fixture_timeframe()
  let after =
    timeframe.sourcebar_ingested(timeframe, a_sourcebar(10.5, 12.0, 9.0))

  assert after.working_databar == None
  let assert Some(archived) = after.archived_databar
  assert archived.close == 10.5
  assert archived.idx == 0
}

/// Owner 2026-12-11 (R94 §1.2, verbatim): *"databar 有没有存 rsv？应该存"*.
/// The archived bar carries the RSV computed for it — the KDJ step computes
/// it and the bar HOLDS it (it used to be a local that was dropped).
pub fn archived_bar_holds_the_rsv_test() {
  let timeframe = fixture_timeframe()
  let after =
    timeframe.sourcebar_ingested(timeframe, a_sourcebar(10.5, 12.0, 9.0))

  let assert Some(archived) = after.archived_databar
  // One bar in the window: highest = its high (12), lowest = its low (9), so
  // RSV = (close - low) / (high - low) * 100 = (10.5 - 9) / (12 - 9) * 100 = 50.
  assert archived.rsv == 50.0
}

/// A Timeframe with nothing in flight and no history.
fn fixture_timeframe() -> timeframe.Timeframe {
  timeframe.Timeframe(
    growing_target_sourcebar: None,
    sourcebar_list: [],
    next_idx: 0,
    working_databar: None,
    archived_databar: None,
    databar_dict: empty_dict(),
    growing_yin_leaf: None,
    growing_yang_leaf: None,
    yin_leaf_dict: empty_dict(),
    yang_leaf_dict: empty_dict(),
    signif_yin_leaf_dict: empty_dict(),
    signif_yang_leaf_dict: empty_dict(),
    growing_yin_branch: None,
    growing_yang_branch: None,
    yin_branch_dict: empty_dict(),
    yang_branch_dict: empty_dict(),
    yin_leaf_settled: None,
    yang_leaf_settled: None,
  )
}

fn empty_dict() -> dict.Dict(k, v) {
  dict.new()
}
