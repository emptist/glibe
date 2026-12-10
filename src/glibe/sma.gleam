//// The five simple moving averages, and the ONE place a series NAME becomes a
//// field. Implements `.planning/phases/02-domain-stream/02-02-PLAN.md` Task 3.
////
//// WHY THIS IS ITS OWN MODULE, AND WHY ITS ACCESSORS ARE `pub` (owner
//// 2026-11-23, and the glib design it copies):
////
//// Frozen glib `sma.gleam:6-7` says it outright: *"sma_of / set_sma_of / size_of
//// are the only three places a name becomes a field; each is one case over the
//// five windows."* — the translation from a `SmaSeries` name to the field it
//// names lives HERE and nowhere else, and the accessors are `pub` so that any
//// module can read a NAMED series.
////
//// This matters because a `SmaSeries` selection that only ONE module can see
//// is a selection that does not exist for the others. When the five series
//// were added (2026-11-23) the accessors lived inside `timeframe.gleam` as
//// PRIVATE functions, so no other module could read `sma_small` / `sma_large`
//// / `sma_huge` at all — the only series a view or a strategy module could
//// reach was `sma_tiny`, the one it could hard-code. That is exactly the
//// failure mode owner named: *"本来应该使用其他 sma 的地方，他可能全部是用
//// sma_tiny"*. The fix is not to guess which series each place should use
//// (that is a design question per consumer), but to make the NAME-to-field
//// translation OPEN so no consumer is forced onto `sma_tiny`.
////
//// R50 (one module, one ownership relation): this module reads the five SMA
//// fields of `DataBar` and the window sizes of `IndicatorNumbers`, and writes
//// the five SMA fields. It depends on `databar.gleam` and `config.gleam` only
//// — both of which import no engine module — so there is no cycle.
////
//// R19 status (2026-11-23): the three accessors are filled — `sma_of`
//// `set_sma_of` `size_of` — one case over the five windows each, ported from
//// frozen glib `sma.gleam:18-48`. `sma_stream` / `sma_series` came with the
//// module (the O(1) recurrence the five series and KDJ's M share).
////
//// THE TESTS ARE PROVEN TO BITE (owner 2026-11-23: *"GDLTDD 是非常有效的，
//// 能限制 AI 的缺陷"*). `test/sma_test.gleam` was written AFTER the bodies —
//// a GDLTDD slip — so it was proven by MUTATION instead: four deliberate
//// defects were injected one at a time and each was caught.
////   1. `sma_of` reading `SmaSmall` as `sma_medium`   → 5 failures
////   2. `set_sma_of` writing `SmaLarge` onto `sma_tiny` → 5 failures
////   3. `size_of` reading `SmaMedium`'s window as Small → 3 failures
////   4. `sma_of` degraded to "always reads sma_tiny"    → 5 failures
////      (the exact shape of the defect this module's split removed)
//// Baseline with no defect: 102 passed / 1 failure (the pre-existing Phase 03
//// `app_shape_test.from_event` todo). Every mutation run cleared `build/dev`
//// first — an incremental build served a stale binary once and nearly made a
//// mutation look like a false pass.
////
//// PHASE 10 / S1 (owner 2026-11-28, `DICT-REFACTOR-ANALYSIS:60-65`): the
//// settled bars are `Dict(Int, DataBar)` keyed by `DataBar.idx`. The O(1)
//// recurrence is unchanged — the previous mean is read at `working_databar.idx - 1`
//// and the leaving value at `working_databar.idx - size`.

import gleam/dict.{type Dict}
import gleam/int
import gleam/option.{type Option, None, Some}
import glibe/config.{
  type IndicatorNumbers, type SmaSeries, SmaHuge, SmaLarge, SmaMedium, SmaSmall,
  SmaTiny,
}
import glibe/databar.{type DataBar, DataBar}

/// Read the named SMA series off a bar. The one place a `SmaSeries` name
/// becomes a field (glib `sma.sma_of:18-26`).
///
/// READER: anything that needs a NAMED series — `timeframe.indicator` (which
/// writes them and picks the Bollinger centre), and later a view that draws
/// the week line (`SmaSmall`) or a strategy module that takes `SmaLarge` /
/// `SmaHuge` as a feature. The accessors are `pub` so no consumer has to
/// re-implement the case, which would be a second answer to one question
/// (R47).
pub fn sma_of(databar: DataBar, name: SmaSeries) -> Float {
  // Frozen glib `sma.sma_of:18-26`: one case over the five windows, each
  // reading its OWN field. No fallback and no default arm — a third
  // constructor fails the compile rather than silently reading another series.
  case name {
    SmaTiny -> databar.sma_tiny
    SmaSmall -> databar.sma_small
    SmaMedium -> databar.sma_medium
    SmaLarge -> databar.sma_large
    SmaHuge -> databar.sma_huge
  }
}

/// Write the named SMA series onto a bar, returning the copy (glib
/// `sma.set_sma_of:29-37`).
///
/// WRITER: `timeframe.indicator`, once per bar per series.
pub fn set_sma_of(databar: DataBar, name: SmaSeries, value: Float) -> DataBar {
  // Frozen glib `sma.set_sma_of:29-37`: one case over the five windows, each
  // writing its OWN field and copying the rest of the bar unchanged.
  case name {
    SmaTiny -> DataBar(..databar, sma_tiny: value)
    SmaSmall -> DataBar(..databar, sma_small: value)
    SmaMedium -> DataBar(..databar, sma_medium: value)
    SmaLarge -> DataBar(..databar, sma_large: value)
    SmaHuge -> DataBar(..databar, sma_huge: value)
  }
}

/// This series' window, in bars (glib `sma.size_of:40-48`).
///
/// READER: `timeframe.indicator` (the window each series streams over, and the
/// window the Bollinger σ spans — which is the SELECTED centre's own window,
/// glib `bollinger.gleam:165`).
pub fn size_of(settings: IndicatorNumbers, name: SmaSeries) -> Int {
  // Frozen glib `sma.size_of:40-48`: one case over the five windows, each
  // reading its OWN window size.
  case name {
    SmaTiny -> settings.sma_tiny_window_size
    SmaSmall -> settings.sma_small_window_size
    SmaMedium -> settings.sma_medium_window_size
    SmaLarge -> settings.sma_large_window_size
    SmaHuge -> settings.sma_huge_window_size
  }
}

/// The streaming mean over ANY raw field — the one recurrence that carries
/// every moving average in the engine (glib `sma.sma:60-89`).
///
/// `raw_of` reads the value to average off a `databar`, `read_mean` reads the
/// carried mean off a settled `databar` (the previous databar's own result),
/// `write_mean` writes the new mean onto the `working_databar`. The mean IS
/// invertible: add the arriving value, subtract the one that left — no
/// `read_mean` of an array, no walk over the window.
///
/// Used by the five SMA series (raw = close) and by KDJ's M (raw = k), so one
/// function does both. A `databar` carries the carried mean; the dict is read
/// only for the two bars the recurrence needs — the previous one and, on a
/// full window, the one leaving.
///
/// Phase 10 S1: `databar_dict` holds the settled bars keyed by idx and does NOT
/// include `working_databar`; `size` includes the databar in hand.
/// The previous bar is `working_databar.idx - 1`; the leaving bar is
/// `working_databar.idx - size` (DICT-REFACTOR-ANALYSIS:60,62). Both idx
/// expressions are exactly the list version's head / split-tail positions.
///
/// Owner 2026-12-09 (R93 §3.3): this is the THIN ADAPTER — the arithmetic is
/// the pure `sma_value`; the history (the previous bar, the leaving bar, how
/// many bars are settled) is read HERE, at the one layer that knows about the
/// dict, and handed over as values. The three branches are the same ones
/// `sma_value` has, so the numbers do not move.
pub fn sma_stream(
  working_databar: DataBar,
  previous_databar: Option(DataBar),
  settled_count: Int,
  databar_dict: Dict(Int, DataBar),
  size: Int,
  raw_of: fn(DataBar) -> Float,
  read_mean: fn(DataBar) -> Float,
  write_mean: fn(DataBar, Float) -> DataBar,
) -> DataBar {
  let arriving_close = raw_of(working_databar)
  case previous_databar {
    // Nothing settled (or a span of one): the mean is the databar's own value.
    None -> write_mean(working_databar, arriving_close)
    Some(previous_databar) -> {
      // `settled_count` is how many bars are already settled — the caller
      // counts them (owner 2026-12-09: *"模块之外也不应该需要 dict.size 之类的
      // 东西…function 参数设计好就可以直接传递需要的东西"*).
      // The LEAVING bar (the one dropping out of a full window) is still read
      // from the dict: it is further back than the previous bar, and the
      // window's own definition needs it (R93 §3.1.1 class B).
      let leaving_value = case
        dict.get(databar_dict, working_databar.idx - size)
      {
        Ok(leaving_databar) -> Some(raw_of(leaving_databar))
        // Unreachable while idx is continuous from 0 with no gaps and every
        // archived bar is keyed by its own idx. `sma_value` falls back to the
        // previous mean in that case — the same fallback this function used
        // before the split, so the numbers do not move (core §7: a broken
        // invariant shows up as a wrong mean, not a crash).
        Error(_) -> None
      }
      write_mean(
        working_databar,
        sma_value(
          arriving_close,
          Some(read_mean(previous_databar)),
          settled_count,
          leaving_value,
          size,
        ),
      )
    }
  }
}

/// The SMA series: a moving average of `close`, written to the named window.
/// A thin wrapper over `sma_stream` that binds the SMA series' accessors, so
/// the caller reads as before (glib `sma.sma_series:94-108`).
///
/// WRITER: `indicator.indicator` — once per bar, once per series (five calls).
pub fn sma_series(
  working_databar: DataBar,
  previous_databar: Option(DataBar),
  settled_count: Int,
  databar_dict: Dict(Int, DataBar),
  settings: IndicatorNumbers,
  name: SmaSeries,
) -> DataBar {
  sma_stream(
    working_databar,
    previous_databar,
    settled_count,
    databar_dict,
    size_of(settings, name),
    fn(databar) { databar.close },
    fn(databar) { sma_of(databar, name) },
    fn(databar, sma_value) { set_sma_of(databar, name, sma_value) },
  )
}

/// The ONE pure SMA computation for all five series: the O(1) add-arriving /
/// subtract-leaving mean, expressed over the raw values it actually needs.
/// No `DataBar`, no `Dict`, no `Timeframe`, no `SmaSeries` name — the caller
/// extracts these five values and does the write-back on its own side (owner
/// 2026-12-08: *"具体计算的函数不需要知道timeframe，甚至不需要知道working_databar"*).
///
/// The five arguments are exactly what `sma_stream` reads for ANY series:
///   `arriving`      — this bar's `close`;
///   `previous_mean` — the settled bar at idx-1's carried mean for the series,
///                     absent when nothing is settled yet;
///   `settled_count` — `dict.size` of the settled bars (stands in for the
///                     window while it is not yet full);
///   `leaving`       — the close of the bar at idx-window dropping out of a
///                     full window, absent during warm-up;
///   `window`        — the series' window size in bars.
///
/// One pure function, five thin `calc_sma_*` steps in `timeframe.gleam` call it
/// with different windows and different write-back fields. The three branches
/// mirror `sma_stream` line for line, so the layered form is arithmetically
/// identical to the black-box form (pinned by `test/glibe/sma_step_test.gleam`).
pub fn sma_value(
  arriving: Float,
  previous_mean: Option(Float),
  settled_count: Int,
  leaving: Option(Float),
  window: Int,
) -> Float {
  case previous_mean {
    // Nothing settled: the mean is this bar's own close.
    None -> arriving
    Some(prev) ->
      case settled_count >= window {
        // Fewer settled than the span: divide by databars held, no leaving.
        False -> {
          let divisor = int.to_float(settled_count)
          { divisor *. prev +. arriving } /. { divisor +. 1.0 }
        }
        // Full window: add arriving, subtract the bar that left. `sma_stream`
        // falls back to the previous mean when the leaving bar is missing.
        True -> {
          let divisor = int.to_float(window)
          let leaving_value = case leaving {
            Some(value) -> value
            None -> prev
          }
          { divisor *. prev +. arriving -. leaving_value } /. divisor
        }
      }
  }
}
