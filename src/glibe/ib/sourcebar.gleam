//// IB's OWN external source bar, and the ONLY place IB's period is changed.
//// Implements `.planning/phases/11-ib-sourcebar/11-00-PLAN.md`.
////
//// OFFICIAL DOCUMENTATION SURVEY (2026-11-30, owner ordered "看 ib 文档").
//// Two IB paths are distinct and MUST NOT be conflated:
//// - REALTIME: `reqRealTimeBars` "will create an active subscription that will
////   return a single bar in real time every five seconds ... can only be used
////   with a bar size of 5 seconds"; EClientSocket: "Currently, only 5 seconds
////   bars are provided". This is why `IbSourceBarFiveSecond` exists.
//// - HISTORICAL: IB serves many periods. The official "Valid Bar Sizes" list
////   (`interactivebrokers.com/docs/tws-api/doc/md/historical-bars`, and the
////   v9.72 page `interactivebrokers.github.io/tws-api/historical_bars.html`)
////   contains TWENTY-ONE sizes, not one:
////     1 secs, 5 secs, 10 secs, 15 secs, 30 secs,
////     1 min, 2 mins, 3 mins, 5 mins, 10 mins, 15 mins, 20 mins, 30 mins,
////     1 hour, 2 hours, 3 hours, 4 hours, 8 hours,
////     1 day, 1 week, 1 month.
////   Every one of them is a legitimate `IbSourceBar` variant. Defining only
////   `IbSourceBarFiveSecond` was an incomplete implementation, not an IB fact.
////   All TWENTY-ONE are declared below (owner: "ib自定义类型，你没有定义
////   完整，要看ib文档来补齐").
////
//// DOWNLOAD LIMIT PER PERIOD — EVERY period is bounded; none is unlimited.
//// The official table (same page, columns "Max Second / Day / Week / Month /
//// Year Duration") is quoted here in full. "1 secs" supports ONLY 2000 S and
//// no longer unit ({Not Supported}); every other size is bounded as below.
//// The page states: "the maximum allowed duration in Seconds for 5 second
//// bars is 86400 S" — i.e. a request for more than one day of five-second
//// bars must be split into D (days) increments.
////
////   Bar Size   | Max Second | Max Day | Max Week | Max Month | Max Year
////   -----------+------------+---------+----------+-----------+---------
////   1 secs     | 2000 S     | --      | --       | --        | --
////   5 secs     | 86400 S    | 365 D   | 52 W     | 12 M      | 68 Y
////   10 secs    | 86400 S    | 365 D   | 52 W     | 12 M      | 68 Y
////   15 secs    | 86400 S    | 365 D   | 52 W     | 12 M      | 68 Y
////   30 secs    | 86400 S    | 365 D   | 52 W     | 12 M      | 68 Y
////   1 min      | 86400 S    | 365 D   | 52 W     | 12 M      | 68 Y
////   2 mins     | 86400 S    | 365 D   | 52 W     | 12 M      | 68 Y
////   3 mins     | 86400 S    | 365 D   | 52 W     | 12 M      | 68 Y
////   5 mins     | 86400 S    | 365 D   | 52 W     | 12 M      | 68 Y
////   10 mins    | 86400 S    | 365 D   | 52 W     | 12 M      | 68 Y
////   15 mins    | 86400 S    | 365 D   | 52 W     | 12 M      | 68 Y
////   20 mins    | 86400 S    | 365 D   | 52 W     | 12 M      | 68 Y
////   30 mins    | 86400 S    | 365 D   | 52 W     | 12 M      | 68 Y
////   1 hour     | 86400 S    | 365 D   | 52 W     | 12 M      | 68 Y
////   2 hours    | 86400 S    | 365 D   | 52 W     | 12 M      | 68 Y
////   3 hours    | 86400 S    | 365 D   | 52 W     | 12 M      | 68 Y
////   4 hours    | 86400 S    | 365 D   | 52 W     | 12 M      | 68 Y
////   8 hours    | 86400 S    | 365 D   | 52 W     | 12 M      | 68 Y
////   1 day      | 86400 S    | 365 D   | 52 W     | 12 M      | 68 Y
////   1M (1 month)| 86400 S   | 365 D   | 52 W     | 12 M      | 68 Y
////   1W (1 week) | 86400 S   | 365 D   | 52 W     | 12 M      | 68 Y
////
//// Further official limits (`md/market-data-limitations`): bars of 30 seconds
//// or less older than six months are unavailable; identical requests within
//// 15 seconds, six or more requests for the same Contract/Exchange/Tick Type
//// within two seconds, and more than 60 requests in any ten minutes are
//// pacing violations. These constrain request orchestration, not this type.
////
//// FIELD ELEMENTS are official too (`historical-bars` callback samples:
//// `bar.time(), bar.open(), bar.high(), bar.low(), bar.close(), bar.volume(),
//// bar.count(), bar.wap()`): eight fields, preserved on EVERY variant
//// (owner: "即便暂时没有用到，也不要丢失").
////
//// CLOSED IS `None` FOR EVERY IB BAR — measured, not assumed. The official
//// eight fields contain NO closed/completed/finished flag; `historicalDataEnd`
//// marks the END OF A REQUEST, not one bar. Owner 2026-11-30: "并不是所有的
//// 数据源都有明确的特别字段来判别，对于没有特别字段的，当然这个option就是
//// 没有啦". So `to_sourcebar(..)` fills `closed: None` — never a fabricated Bool.
////
//// CLOSURE BOUNDARY CONTRACT (22-14, R115.2; `timeframe.sourcebar_gate` accepts
//// `None` and refuses only `Some(False)` because `None` = flag absent):
//// - `reqRealTimeBars` delivers one COMPLETED 5s bar per push (official doc
////   https://www.interactivebrokers.com/docs/tws-api/doc/md/5-second-bars).
////   Only `accumulate` output from a boundary arrival is a completed target
////   period (`accumulate` emits on the next bucket's first 5s bar and keeps
////   that bar as the new growing bucket).
//// - `reqHistoricalData` with `keepUpToDate = false` delivers a one-time batch
////   terminated by `historicalDataEnd` (official doc
////   https://interactivebrokers.github.io/tws-api/historical_bars.html). With
////   `keepUpToDate = true`, `historicalDataUpdate` delivers *"updates of the
////   most recent partial five-second bar"* — UNFINISHED snapshots. Because
////   `to_sourcebar` cannot mark IB `closed` as `Some(False)` honestly, adapters
////   wired in 22-11c MUST NOT feed `historicalDataUpdate` partial snapshots
////   straight into `timeframe.sourcebar_ingested(..)`: they must compose/accumulate them to
////   period completion in provider space first (or carry explicit unclosed
////   marking when that adapter contract is designed).
////
//// TRANSFORM vs COMPOSE — two DIFFERENT jobs, never merged (owner 2026-11-30):
//// - "转化" (transform) = `to_sourcebar(..)` below: ONE just-arrived `IbSourceBar`
////   variant becomes the matching standard `SourceBar` variant, immediately,
////   one-to-one. It lives HERE, in the data-source module: "什么模块从外部
////   数据源获得数据，谁就做这件事…只有glibe里面对接数据源的模块做标准化
////   转换转化".
//// - "合成" (compose) = `accumulate(..)` below: accumulate arriving
////   five-second IB bars into ONE LARGER IB VARIANT (`IbSourceBarOneHour`
////   etc.), then hand it to `to_sourcebar(..)`. Owner: "ib自己的数据类型合成
////   自己的数据类型，是因为其他自定义各变体向标准变体的转换必须存在".
////   The composed product is IB's OWN type, NOT a standard `SourceBar` —
////   that was the 2026-11-30 bug this file now corrects.
////
//// BOUNDARY: only standard `SourceBar` variants enter `instrument` /
//// `timeframe`. This module's `to_sourcebar(..)` is that door; `instrument` no
//// longer imports `IbSourceBar`. Composition of standard small bars into
//// standard large bars is `instrument`'s separate job — the two composition
//// steps are distinct and are never mixed.
////
//// The full official URLs, the 21-barSize table and the per-period download
//// limits above were surveyed 2026-11-30; see
//// `docs/ISSUE-2026-11-30-ib-sourcebar-incomplete.md` and
//// `docs/DESIGN-2026-11-30-ib-sourcebar.md`.
////
//// NAMING (owner, verbatim): *"基本的构成是 来源+bar名称+时间跨度，是一贯
//// 的"*. `IbSourceBarOneMinute` = source `Ib` + IB's own bar word
//// `SourceBar` + the span `OneMinute`, exactly like
//// `BinanceKlineOneHour`. The `Ib` prefix says whose bar it is.
////
//// R19 status (2026-11-30): 21 variants declared; `to_sourcebar(..)` fills all
//// 21 cases; `accumulate(..)` composes IB variants for the nine periods. Pinned by
//// `test/ib_sourcebar_test.gleam`. No `todo` remains here.
////
//// IMPLEMENTATION STATUS (owner 2026-11-30: *"功能不全，并非一下子都要做全，
//// 但要在文档中注明哪些功能目前实现不全，并且在代码中，先写出骨架，留待以后
//// 填充。骨架的写作方式，以不影响系统正常运行为准"*). The system runs today on
//// Binance alone; NOTHING outside `test/` imports this module. What is and is
//// not implemented here, stated exactly:
//// - IMPLEMENTED: the 21 official `IbSourceBar` variants; `to_sourcebar(..)`
////   (transform) for all 21; the `accumulate(..)` composition for the nine periods;
////   the official DOWNLOAD LIMITS as code values (`ib_download_limits(..)` below),
////   so the limits are DEFINED in this module, not merely described in prose;
////   and the official REALTIME SUBSCRIPTION parameters (`IbRealtimeWhatToShow`
////   four values + their wire spellings, the five-second interval, and the
////   60-per-600s pacing), so the push type / interval are DEFINED here and a
////   caller never guesses them (owner 2026-11-30, phase 13).
//// - NOT IMPLEMENTED (skeleton only): the real historical-data download
////   (`reqHistoricalData` / wire subscription), the barSize→wire spelling, the
////   pacing/request throttling, and the real `reqRealTimeBars` socket wiring
////   (`subscribe_realtime_bars(..)`). These are left as EMPTY-BODY skeletons ON
////   PURPOSE. Owner 2026-11-30, verbatim: *"要保留warnings，但是他不会影响你
////   编译运行的，如果用 warnings-as-error 才会不能编译，两者是有区别的。也就是说
////   当你想要知道哪些地方要改要补充的时候，你可以用那个wae开关，否则你可以不用。
////   最终产品当然要用的。开发过程中不影响。但是如果你全部加上下划线 _ 那就麻烦了，
////   你不知道哪里有缺损。"*
////   Measured 2026-11-30: a `todo` body (an empty `{}` is normalised to `todo`
////   by `gleam format`) gives `Todo found` + unused-argument WARNINGS; plain
////   `gleam build` / `gleam test` still compile and run (exit 0), only
////   `build --warnings-as-errors` fails. Those warnings are the signal that
////   marks WHERE work remains — so parameters are NOT `_`-prefixed and the
////   bodies are NOT filled with a fake `Error`. Each skeleton body is written
////   as `todo as "SKELETON: <gap> — owner 2026-11-30"`: MEASURED — Gleam prints
////   that label verbatim in the `Todo found` warning (source line underlined),
////   and `gleam format` leaves the long label byte-for-byte intact, so
////   `gleam build 2>&1 | grep SKELETON` lists exactly the deliberate gaps and
////   distinguishes them from real errors such as `Unused imported module`
////   (which carry no `SKELETON` label). WAE is the switch a developer turns on
////   to list the gaps; the FINAL product must be WAE-green, but a development
////   skeleton may be red. The system still runs: nothing outside `test/` calls
////   this module, and Binance is the sole live source (owner: *"我们目前可以
////   不用ib数据，仅靠Binance也能让系统正常运转"*).

import gleam/float
import gleam/option.{type Option, None, Some}
import gleam/time/timestamp.{type Timestamp}
import glibe/api/interval
import glibe/api/sourcebar.{type SourceBar}

/// One IB bar, in IB's own shape. Twenty-one constructors, one per official
/// barSize (realtime five seconds + twenty historical sizes). All carry the
/// SAME eight official fields in the SAME order, so a reader writes
/// `ib_sourcebar.close` without matching the variant. The variant IS the
/// period; no field names one (R13 / R21).
pub type IbSourceBar {
  IbSourceBarOneSecond(
    time: Timestamp,
    open: Float,
    high: Float,
    low: Float,
    close: Float,
    volume: Int,
    wap: Float,
    count: Int,
  )
  IbSourceBarFiveSecond(
    time: Timestamp,
    open: Float,
    high: Float,
    low: Float,
    close: Float,
    volume: Int,
    wap: Float,
    count: Int,
  )
  IbSourceBarTenSecond(
    time: Timestamp,
    open: Float,
    high: Float,
    low: Float,
    close: Float,
    volume: Int,
    wap: Float,
    count: Int,
  )
  IbSourceBarFifteenSecond(
    time: Timestamp,
    open: Float,
    high: Float,
    low: Float,
    close: Float,
    volume: Int,
    wap: Float,
    count: Int,
  )
  IbSourceBarThirtySecond(
    time: Timestamp,
    open: Float,
    high: Float,
    low: Float,
    close: Float,
    volume: Int,
    wap: Float,
    count: Int,
  )
  IbSourceBarOneMinute(
    time: Timestamp,
    open: Float,
    high: Float,
    low: Float,
    close: Float,
    volume: Int,
    wap: Float,
    count: Int,
  )
  IbSourceBarTwoMinute(
    time: Timestamp,
    open: Float,
    high: Float,
    low: Float,
    close: Float,
    volume: Int,
    wap: Float,
    count: Int,
  )
  IbSourceBarThreeMinute(
    time: Timestamp,
    open: Float,
    high: Float,
    low: Float,
    close: Float,
    volume: Int,
    wap: Float,
    count: Int,
  )
  IbSourceBarFiveMinute(
    time: Timestamp,
    open: Float,
    high: Float,
    low: Float,
    close: Float,
    volume: Int,
    wap: Float,
    count: Int,
  )
  IbSourceBarTenMinute(
    time: Timestamp,
    open: Float,
    high: Float,
    low: Float,
    close: Float,
    volume: Int,
    wap: Float,
    count: Int,
  )
  IbSourceBarFifteenMinute(
    time: Timestamp,
    open: Float,
    high: Float,
    low: Float,
    close: Float,
    volume: Int,
    wap: Float,
    count: Int,
  )
  IbSourceBarTwentyMinute(
    time: Timestamp,
    open: Float,
    high: Float,
    low: Float,
    close: Float,
    volume: Int,
    wap: Float,
    count: Int,
  )
  IbSourceBarThirtyMinute(
    time: Timestamp,
    open: Float,
    high: Float,
    low: Float,
    close: Float,
    volume: Int,
    wap: Float,
    count: Int,
  )
  IbSourceBarOneHour(
    time: Timestamp,
    open: Float,
    high: Float,
    low: Float,
    close: Float,
    volume: Int,
    wap: Float,
    count: Int,
  )
  IbSourceBarTwoHour(
    time: Timestamp,
    open: Float,
    high: Float,
    low: Float,
    close: Float,
    volume: Int,
    wap: Float,
    count: Int,
  )
  IbSourceBarThreeHour(
    time: Timestamp,
    open: Float,
    high: Float,
    low: Float,
    close: Float,
    volume: Int,
    wap: Float,
    count: Int,
  )
  IbSourceBarFourHour(
    time: Timestamp,
    open: Float,
    high: Float,
    low: Float,
    close: Float,
    volume: Int,
    wap: Float,
    count: Int,
  )
  IbSourceBarEightHour(
    time: Timestamp,
    open: Float,
    high: Float,
    low: Float,
    close: Float,
    volume: Int,
    wap: Float,
    count: Int,
  )
  IbSourceBarOneDay(
    time: Timestamp,
    open: Float,
    high: Float,
    low: Float,
    close: Float,
    volume: Int,
    wap: Float,
    count: Int,
  )
  IbSourceBarOneWeek(
    time: Timestamp,
    open: Float,
    high: Float,
    low: Float,
    close: Float,
    volume: Int,
    wap: Float,
    count: Int,
  )
  IbSourceBarOneMonth(
    time: Timestamp,
    open: Float,
    high: Float,
    low: Float,
    close: Float,
    volume: Int,
    wap: Float,
    count: Int,
  )
}

/// This provider's ONE transform into the internal standard bar (R28).
/// It takes ONLY IB's own bar — the period comes from its variant, never a
/// caller's `Interval` that could disagree (R13). The nine IB sizes the
/// system's nine intervals can hold map one-to-one to those standard variants;
/// `closed` is `None` because IB's eight official fields have no closed flag.
/// SourceBar has NO ordinal field (owner 2026-12-05): IB's wire has no glibe
/// global ordinal; the count is the archived bar's idx plus one.
/// The other twelve sizes (all second grades plus 2/5/10/20 minutes and
/// 2/3/8 hours) have NO standard counterpart — the system's closed set is the
/// nine `Interval`s — so they are refused with `Error(Nil)` here, not smuggled
/// into a wrong standard variant. Failure carries no further reason (core §6).
/// Every one of the 21 constructors is named: a 22nd is a compile error (R13).
pub fn to_sourcebar(ib_sourcebar: IbSourceBar) -> Result(SourceBar, Nil) {
  let time = ib_sourcebar.time
  let open = ib_sourcebar.open
  let high = ib_sourcebar.high
  let low = ib_sourcebar.low
  let close = ib_sourcebar.close
  let volume = ib_sourcebar.volume
  case ib_sourcebar {
    IbSourceBarOneMinute(..) ->
      Ok(sourcebar.SourceBarOneMinute(
        timestamp: time,
        open:,
        high:,
        low:,
        close:,
        volume:,
        closed: None,
      ))
    IbSourceBarThreeMinute(..) ->
      Ok(sourcebar.SourceBarThreeMinute(
        timestamp: time,
        open:,
        high:,
        low:,
        close:,
        volume:,
        closed: None,
      ))
    IbSourceBarFifteenMinute(..) ->
      Ok(sourcebar.SourceBarFifteenMinute(
        timestamp: time,
        open:,
        high:,
        low:,
        close:,
        volume:,
        closed: None,
      ))
    IbSourceBarThirtyMinute(..) ->
      Ok(sourcebar.SourceBarThirtyMinute(
        timestamp: time,
        open:,
        high:,
        low:,
        close:,
        volume:,
        closed: None,
      ))
    IbSourceBarOneHour(..) ->
      Ok(sourcebar.SourceBarOneHour(
        timestamp: time,
        open:,
        high:,
        low:,
        close:,
        volume:,
        closed: None,
      ))
    IbSourceBarFourHour(..) ->
      Ok(sourcebar.SourceBarFourHour(
        timestamp: time,
        open:,
        high:,
        low:,
        close:,
        volume:,
        closed: None,
      ))
    IbSourceBarOneDay(..) ->
      Ok(sourcebar.SourceBarOneDay(
        timestamp: time,
        open:,
        high:,
        low:,
        close:,
        volume:,
        closed: None,
      ))
    IbSourceBarOneWeek(..) ->
      Ok(sourcebar.SourceBarOneWeek(
        timestamp: time,
        open:,
        high:,
        low:,
        close:,
        volume:,
        closed: None,
      ))
    IbSourceBarOneMonth(..) ->
      Ok(sourcebar.SourceBarOneMonth(
        timestamp: time,
        open:,
        high:,
        low:,
        close:,
        volume:,
        closed: None,
      ))
    // The twelve sizes with no standard counterpart: refused, never
    // smuggled into a wrong standard variant (R13 — the nine intervals are
    // a closed set).
    IbSourceBarOneSecond(..) -> Error(Nil)
    IbSourceBarFiveSecond(..) -> Error(Nil)
    IbSourceBarTenSecond(..) -> Error(Nil)
    IbSourceBarFifteenSecond(..) -> Error(Nil)
    IbSourceBarThirtySecond(..) -> Error(Nil)
    IbSourceBarTwoMinute(..) -> Error(Nil)
    IbSourceBarFiveMinute(..) -> Error(Nil)
    IbSourceBarTenMinute(..) -> Error(Nil)
    IbSourceBarTwentyMinute(..) -> Error(Nil)
    IbSourceBarTwoHour(..) -> Error(Nil)
    IbSourceBarThreeHour(..) -> Error(Nil)
    IbSourceBarEightHour(..) -> Error(Nil)
  }
}

// The synthesis: ONE arriving IB bar into ONE growing IB bar of the target
// period. The target period is a VALUE (`interval.Interval`), not nine
// hand-copied function names (R102: one name per concept — the nine old
// names were the nine `Interval` variants copied by hand).
//
// The growing bar is IB's OWN bar of the TARGET period — its variant says
// the period (R13 / R21) — so the door `to_sourcebar(..)` can take it (R108:
// the IB bar is IB's shape; the standard bar is the system's view; the door
// is where the two meet). The first arrival OPENS the period: its values are
// re-typed into the target variant. A later arrival inside the period
// MERGES into it: the first open is kept, the high is the largest, the low
// is the smallest, the close is the latest, the volume is the sum, and
// wap / count are the latest. An arrival ON the boundary CLOSES the period:
// the whole grown bar is emitted AND the arriving boundary bar opens the
// next period's growing value (it is the next period's FIRST five-second
// bar — `time` is the bar's start per TWS `realtimeBar`, so dropping it or
// resetting growing to `None` loses the next bucket's open and first 5s).
//
// Gleam cannot build a variant generically — a constructor takes its fields
// one by one — so each of the nine system periods has its own branch below.
// That price is paid ONCE, in these two functions, and it is not spread over
// nine names.
pub fn accumulate(
  growing_ib_sourcebar: Option(IbSourceBar),
  arriving_ib_sourcebar: IbSourceBar,
  target_interval: interval.Interval,
) -> #(Option(IbSourceBar), Option(IbSourceBar)) {
  case growing_ib_sourcebar {
    None -> #(
      None,
      Some(first_ib_sourcebar(arriving_ib_sourcebar, target_interval)),
    )
    Some(growing_ib_sourcebar) ->
      case
        interval.sourcebar_closed(target_interval, arriving_ib_sourcebar.time)
      {
        True -> #(
          Some(growing_ib_sourcebar),
          Some(first_ib_sourcebar(arriving_ib_sourcebar, target_interval)),
        )
        False -> #(
          None,
          Some(merged_ib_sourcebar(
            growing_ib_sourcebar,
            arriving_ib_sourcebar,
            target_interval,
          )),
        )
      }
  }
}

// The period's FIRST bar: the arriving bar's own values, re-typed into the
// target period's variant. Nothing is merged — there is no earlier bar.
fn first_ib_sourcebar(
  arriving_ib_sourcebar: IbSourceBar,
  target_interval: interval.Interval,
) -> IbSourceBar {
  case target_interval {
    interval.IntervalOneMinute ->
      IbSourceBarOneMinute(
        time: arriving_ib_sourcebar.time,
        open: arriving_ib_sourcebar.open,
        high: arriving_ib_sourcebar.high,
        low: arriving_ib_sourcebar.low,
        close: arriving_ib_sourcebar.close,
        volume: arriving_ib_sourcebar.volume,
        wap: arriving_ib_sourcebar.wap,
        count: arriving_ib_sourcebar.count,
      )
    interval.IntervalThreeMinute ->
      IbSourceBarThreeMinute(
        time: arriving_ib_sourcebar.time,
        open: arriving_ib_sourcebar.open,
        high: arriving_ib_sourcebar.high,
        low: arriving_ib_sourcebar.low,
        close: arriving_ib_sourcebar.close,
        volume: arriving_ib_sourcebar.volume,
        wap: arriving_ib_sourcebar.wap,
        count: arriving_ib_sourcebar.count,
      )
    interval.IntervalFifteenMinute ->
      IbSourceBarFifteenMinute(
        time: arriving_ib_sourcebar.time,
        open: arriving_ib_sourcebar.open,
        high: arriving_ib_sourcebar.high,
        low: arriving_ib_sourcebar.low,
        close: arriving_ib_sourcebar.close,
        volume: arriving_ib_sourcebar.volume,
        wap: arriving_ib_sourcebar.wap,
        count: arriving_ib_sourcebar.count,
      )
    interval.IntervalThirtyMinute ->
      IbSourceBarThirtyMinute(
        time: arriving_ib_sourcebar.time,
        open: arriving_ib_sourcebar.open,
        high: arriving_ib_sourcebar.high,
        low: arriving_ib_sourcebar.low,
        close: arriving_ib_sourcebar.close,
        volume: arriving_ib_sourcebar.volume,
        wap: arriving_ib_sourcebar.wap,
        count: arriving_ib_sourcebar.count,
      )
    interval.IntervalOneHour ->
      IbSourceBarOneHour(
        time: arriving_ib_sourcebar.time,
        open: arriving_ib_sourcebar.open,
        high: arriving_ib_sourcebar.high,
        low: arriving_ib_sourcebar.low,
        close: arriving_ib_sourcebar.close,
        volume: arriving_ib_sourcebar.volume,
        wap: arriving_ib_sourcebar.wap,
        count: arriving_ib_sourcebar.count,
      )
    interval.IntervalFourHour ->
      IbSourceBarFourHour(
        time: arriving_ib_sourcebar.time,
        open: arriving_ib_sourcebar.open,
        high: arriving_ib_sourcebar.high,
        low: arriving_ib_sourcebar.low,
        close: arriving_ib_sourcebar.close,
        volume: arriving_ib_sourcebar.volume,
        wap: arriving_ib_sourcebar.wap,
        count: arriving_ib_sourcebar.count,
      )
    interval.IntervalOneDay ->
      IbSourceBarOneDay(
        time: arriving_ib_sourcebar.time,
        open: arriving_ib_sourcebar.open,
        high: arriving_ib_sourcebar.high,
        low: arriving_ib_sourcebar.low,
        close: arriving_ib_sourcebar.close,
        volume: arriving_ib_sourcebar.volume,
        wap: arriving_ib_sourcebar.wap,
        count: arriving_ib_sourcebar.count,
      )
    interval.IntervalOneWeek ->
      IbSourceBarOneWeek(
        time: arriving_ib_sourcebar.time,
        open: arriving_ib_sourcebar.open,
        high: arriving_ib_sourcebar.high,
        low: arriving_ib_sourcebar.low,
        close: arriving_ib_sourcebar.close,
        volume: arriving_ib_sourcebar.volume,
        wap: arriving_ib_sourcebar.wap,
        count: arriving_ib_sourcebar.count,
      )
    interval.IntervalOneMonth ->
      IbSourceBarOneMonth(
        time: arriving_ib_sourcebar.time,
        open: arriving_ib_sourcebar.open,
        high: arriving_ib_sourcebar.high,
        low: arriving_ib_sourcebar.low,
        close: arriving_ib_sourcebar.close,
        volume: arriving_ib_sourcebar.volume,
        wap: arriving_ib_sourcebar.wap,
        count: arriving_ib_sourcebar.count,
      )
  }
}

// The period's MERGED bar: the growing bar and the arriving bar, combined
// and re-typed into the target period's variant. The first open is kept, the
// high is the largest of the two, the low is the smallest, the close is the
// arriving one, the volume is the sum, and wap / count are the arriving ones
// (the arriving bar is the later fact about all three).
fn merged_ib_sourcebar(
  growing_ib_sourcebar: IbSourceBar,
  arriving_ib_sourcebar: IbSourceBar,
  target_interval: interval.Interval,
) -> IbSourceBar {
  let high = float.max(growing_ib_sourcebar.high, arriving_ib_sourcebar.high)
  let low = float.min(growing_ib_sourcebar.low, arriving_ib_sourcebar.low)
  let volume = growing_ib_sourcebar.volume + arriving_ib_sourcebar.volume
  case target_interval {
    interval.IntervalOneMinute ->
      IbSourceBarOneMinute(
        time: growing_ib_sourcebar.time,
        open: growing_ib_sourcebar.open,
        high: high,
        low: low,
        close: arriving_ib_sourcebar.close,
        volume: volume,
        wap: arriving_ib_sourcebar.wap,
        count: arriving_ib_sourcebar.count,
      )
    interval.IntervalThreeMinute ->
      IbSourceBarThreeMinute(
        time: growing_ib_sourcebar.time,
        open: growing_ib_sourcebar.open,
        high: high,
        low: low,
        close: arriving_ib_sourcebar.close,
        volume: volume,
        wap: arriving_ib_sourcebar.wap,
        count: arriving_ib_sourcebar.count,
      )
    interval.IntervalFifteenMinute ->
      IbSourceBarFifteenMinute(
        time: growing_ib_sourcebar.time,
        open: growing_ib_sourcebar.open,
        high: high,
        low: low,
        close: arriving_ib_sourcebar.close,
        volume: volume,
        wap: arriving_ib_sourcebar.wap,
        count: arriving_ib_sourcebar.count,
      )
    interval.IntervalThirtyMinute ->
      IbSourceBarThirtyMinute(
        time: growing_ib_sourcebar.time,
        open: growing_ib_sourcebar.open,
        high: high,
        low: low,
        close: arriving_ib_sourcebar.close,
        volume: volume,
        wap: arriving_ib_sourcebar.wap,
        count: arriving_ib_sourcebar.count,
      )
    interval.IntervalOneHour ->
      IbSourceBarOneHour(
        time: growing_ib_sourcebar.time,
        open: growing_ib_sourcebar.open,
        high: high,
        low: low,
        close: arriving_ib_sourcebar.close,
        volume: volume,
        wap: arriving_ib_sourcebar.wap,
        count: arriving_ib_sourcebar.count,
      )
    interval.IntervalFourHour ->
      IbSourceBarFourHour(
        time: growing_ib_sourcebar.time,
        open: growing_ib_sourcebar.open,
        high: high,
        low: low,
        close: arriving_ib_sourcebar.close,
        volume: volume,
        wap: arriving_ib_sourcebar.wap,
        count: arriving_ib_sourcebar.count,
      )
    interval.IntervalOneDay ->
      IbSourceBarOneDay(
        time: growing_ib_sourcebar.time,
        open: growing_ib_sourcebar.open,
        high: high,
        low: low,
        close: arriving_ib_sourcebar.close,
        volume: volume,
        wap: arriving_ib_sourcebar.wap,
        count: arriving_ib_sourcebar.count,
      )
    interval.IntervalOneWeek ->
      IbSourceBarOneWeek(
        time: growing_ib_sourcebar.time,
        open: growing_ib_sourcebar.open,
        high: high,
        low: low,
        close: arriving_ib_sourcebar.close,
        volume: volume,
        wap: arriving_ib_sourcebar.wap,
        count: arriving_ib_sourcebar.count,
      )
    interval.IntervalOneMonth ->
      IbSourceBarOneMonth(
        time: growing_ib_sourcebar.time,
        open: growing_ib_sourcebar.open,
        high: high,
        low: low,
        close: arriving_ib_sourcebar.close,
        volume: volume,
        wap: arriving_ib_sourcebar.wap,
        count: arriving_ib_sourcebar.count,
      )
  }
}

/// Why an IB data-source operation is not available yet. One constructor per
/// not-yet-implemented capability (R13); a filled-in body will return one of
/// these through its `Result`. It is declared now so the skeleton SIGNATURES are
/// already the real ones — filling a body later changes no caller's type.
pub type IbNotImplemented {
  /// The real TWS / gateway historical-data download is not wired yet.
  HistoricalDownloadNotWired
  /// The barSize→wire spelling for a TWS request is not written yet.
  BarSizeWireSpellingNotWired
  /// The pacing / request throttling orchestration is not written yet.
  PacingNotWired
}

/// ONE official barSize and the maximum span a single request may ask for,
/// exactly as IB's "Max Second / Day / Week / Month / Year Duration" table
/// (`md/historical-bars`, surveyed 2026-11-30). `maximum_year_duration: None`
/// means the official table marks every longer unit `{Not Supported}` — 1 secs
/// supports ONLY 2000 seconds. A value here is a DEFINITION in this module, not
/// prose a future downloader would have to re-read from a comment.
pub type IbDownloadLimit {
  IbDownloadLimit(
    bar_size: IbBarSize,
    maximum_second_duration: Int,
    maximum_day_duration: Option(Int),
    maximum_week_duration: Option(Int),
    maximum_month_duration: Option(Int),
    maximum_year_duration: Option(Int),
  )
}

/// IB's own barSize vocabulary for a REQUEST (as opposed to `IbSourceBar`, the
/// bar that comes back). The official "Valid Bar Sizes" set is 21 (owner:
/// "ib自定义类型，你没有定义完整，要看ib文档来补齐"); a tenth spelling here is a
/// compile error in `ib_download_limits(..)` (R13). Wire spellings ("1 secs") are
/// adapter data and are deliberately NOT constructors (R21).
pub type IbBarSize {
  IbBarSizeOneSecond
  IbBarSizeFiveSecond
  IbBarSizeTenSecond
  IbBarSizeFifteenSecond
  IbBarSizeThirtySecond
  IbBarSizeOneMinute
  IbBarSizeTwoMinute
  IbBarSizeThreeMinute
  IbBarSizeFiveMinute
  IbBarSizeTenMinute
  IbBarSizeFifteenMinute
  IbBarSizeTwentyMinute
  IbBarSizeThirtyMinute
  IbBarSizeOneHour
  IbBarSizeTwoHour
  IbBarSizeThreeHour
  IbBarSizeFourHour
  IbBarSizeEightHour
  IbBarSizeOneDay
  IbBarSizeOneWeek
  IbBarSizeOneMonth
}

/// The official per-barSize download limits, as ONE total table over the closed
/// `IbBarSize` set (R13). 1 secs is the lone exception: 2000 S and no longer
/// unit; every other size is 86400 S / 365 D / 52 W / 12 M / 68 Y. READS no
/// runtime state; WRITES nothing. The future download implementation consumes
/// THIS table to split a request, so the limit cannot drift from the code.
pub fn ib_download_limits() -> List(IbDownloadLimit) {
  let standard = fn(bar_size) {
    IbDownloadLimit(
      bar_size:,
      maximum_second_duration: 86_400,
      maximum_day_duration: Some(365),
      maximum_week_duration: Some(52),
      maximum_month_duration: Some(12),
      maximum_year_duration: Some(68),
    )
  }
  [
    IbDownloadLimit(
      bar_size: IbBarSizeOneSecond,
      maximum_second_duration: 2000,
      maximum_day_duration: None,
      maximum_week_duration: None,
      maximum_month_duration: None,
      maximum_year_duration: None,
    ),
    standard(IbBarSizeFiveSecond),
    standard(IbBarSizeTenSecond),
    standard(IbBarSizeFifteenSecond),
    standard(IbBarSizeThirtySecond),
    standard(IbBarSizeOneMinute),
    standard(IbBarSizeTwoMinute),
    standard(IbBarSizeThreeMinute),
    standard(IbBarSizeFiveMinute),
    standard(IbBarSizeTenMinute),
    standard(IbBarSizeFifteenMinute),
    standard(IbBarSizeTwentyMinute),
    standard(IbBarSizeThirtyMinute),
    standard(IbBarSizeOneHour),
    standard(IbBarSizeTwoHour),
    standard(IbBarSizeThreeHour),
    standard(IbBarSizeFourHour),
    standard(IbBarSizeEightHour),
    standard(IbBarSizeOneDay),
    standard(IbBarSizeOneWeek),
    standard(IbBarSizeOneMonth),
  ]
}

/// SKELETON for the real historical-data download — NOT IMPLEMENTED. The TWS /
/// wire subscription and pacing are future work. The body is deliberately
/// `todo as "SKELETON: ..."` — Gleam prints that label verbatim in the
/// `Todo found` warning, and unused arguments warn too; both are the signal of
/// what is still missing (owner 2026-11-30). Plain `gleam build` / `gleam test`
/// still pass; only `build --warnings-as-errors` flags it — that is the switch
/// for listing gaps, and it is green in the final product. Parameters are named,
/// not `_`-prefixed, so the gap stays visible and `grep SKELETON` can list every
/// deliberate hole. Nothing outside `test/` calls this, so the Binance path
/// stays the live one.
pub fn fetch_historical_bars(
  bar_size: IbBarSize,
  maximum_second_duration: Int,
) -> Result(List(IbSourceBar), IbNotImplemented) {
  todo as "SKELETON: IB historical-bar download (TWS subscription + pacing) — owner 2026-11-30"
}

/// SKELETON for the barSize→TWS wire spelling — NOT IMPLEMENTED; same
/// `todo as "SKELETON: ..."` / visible-warning shape. One of IB's own adapter
/// jobs, left for later.
pub fn request_bar_size_wire(
  bar_size: IbBarSize,
) -> Result(String, IbNotImplemented) {
  todo as "SKELETON: IB barSize→TWS wire spelling — owner 2026-11-30"
}

/// What IB's `reqRealTimeBars` subscription returns. OFFICIAL
/// (`interactivebrokers.github.io/tws-api/realtime_bars.html`, surveyed
/// 2026-11-30): `whatToShow` — "the nature of the data being retrieved" — has
/// exactly four values: TRADES / MIDPOINT / BID / ASK; and "To receive volume,
/// VWAP, or trade count data, it is necessary to specify whatToShow as TRADES".
/// A CLOSED set (R13): one constructor per official value, full `IbRealtime`
/// prefix (R21); the wire spelling lives ONLY in `ib_realtime_what_to_show_wire(..)`
/// below, never as a constructor. Defined HERE — the push type is IB's boundary
/// fact, not a caller string and not a system setting.
pub type IbRealtimeWhatToShow {
  IbRealtimeWhatToShowTrades
  IbRealtimeWhatToShowMidpoint
  IbRealtimeWhatToShowBid
  IbRealtimeWhatToShowAsk
}

/// THE IB wire spelling for a `whatToShow` value, as the official request
/// writes it. Adapter data (R21), a pure exhaustive mapping (R13).
pub fn ib_realtime_what_to_show_wire(
  what_to_show: IbRealtimeWhatToShow,
) -> String {
  case what_to_show {
    IbRealtimeWhatToShowTrades -> "TRADES"
    IbRealtimeWhatToShowMidpoint -> "MIDPOINT"
    IbRealtimeWhatToShowBid -> "BID"
    IbRealtimeWhatToShowAsk -> "ASK"
  }
}

/// The realtime bar interval. OFFICIAL (realtime_bars.html): the subscription
/// "will return a single bar in real time every five seconds", "reqRealTimeBars
/// can only be used with a bar size of 5 seconds", and EClient: "Currently,
/// only 5 seconds bars are provided" (the `barSize` argument is "currently
/// being ignored"). Five is an IB fact, defined here, never a setting.
pub const ib_realtime_bar_seconds = 5

/// The maximum number of NEW realtime-bar subscriptions in one pacing window.
/// OFFICIAL: "no more than 60 *new* requests for real time bars can be made in
/// 10 minutes" (realtime_bars.html).
pub const ib_realtime_max_new_subscriptions = 60

/// That pacing window, in seconds (official "10 minutes").
pub const ib_realtime_pacing_window_seconds = 600

/// SKELETON for the real `reqRealTimeBars` socket subscription — NOT IMPLEMENTED
/// (T1 transport, owner 2026-11-30: IB may stay incomplete behind Binance). The
/// whatToShow type, five-second interval and pacing are ALREADY defined above;
/// only the EClient socket wiring is left. Named parameters and a
/// `todo as "SKELETON: ..."` body keep the `Todo found` + unused-argument
/// warnings as the visible gap signal; the label is printed verbatim so
/// `grep SKELETON` lists it. Nothing outside `test/` calls this, so the system
/// runs on Binance.
pub fn subscribe_realtime_bars(
  what_to_show: IbRealtimeWhatToShow,
  use_rth: Bool,
) -> Result(List(IbSourceBar), IbNotImplemented) {
  todo as "SKELETON: IB reqRealTimeBars socket subscription — owner 2026-11-30"
}
