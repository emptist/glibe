//// Offline export of the standard `SourceBar` stream — implements Phase 10 S4
//// (`.planning/phases/10-dict-model/10-00-PLAN.md` §S4, owner 2026-12-05).
////
//// WHAT THIS MODULE OWNS: the `SourceBar` ↔ ETF-file boundary. It writes a
//// `Timeframe.sourcebar_list` to one file and reads that file back into a
//// `List(SourceBar)` for the offline tests. It reads the list only when a
//// caller hands it over; it never reads or writes a `Timeframe` itself, never
//// touches `sourcebar_gate(..)`, and never computes an indicator (R39/R50).
////
//// WHEN THE WRITE HAPPENS: ONCE, at system exit — NOT per bar and NOT in
//// `sourcebar_gate(..)`. Owner 2026-12-05 (verbatim): *"ETF格式导出你是计划采用
//// 跟随sourcebar_gate() 逐个导出？不是最后系统退出时一次性导出？"*. The gate
//// stays a pure domain door (`Timeframe → Result(Timeframe, Rejection)`, R33/R39);
//// file IO is a side effect and cannot live there. `sourcebar_list` is only the
//// record the gate conses "saving for potential offline use"
//// (RULINGS:4562-4565); this module is that use.
////
//// THE CONSUMER ALREADY EXISTS: `glib/test/sourcebar_export_test.gleam:57-151`
//// reads exported vault files back through `read_payload` → `feed_all` in the
//// offline tests. Owner 2026-12-05 (verbatim): *"赶紧写啊，怎么没使用者，你不看
//// glib吗？离线数据在频繁测试中当然要用到的"*. AI had read RULINGS:4566-4567
//// "落码等真实离线导出消费方出现" as "wait for a new business module" and used
//// that to delay this work — that reading is retracted (R89).
////
//// FORMAT — DIFFERENT FROM glib: glib's `sourcebar_export.gleam` writes a JSON
//// positional array and carries three generations of codec fallback.
//// glibe writes **ETF (Erlang External Term Format), one term per bar**
//// (RULINGS:4457/4470). Two `@external` lines reach `erlang:term_to_binary` /
//// `binary_to_term(..)`; there is no codec, no dependency on grade-on-the-wire,
//// no parser. Owner 2026-12-05 (verbatim): *"现在 glibe要用 ETF 导出，跟glib
//// json文件不一样"*. The nine grade variants, the nanosecond `Timestamp` and
//// every `Float` survive a term round-trip byte-for-byte (R38 measured 73B/bar).
////
//// FRAMING, NOT CODEC: each ETF term is prefixed with a 4-byte big-endian byte
//// length so a reader can split one file into many bars with O(1) per frame.
//// The header marks a boundary only — it changes no byte inside the term, so
//// the "zero codec" ruling (RULINGS:4460-4464) still holds. The file is written
//// in `sourcebar_list` order (newest-first) with no `reverse` and no sort; the
//// output side does not impose an order (RULINGS:4475-4476). A reader that
//// wants oldest-first prepends each bar as it reads it.

import gleam/bit_array
import glibe/api/sourcebar.{type SourceBar}
import simplifile

/// Why an ETF frame could not be read back. One constructor per real failure;
/// a failure with no consumer has no constructor (R26). Adding one makes every
/// incomplete `case` a compile error (R13).
pub type EtfError {
  /// The frame's 4-byte length header does not match the bytes available —
  /// the file is truncated or the reader lost frame alignment.
  EtfTruncatedFrame
  /// The file could not be written or read at the given path.
  EtfFileError
}

/// One framed ETF term: 4-byte big-endian byte length, then the term.
@external(erlang, "erlang", "term_to_binary")
fn term_to_binary(term: a) -> BitArray

/// The term inside one frame. Gleam checks the Gleam-side use; the runtime
/// checks that the bytes really are a term (`binary_to_term(..)` errors on junk).
@external(erlang, "erlang", "binary_to_term")
fn binary_to_term(bits: BitArray) -> a

/// Encode ONE SourceBar into ONE framed ETF term. The grade is its variant,
/// the date is an absolute nanosecond `Timestamp`, the prices are `Float`s —
/// all three are carried by the term itself, so no wire code, no field and no
/// decoder is needed to tell them apart (R13/R21/R27). The 4-byte header is a
/// boundary marker, not an encoding of the bar.
pub fn sourcebar_to_etf(sourcebar: SourceBar) -> BitArray {
  let body = term_to_binary(sourcebar)
  let size = bit_array.byte_size(body)
  <<size:size(32)-big, body:bits>>
}

/// Decode ONE framed ETF term into a SourceBar and the unread tail. Returning
/// the tail is what lets a reader split a whole file into frames without
/// reading it all first; the caller folds over the tail until it is empty.
/// `Error(EtfTruncatedFrame)` when the header overruns the available bits.
/// The body is decoded by the runtime `binary_to_term(..)`; it is written by this
/// module, so a non-SourceBar term is not a case the file can produce (R26).
pub fn etf_to_sourcebar(
  frame: BitArray,
) -> Result(#(SourceBar, BitArray), EtfError) {
  case frame {
    <<size:size(32)-big, body:bits-size(size * 8), rest:bits>> ->
      Ok(#(binary_to_term(body), rest))
    _ -> Error(EtfTruncatedFrame)
  }
}

/// Write a whole `sourcebar_list` to ONE file at system exit. Called ONCE, not
/// from `sourcebar_gate(..)`. The list is written in the order handed over — no
/// `reverse`, no sort (RULINGS:4475-4476). `Error(EtfFileError)` on IO failure.
/// READS: the handed-over list. WRITES: the file at `path` (R47).
pub fn export(
  sourcebar_list: List(SourceBar),
  to path: String,
) -> Result(Nil, EtfError) {
  case simplifile.write_bits(to: path, bits: <<>>) {
    Error(_) -> Error(EtfFileError)
    Ok(Nil) -> append_each(sourcebar_list, to: path)
  }
}

/// One tail-recursive pass, frames appended in the handed-over order. No
/// `list.map`, no `reverse`, no `list.append` — each step is O(1) IO.
fn append_each(
  bars: List(SourceBar),
  to path: String,
) -> Result(Nil, EtfError) {
  case bars {
    [] -> Ok(Nil)
    [bar, ..rest] ->
      case simplifile.append_bits(to: path, bits: sourcebar_to_etf(bar)) {
        Error(_) -> Error(EtfFileError)
        Ok(Nil) -> append_each(rest, to: path)
      }
  }
}

/// Read a whole exported file back into a `List(SourceBar)`. Each frame is
/// prepended as it is read, so a newest-first file becomes an oldest-first
/// list — the order a sequential feed expects. The reader contains no
/// `reverse` and no `list.append` (R38 §5). `Error(_)` on truncation or IO
/// failure.
pub fn read(from path: String) -> Result(List(SourceBar), EtfError) {
  case simplifile.read_bits(from: path) {
    Error(_) -> Error(EtfFileError)
    Ok(bits) -> read_each(bits, [])
  }
}

fn read_each(
  bits: BitArray,
  acc: List(SourceBar),
) -> Result(List(SourceBar), EtfError) {
  case bits {
    <<>> -> Ok(acc)
    _ ->
      case etf_to_sourcebar(bits) {
        Error(e) -> Error(e)
        Ok(#(bar, rest)) -> read_each(rest, [bar, ..acc])
      }
  }
}
