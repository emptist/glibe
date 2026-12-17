//// Phase 10 S4 — ETF export round-trip tests (`.planning/phases/10-dict-model/10-00-PLAN.md` §S4).
////
//// GDLTDD RED: written against the documented signatures while the bodies are
//// still `todo`. Three contracts are pinned: (1) every grade variant, the
//// nanosecond `Timestamp` and the `Float` prices survive a term round-trip;
//// (2) many frames concatenate and split back in order; (3) a truncated frame
//// and an IO failure are typed `Error`, not a crash; (4) the file boundary
//// writes once at exit and reads back newest-first → oldest-first by prepend.
////
//// Every list walk here is a tail-recursive prepend — the same shape as the
//// module's `read(..)`. No `list.map` (it hides a reverse and a second list), no
//// `reverse`, no `list.append` (owner 2026-12-05; R38 §5).
////
//// These are pure/boundary tests: the ETF codec is a runtime BIF, so no
//// hand-written codec is exercised and no third-party assertion is needed.

import gleam/bit_array
import gleam/option.{None}
import gleam/time/timestamp
import gleeunit
import glibe/api/sourcebar.{
  type SourceBar, SourceBarFifteenMinute, SourceBarFourHour, SourceBarOneDay,
  SourceBarOneHour, SourceBarOneMinute, SourceBarOneMonth, SourceBarOneWeek,
  SourceBarThirtyMinute, SourceBarThreeMinute,
}
import glibe/sourcebar_export

fn nanosecond_ts() -> timestamp.Timestamp {
  timestamp.from_unix_seconds_and_nanoseconds(1_704_171_600, 123_456_789)
}

fn one_of_each() -> List(SourceBar) {
  [
    SourceBarOneMinute(nanosecond_ts(), 10.0, 1000.0, 9.0, 10.5, 1000, None),
    SourceBarThreeMinute(nanosecond_ts(), 10.0, 1000.0, 9.0, 10.5, 1000, None),
    SourceBarFifteenMinute(nanosecond_ts(), 10.0, 1000.0, 9.0, 10.5, 1000, None),
    SourceBarThirtyMinute(nanosecond_ts(), 10.0, 1000.0, 9.0, 10.5, 1000, None),
    SourceBarOneHour(nanosecond_ts(), 10.0, 1000.0, 9.0, 10.5, 1000, None),
    SourceBarFourHour(nanosecond_ts(), 10.0, 1000.0, 9.0, 10.5, 1000, None),
    SourceBarOneDay(nanosecond_ts(), 10.0, 1000.0, 9.0, 10.5, 1000, None),
    SourceBarOneWeek(nanosecond_ts(), 10.0, 1000.0, 9.0, 10.5, 1000, None),
    SourceBarOneMonth(nanosecond_ts(), 10.0, 1000.0, 9.0, 10.5, 1000, None),
  ]
}

/// One frame in, the same bar out — every one of the nine variants. The grade
/// lives in the variant, so a term round-trip must preserve it with no wire
/// code and no reader-side grade hint (R13/R21). The nanosecond tail and the
/// Float precision are carried by the term, not recomputed (R27).
/// A single tail-recursive walk; each bar is checked in place, no output list.
pub fn all_nine_variants_round_trip_test() {
  check_each(one_of_each())
}

fn check_each(bars: List(SourceBar)) -> Nil {
  case bars {
    [] -> Nil
    [bar, ..rest] -> {
      let frame = sourcebar_export.sourcebar_to_etf(bar)
      let assert Ok(#(back, tail)) = sourcebar_export.etf_to_sourcebar(frame)
      assert tail == <<>>
      assert back == bar
      check_each(rest)
    }
  }
}

/// Frames concatenate with no delimiter beyond the 4-byte header, and the
/// reader recovers them in the same order. One pass, no `reverse`, no sort.
pub fn concatenated_frames_split_back_in_order_test() {
  let blob = frames_blob(one_of_each(), [])
  assert split_all(blob, []) == one_of_each()
}

fn frames_blob(bars: List(SourceBar), acc: List(BitArray)) -> BitArray {
  case bars {
    [] -> bit_array.concat(acc)
    [bar, ..rest] ->
      frames_blob(rest, [sourcebar_export.sourcebar_to_etf(bar), ..acc])
  }
}

fn split_all(bits: BitArray, acc: List(SourceBar)) -> List(SourceBar) {
  case bits {
    <<>> -> acc
    _ -> {
      let assert Ok(#(bar, rest)) = sourcebar_export.etf_to_sourcebar(bits)
      split_all(rest, [bar, ..acc])
    }
  }
}

/// A header that claims more bytes than the frame holds is a typed refusal,
/// not a crash deep inside `binary_to_term(..)` (R13).
pub fn truncated_frame_is_an_error_test() {
  let frame = sourcebar_export.sourcebar_to_etf(first_bar())
  let assert Ok(cut) = bit_array.slice(frame, 0, bit_array.byte_size(frame) - 1)
  assert sourcebar_export.etf_to_sourcebar(cut)
    == Error(sourcebar_export.EtfTruncatedFrame)
}

/// The file boundary: write a newest-first list once, read it back as
/// oldest-first by prepending each frame. This is the offline test path the
/// consumer uses (`glib/test/sourcebar_export_test.gleam:134-151`).
pub fn file_round_trip_reads_back_oldest_first_test() {
  let newest = first_bar()
  let older = case first_bar() {
    SourceBarOneMinute(_ts, o, h, l, c, v, closed) ->
      SourceBarOneMinute(
        timestamp.from_unix_seconds_and_nanoseconds(1_704_171_599, 987_654_321),
        o,
        h,
        l,
        c,
        v,
        closed,
      )
    other -> other
  }
  let path = "/tmp/glibe_s4_export_test.etf"
  let assert Ok(Nil) = sourcebar_export.export([newest, older], to: path)
  let assert Ok(read_back) = sourcebar_export.read(from: path)
  assert read_back == [older, newest]
}

fn first_bar() -> SourceBar {
  SourceBarOneMinute(nanosecond_ts(), 10.0, 12.0, 9.0, 11.0, 1000, None)
}

pub fn main() {
  gleeunit.main()
}
