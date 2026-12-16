//// <**human: 我在你的 instrument.gleam 发现引用数据源的数据源内部sourcebar
//// 类型，说明你没有按照设计做。
//// 按照设计，数据源数据类型是不得进入系统内部的，在数据源模块完成向标准SourceBar
//// 对应interval变体的转换，进入系统instrument module内部的必须是glibe 标准的
//// SourceBar变体，你现在的实现是错误的，混乱的，必然导致严重bug的。
//// 这个问题，你需要单独报告 issue，并且先简单评估一下，到底有多少地方出现这样的错
//// 误影响哪些地方，是否需要在做下一步类型改换之前完成纠正。**>
//// One instrument and the timeframes it holds. Implements
//// `.planning/BRIEF.md`.
////
//// R50 (owner, verbatim, review of `desk.gleam`): *"should be in its own
//// file"* on this type and on `get_timeframe(..)` / `put_timeframe(..)`; and
//// *"what? you ask a desk to do the things that should be done by the
//// instrument? are you mad?"* — reading and writing a timeframe is THIS
//// module's work, not `Desk`'s.
////
//// READS: `Interval`, `Timeframe`, `SourceBar`.
//// WRITES: `Instrument.timeframes` — the ONE Dict this level holds.
////
//// BOUNDARY (owner 2026-11-30): only standard `SourceBar` variants enter
//// this module — "只有标准SourceBar的变体可以进入instrument和timeframe等
//// 内部部门". A data source's own bar (`ib/sourcebar.IbSourceBar`) is
//// transformed in ITS OWN module by `to_sourcebar(..)` before it gets here.
//// This module therefore imports no provider module and composes no grade:
//// the former `compose_ib_realtime_bar` nine-arm dispatch was the error
//// owner ordered corrected (it hardcoded every grade and leaked IB's native
//// type into the system). See `docs/ISSUE-2026-11-30-sourcebar-conversion-audit.md`.
//// `get_timeframe(..)` reads the timeframe under an interval key;
//// `put_timeframe(..)` writes the recomputed one back under that key. Both
//// take an `Instrument` as their subject, never a `Desk`. A missing key
//// is `Nil` (core §6 / R37); see `id.gleam`.
////
//// R23 / R37: identity lives in the holder's Dict key. ONE dictionary,
//// not two; no composite string key, no `list.find`. The `Interval` is the
//// key here and is NOT a field of `Timeframe` — *"你的左手不知道他是左还是
//// 右"*. The `Symbol` naming this instrument is the key in
//// `Broker.instruments` (R22) and is not stored here either.
////
//// WHY THIS MODULE HOLDS NO COMPOSITION (corrected 2026-11-30). The
//// former design dispatched ONE arriving IB five-second bar by the
//// `Interval` key to one of nine `five_second_to_*` functions here. Owner
//// ruled that wrong on two counts: (1) those functions compose IB's OWN
//// type into IB's OWN larger type and belong in `ib/sourcebar.gleam` (R50,
//// *"even if it is called, it should be defined in its belonging to
//// module"*), and (2) an IB native type must never be read inside
//// `instrument`. So the nine-arm dispatch is GONE. IB's module now composes
//// five seconds → `IbSourceBarOneHour` etc. and transforms the result with
//// its own `to_sourcebar(..)`; only the resulting standard `SourceBar` reaches
//// this layer. `Instrument` keeps what it uniquely owns: the
//// `Dict(Interval, Timeframe)` read / write pair.
////
//// THE TARGET INTERVAL IS NEVER A FIELD. `Timeframe.growing_target_sourcebar`
//// is an `Option(SourceBar)` and the bar's variant IS its interval —
//// `SourceBarOneHour` and friends. That is why adding this field does NOT
//// give a `Timeframe` an `interval` field: the period is in the type, not
//// in the record (owner: *"校服就是变体，通过类型即可知道是什么"*). The
//// `Interval` here is only the Dict key selecting which `Timeframe` to read
//// or write (R23 / R37); it is not a claim about any bar's grade.
////
//// R65 §3 / R69 §3 (owner *"谁，在哪里，生成 timeframe？"*): THIS is the
//// birth point of a `Timeframe`. `timeframe_at(..)` reads `Instrument.timeframes`
//// under the `Interval` key and, on a miss, writes the `Timeframe`
//// constructor directly at the point of need (R64 — the constructor IS the
//// birth, no `new`); `put_timeframe(..)` writes the recomputed one back under the
//// same key in the same step (R50). No type changes: `growing_target_sourcebar`
//// stays a `Timeframe` field, `sourcebar_gate(..)` stays in `timeframe.gleam`
//// (R70/R71). The same rule is applied one level up (`desk.broker_at(..)`,
//// `broker.instrument_at(..)`).
////
//// R19 status: 3 bodies filled — `timeframe_at(..)` (RED→GREEN via
//// `test/runtime_publish_test.gleam`) and `get_timeframe(..)` / `put_timeframe(..)`
//// (the Dict read / write pair). Pinned by `instrument_timeframes_round_trip_test`
//// in `test/glibe_test.gleam`. No `todo` remains here.

import gleam/dict.{type Dict}
import gleam/option.{None}
import glibe/api/interval.{type Interval}
import glibe/timeframe.{type Timeframe, Timeframe}

/// One instrument: the thing traded, owned by one broker under one name.
/// It stores its timeframes and nothing about its own identity.
pub type Instrument {
  Instrument(timeframes: Dict(Interval, Timeframe))
}

/// READ down: the timeframe under this interval key.
pub fn get_timeframe(
  instrument: Instrument,
  interval: Interval,
) -> Result(Timeframe, Nil) {
  let Instrument(timeframes) = instrument
  dict.get(timeframes, interval)
}

/// READ down, with the birth of an empty holder on a miss: the timeframe
/// under this interval key, or a fresh `Timeframe` written directly here
/// (R64 — no `new`). It is only a READ of `Instrument.timeframes`;
/// `put_timeframe(..)` in the same step writes the recomputed one back (R50).
/// The record is the same empty holder the tests build in `test/fixture.gleam`
/// — no field is invented here, and no settings field exists (R46).
pub fn timeframe_at(instrument: Instrument, interval: Interval) -> Timeframe {
  case get_timeframe(instrument, interval) {
    Ok(timeframe) -> timeframe
    Error(Nil) ->
      Timeframe(
        growing_target_sourcebar: None,
        // Phase 10 S2: the qualified-bar record starts empty (gate conses).
        sourcebar_list: [],
        working_databar: None,
        // R93 §3: nothing archived yet, so no bar is held.
        archived_databar: None,
        // Phase 10 S1: settled bars are a Dict keyed by DataBar.idx; the empty
        // holder is `dict.new()` (DICT-REFACTOR-ANALYSIS:48-51).
        databar_dict: dict.new(),
        growing_yin_leaf: None,
        growing_yang_leaf: None,
        yin_leaf_dict: dict.new(),
        yang_leaf_dict: dict.new(),
        signif_yin_leaf_dict: dict.new(),
        signif_yang_leaf_dict: dict.new(),
        growing_yin_branch: None,
        growing_yang_branch: None,
        yin_branch_dict: dict.new(),
        yang_branch_dict: dict.new(),
        yin_leaf_settled: None,
        yang_leaf_settled: None,
      )
  }
}

/// WRITE: the recomputed timeframe back under this interval key.
pub fn put_timeframe(
  instrument: Instrument,
  interval: Interval,
  timeframe: Timeframe,
) -> Instrument {
  let Instrument(timeframes) = instrument
  Instrument(dict.insert(timeframes, interval, timeframe))
}
