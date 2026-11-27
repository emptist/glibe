//// The LIVE feed work: the input side of the ONE App's `command.stream`.
//// Rewritten in Phase 08 from the official `command.stream` boundary.
////
//// This is the INPUT boundary's work function, bound by `mutate.initial()`
//// into `command.stream(work, tag)`. plushie owns the emitting process: this
//// code fetches real Binance klines, filters out ones already seen, and emits
//// each new bar as a typed `BarArrived` straight into `mutate.apply`.
////
//// WHY THE FILTER IS PURE AND SEPARATE: `newer_than` takes a boundary and a
//// batch and returns only bars strictly newer than it, so a test pins the
//// "frequent read, finite accept" rule (BRIEF) with real timestamps and no
//// network. The `Option(Timestamp)` boundary is carried as a recursion
//// argument — no mutable state, no ETS, no process dictionary.
////
//// R33: history and live are ONE stream. The seed window and the polled
//// batches use the same emit path; only the boundary changes. A fetch failure
//// is logged and retried — never a fallback to synthetic bars (owner
//// 2026-11-25: "老老实实做数据源连接获取真实时数据").

import gleam/dynamic.{type Dynamic}
import gleam/erlang/process
import gleam/int
import gleam/io
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/order
import gleam/time/duration
import gleam/time/timestamp.{type Timestamp}
import glibe/api/sourcebar.{type SourceBar}
import glibe/api/symbol.{to_string as symbol_to_string}
import glibe/app/input.{BarArrived}
import glibe/app/model.{type ChartKey}
import glibe/binance/rest

/// On the BEAM a `Dynamic` IS the term — the stdlib's private `cast` is the
/// erlang identity BIF. The payload is a typed `BarArrived`; no codec, no
/// parser, no string (core §0). This is the output side of the one boundary.
@external(erlang, "gleam_stdlib", "identity")
fn to_dynamic(value: anything) -> Dynamic

/// The stream work bound by `engine.init` into `command.stream`. It keeps the
/// Uses the pure water-mark functions (`newer_than` / `advance_boundary`): each
/// typed `BarArrived` goes straight into `mutate.apply`, which reads it by
/// `stream_tag`.
pub fn stream(key: ChartKey) -> fn(fn(Dynamic) -> Nil) -> Dynamic {
  fn(emit) {
    let boundary = case
      rest.fetch_klines(
        symbol_to_string(key.symbol),
        key.interval,
        startup_window,
      )
    {
      Error(error) -> {
        io.println_error(
          "live feed startup fetch failed: " <> rest.describe_error(error),
        )
        None
      }
      Ok(window) -> {
        list.each(window, fn(bar) {
          emit(to_dynamic(BarArrived(key: key, sourcebar: bar)))
        })
        io.println("LIVE seed " <> describe_live(list.length(window), None))
        advance_boundary(window, None)
      }
    }
    stream_from(emit, key, boundary)
  }
}

/// Poll loop: emit only water-mark-fresh bars.
/// The water-mark is a recursion argument; a failed fetch is logged and retried
/// with the boundary unchanged — never a synthetic fallback (R33).
fn stream_from(
  emit: fn(Dynamic) -> Nil,
  key: ChartKey,
  boundary: Option(Timestamp),
) -> Dynamic {
  process.sleep(poll_interval_ms)
  case
    rest.fetch_klines(symbol_to_string(key.symbol), key.interval, poll_window)
  {
    Error(error) -> {
      io.println_error("live feed fetch failed: " <> rest.describe_error(error))
      stream_from(emit, key, boundary)
    }
    Ok(batch) -> {
      let fresh = newer_than(batch, boundary)
      list.each(fresh, fn(bar) {
        emit(to_dynamic(BarArrived(key: key, sourcebar: bar)))
      })
      case fresh {
        [] -> Nil
        _ -> io.println("LIVE " <> describe_live(list.length(fresh), boundary))
      }
      stream_from(emit, key, advance_boundary(fresh, boundary))
    }
  }
}

/// Milliseconds between polls. Binance's one-minute kline closes each minute;
/// polling faster only re-reads the still-open bar. Ten seconds gives a new
/// closed bar promptly without hammering the public endpoint.
const poll_interval_ms: Int = 10_000

/// How many bars the startup window pulls to seed a visible chart.
const startup_window: Int = 60

/// How many bars each poll pulls (newest few, to survive a missed minute).
const poll_window: Int = 3

/// Only bars whose timestamp is strictly after `boundary` pass. `None` means
/// nothing has been seen yet, so the whole batch passes. The result keeps the
/// batch's own order (Binance returns oldest-first), so injection stays in
/// chronological order. Pure — no IO, no clock, no mutation.
pub fn newer_than(
  bars: List(SourceBar),
  boundary: Option(Timestamp),
) -> List(SourceBar) {
  case boundary {
    None -> bars
    Some(b) ->
      list.filter(bars, fn(bar) {
        timestamp.compare(bar.timestamp, b) == order.Gt
      })
  }
}

/// The next boundary after injecting `bars`: the newest timestamp among the
/// accepted bars, or the old boundary when nothing new arrived. Pure.
pub fn advance_boundary(
  bars: List(SourceBar),
  boundary: Option(Timestamp),
) -> Option(Timestamp) {
  list.fold(bars, boundary, fn(current, bar) {
    case current {
      None -> Some(bar.timestamp)
      Some(b) ->
        case timestamp.compare(bar.timestamp, b) {
          order.Gt -> Some(bar.timestamp)
          _ -> current
        }
    }
  })
}

/// A one-line, human-readable summary of a real fetch turn: how many real
/// bars were emitted and the newest bar's UTC+8 wall-clock time. Pure so a
/// test can pin the format; the stream calls it with the actual count and
/// boundary to make a running feed visibly show live data arriving.
pub fn describe_live(count: Int, boundary: Option(Timestamp)) -> String {
  let head = int.to_string(count) <> " real bars"
  case boundary {
    None -> head
    Some(newest) ->
      head
      <> ", newest "
      <> timestamp.to_rfc3339(newest, duration.seconds(8 * 3600))
  }
}
