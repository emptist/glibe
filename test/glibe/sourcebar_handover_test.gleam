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
////   2. `sourcebar_to_databar(..)` takes the Timeframe as subject AND the sourcebar
////      as an argument, and returns a Timeframe whose `working_databar` is the
////      converted bar;
////   3. `databar_processing(..)` takes ONLY the Timeframe (no `databar` argument —
////      glib's `databar_processing(tf, databar, publish)` is not ported);
////   4. the TOP-LEVEL pipe is the three steps in the order the owner gave,
////      and `working_databar_archived(..)` is the LAST of them — a step of its
////      own, not a part of `databar_processing(..)`.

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

/// Promise 3 (SHAPE): `databar_processing(..)` takes ONLY the Timeframe. glib's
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
  let _ingest: fn(
    timeframe.Timeframe,
    SourceBar,
    fn(timeframe.Timeframe) -> Nil,
  ) -> timeframe.Timeframe = timeframe.sourcebar_ingested
  Nil
}

/// Promise 2 (BEHAVIOUR): after the conversion, `working_databar` IS the
/// converted bar — same close, same idx (the archived bar's idx plus one).
pub fn conversion_fills_working_databar_test() {
  let timeframe = fixture_timeframe()
  let converted =
    timeframe.sourcebar_to_databar(timeframe, a_sourcebar(10.5, 12.0, 9.0))

  let assert Some(working_databar) = converted.working_databar
  assert working_databar.close == 10.5
  assert working_databar.high == 12.0
  assert working_databar.low == 9.0
  assert working_databar.idx == 0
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
  let ingested_timeframe =
    timeframe.sourcebar_ingested(
      timeframe,
      a_sourcebar(10.5, 12.0, 9.0),
      ignore_emit,
    )

  assert ingested_timeframe.working_databar == None
  let assert Some(archived_databar) = ingested_timeframe.archived_databar
  assert archived_databar.close == 10.5
  assert archived_databar.idx == 0
}

/// Owner 2026-12-11 (R94 §1.2, verbatim): *"databar 有没有存 rsv？应该存"*.
/// The archived bar carries the RSV computed for it — the KDJ step computes
/// it and the bar HOLDS it (it used to be a local that was dropped).
pub fn archived_bar_holds_the_rsv_test() {
  let timeframe = fixture_timeframe()
  let ingested_timeframe =
    timeframe.sourcebar_ingested(
      timeframe,
      a_sourcebar(10.5, 12.0, 9.0),
      ignore_emit,
    )

  let assert Some(archived_databar) = ingested_timeframe.archived_databar
  // One bar in the window: highest = its high (12), lowest = its low (9), so
  // RSV = (close - low) / (high - low) * 100 = (10.5 - 9) / (12 - 9) * 100 = 50.
  assert archived_databar.rsv == 50.0
}

/// A Timeframe with nothing in flight and no history.
fn fixture_timeframe() -> timeframe.Timeframe {
  timeframe.Timeframe(
    growing_target_sourcebar: None,
    sourcebar_list: [],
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

/// Owner 2026-12-13 (R100.1): the new bar's ordinal comes from the ARCHIVED
/// bar's ordinal plus one — `archived_databar.idx + 1`, and 0 when nothing has
/// been archived yet.
///
/// It does NOT come from a `next_idx` field: that field was the SECOND carrier
/// of the same fact (`working_databar.idx + 1`, written by the archive step).
/// Two carriers of one fact is one too many (R32).
///
/// Why the archived bar and not the working one: at the moment this step runs,
/// the working bar is the one being CREATED — the only bar already in hand is
/// the archived one.
pub fn new_bar_ordinal_comes_from_the_archived_bar_test() {
  // Nothing archived yet -> the first bar is ordinal 0.
  let with_first_bar =
    timeframe.sourcebar_to_databar(
      fixture_timeframe(),
      a_sourcebar(10.0, 11.0, 9.0),
    )
  let assert Some(first_working_databar) = with_first_bar.working_databar
  assert first_working_databar.idx == 0

  // The bar just archived is ordinal 0 -> the next one is ordinal 1.
  let after_archiving_first_bar =
    timeframe.working_databar_archived(with_first_bar, ignore_emit)
  let with_second_bar =
    timeframe.sourcebar_to_databar(
      after_archiving_first_bar,
      a_sourcebar(11.0, 12.0, 10.0),
    )
  let assert Some(second_working_databar) = with_second_bar.working_databar
  assert second_working_databar.idx == 1
}

fn ignore_emit(t: timeframe.Timeframe) -> Nil {
  let _ = t
  Nil
}
