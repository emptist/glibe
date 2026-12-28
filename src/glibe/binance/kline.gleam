//// Binance's OWN external bar, before this system has any bar at all.
//// Implements `.planning/BRIEF.md`.
////
//// WORK OF THIS MODULE: hold the shape Binance sends as a FAMILY of grades
//// and normalise one of them into the matching variant of the ONE internal
//// standard bar. It does not validate a bar, compute on a bar, archive a
//// bar, or know any internal timeframe key.
////
//// WHERE A BAR COMES FROM: an api provider / data source (R33). A data
//// source that is also a `Broker` appears as `Broker` under its `BrokerId`
//// key in `Desk.brokers` (R50); a data source that is not a broker does not
//// appear there at all. So `Broker` is neither the parent nor the child of
//// a data source — the two are separate types with separate identities
//// (R36's shape), and one real institution can hold both. The provider is
//// the INPUT boundary (R33), not a level of `Desk ▸ Broker ▸ Instrument ▸
//// Timeframe`; this module imports no broker.
////
//// WHAT ARRIVES: not `api/sourcebar.SourceBar` (the ONE internal standard
//// bar) and not `databar.DataBar` (the ONE internal working bar). What
//// arrives is each data source's own external raw bar. R28 (owner,
//// verbatim): *"binance的kline包含很多特殊字段，其他提供商不提供 比如ib不
//// 提供那些字段，所以他们两家的sourcebar绝对不同，要保留原生态，并且各自
//// 标准化"* and *"你看他原生的名字都不一样，binance称为kline，别人家可能
//// 成为bar，quote之类的形形色色"*. So THIS type is named `BinanceKline`, the
//// provider's own word for its raw source bar. Another data source gets its
//// own type in its own module; there is no union of providers and no
//// generic raw bar here.
////
//// NAMING (owner, verbatim, 2026-11-13): *"基本的构成是 来源+bar名称+
//// 时间跨度，是一贯的"*. So the constructors below are
//// `BinanceKlineOneMinute` … `BinanceKlineOneMonth`: source + the
//// provider's own bar word + the span, with the unit singular as in the
//// standard family's `SourceBarOneHour`. A second provider keeps its own
//// word: `ib/sourcebar.IbSourceBarFiveSecond` is a real one, under the
//// same three-part rule. The source prefix is not decoration: another data
//// source — say a second broker — may also call its own bar `Kline`, and
//// `KlineOneHour` alone cannot say whose bar it is. The standard
//// `SourceBar` has no source prefix because there is exactly ONE of it and
//// it names no provider at all.
////
//// WHICH PERIOD, AND WHY THE CONVERTER HAS NO `Interval` PARAMETER:
//// `Interval` has exactly ONE home — the key of `Instrument.timeframes`
//// (R23 / R37; owner: *"你的左手不知道他是左还是右"*). A provider sits at
//// the input boundary and never holds that key. If `to_sourcebar(..)` accepted
//// an `Interval`, the interval would be a number claimed by a caller that
//// could disagree with the bar in hand — the same disagreement owner
//// ruled out with *"校服就是变体，通过类型即可知道是什么，不需要改变bar到
//// 身体，懂吗？"* (2026-10-26). So the interval of an external bar is a
//// VARIANT of `BinanceKline`, just as it is a variant of `SourceBar`: the decoder
//// builds the variant for the stream it subscribed to, and `to_sourcebar(..)`
//// maps it one-to-one. Owner 2026-11-01 (verbatim): *"sourcebar存在利用
//// 小段生成大段 sourcebar 的需要，即无法用timeframe隔离，要混用，所以要
//// 变体"*. The caller separately holds its `Interval` key to select the
//// `Timeframe`; that key never crosses into this module.
////
//// WHY THIS MODULE HAS NO COMPOSITION. Binance's kline endpoint ALREADY
//// serves all nine intervals the system needs, one native variant each, so
//// `to_sourcebar(..)` is a one-to-one mapping and every `SourceBar` interval has
//// a way in. A source that does NOT serve them — IB's realtime stream
//// gives only five seconds — composes them inside its OWN module:
//// `ib/sourcebar.accumulate(..)` builds IB's larger variants and
//// `ib/sourcebar.to_sourcebar` transforms the result. R50 (owner, verbatim):
//// *"even if it is called, it should be defined in its belonging to
//// module"*: composition and transformation both live in the provider's
//// module, and no native provider bar reaches `instrument` or `Timeframe`.
//// Composition is not a standard-layer job and is not a `Timeframe` job:
//// each provider repairs only its own granularity
//// (R28), before a `DataBar` exists.
////
//// EACH VARIANT CARRIES THE SAME NATIVE FIELDS, in the same order and with
//// the same types, so a reader writes `kline.close` without matching the
//// interval. The wire spellings `closeTime`, `quoteAssetVolume`,
//// `numberOfTrades`, `takerBuyBaseAssetVolume`,
//// `takerBuyQuoteAssetVolume`, `ignore` (R28) are spelled here the way
//// Gleam fields are spelled, never kept as a `String` to be parsed later
//// (R13 / R21). Adding a tenth span is a new variant plus one arm in
//// `to_sourcebar(..)`; the compiler's exhaustiveness check is the bill.
////
//// WHERE IT GOES AND HOW: `to_sourcebar(..)` is this provider's ONLY exit
//// (R28) and takes ONLY its own bar. It writes the standard `SourceBar`
//// variant of the same interval; the standard layer is the only meeting point
//// and absorbs none of these native names. From there `sourcebar.validate(..)`
//// refuses an unqualified bar (R8), `sourcebar.to_databar(..)` gives it one
//// whole birth (R39 / R42), and `timeframe.sourcebar_gate(..)` writes it into
//// `Timeframe.working_databar`. R27: Binance's epoch-milliseconds become
//// an absolute unix `Timestamp` HERE at the boundary, and nowhere else
//// (R9 / R28).
////
//// WHO READS THESE FIELDS: `to_sourcebar(..)` reads the OHLCV and `open_time`.
//// The other native fields are held because R28 requires the native shape
//// kept, and each gains a reader in this module when its consumer exists
//// (R26 / R32).
////
//// R19 status (2026-11-14): the one body of this module, `to_sourcebar(..)`,
//// is filled and pinned by a test. No `todo` remains here.
////
//// TWO NATIVE SHAPES, NOT ONE (owner 2026-11-30, phase 13): the historical
//// array-of-arrays is decoded in `binance/history.gleam` straight into THIS
//// module's `BinanceKline` — one native REST kline type, no second wire-shaped
//// one (owner 2026-12-01: *"为什么一个类型弄出两套东西"*). The WS kline
//// payload (`<symbol>@kline_<interval>`, official spot WS page surveyed
//// 2026-11-30) is `BinanceRealtimeKline` below. Its `k.x` flag — "这根K线是否
//// 完结" — is carried as `is_closed` and mapped by
//// `realtime_kline_to_sourcebar(..)` to the standard `closed: Some(bool)`. The two
//// shapes share the ONE standard `SourceBar` exit and are never folded
//// together (R28); both conversions stay in this provider's module (R50).

import gleam/float
import gleam/option.{Some}
import gleam/time/timestamp.{type Timestamp}
import glibe/api/sourcebar.{
  type SourceBar, SourceBarFifteenMinute, SourceBarFourHour, SourceBarOneDay,
  SourceBarOneHour, SourceBarOneMinute, SourceBarOneMonth, SourceBarOneWeek,
  SourceBarThirtyMinute, SourceBarThreeMinute,
}

/// One Binance kline, in the provider's own shape, its interval carried by its variant.
/// It is not the standard `SourceBar` and not a `DataBar`.
pub type BinanceKline {
  BinanceKlineOneMinute(
    open_time: Timestamp,
    open: Float,
    high: Float,
    low: Float,
    close: Float,
    volume: Float,
    close_time: Timestamp,
    quote_asset_volume: Float,
    number_of_trades: Int,
    taker_buy_base_asset_volume: Float,
    taker_buy_quote_asset_volume: Float,
    ignore: String,
  )
  BinanceKlineThreeMinute(
    open_time: Timestamp,
    open: Float,
    high: Float,
    low: Float,
    close: Float,
    volume: Float,
    close_time: Timestamp,
    quote_asset_volume: Float,
    number_of_trades: Int,
    taker_buy_base_asset_volume: Float,
    taker_buy_quote_asset_volume: Float,
    ignore: String,
  )
  BinanceKlineFifteenMinute(
    open_time: Timestamp,
    open: Float,
    high: Float,
    low: Float,
    close: Float,
    volume: Float,
    close_time: Timestamp,
    quote_asset_volume: Float,
    number_of_trades: Int,
    taker_buy_base_asset_volume: Float,
    taker_buy_quote_asset_volume: Float,
    ignore: String,
  )
  BinanceKlineThirtyMinute(
    open_time: Timestamp,
    open: Float,
    high: Float,
    low: Float,
    close: Float,
    volume: Float,
    close_time: Timestamp,
    quote_asset_volume: Float,
    number_of_trades: Int,
    taker_buy_base_asset_volume: Float,
    taker_buy_quote_asset_volume: Float,
    ignore: String,
  )
  BinanceKlineOneHour(
    open_time: Timestamp,
    open: Float,
    high: Float,
    low: Float,
    close: Float,
    volume: Float,
    close_time: Timestamp,
    quote_asset_volume: Float,
    number_of_trades: Int,
    taker_buy_base_asset_volume: Float,
    taker_buy_quote_asset_volume: Float,
    ignore: String,
  )
  BinanceKlineFourHour(
    open_time: Timestamp,
    open: Float,
    high: Float,
    low: Float,
    close: Float,
    volume: Float,
    close_time: Timestamp,
    quote_asset_volume: Float,
    number_of_trades: Int,
    taker_buy_base_asset_volume: Float,
    taker_buy_quote_asset_volume: Float,
    ignore: String,
  )
  BinanceKlineOneDay(
    open_time: Timestamp,
    open: Float,
    high: Float,
    low: Float,
    close: Float,
    volume: Float,
    close_time: Timestamp,
    quote_asset_volume: Float,
    number_of_trades: Int,
    taker_buy_base_asset_volume: Float,
    taker_buy_quote_asset_volume: Float,
    ignore: String,
  )
  BinanceKlineOneWeek(
    open_time: Timestamp,
    open: Float,
    high: Float,
    low: Float,
    close: Float,
    volume: Float,
    close_time: Timestamp,
    quote_asset_volume: Float,
    number_of_trades: Int,
    taker_buy_base_asset_volume: Float,
    taker_buy_quote_asset_volume: Float,
    ignore: String,
  )
  BinanceKlineOneMonth(
    open_time: Timestamp,
    open: Float,
    high: Float,
    low: Float,
    close: Float,
    volume: Float,
    close_time: Timestamp,
    quote_asset_volume: Float,
    number_of_trades: Int,
    taker_buy_base_asset_volume: Float,
    taker_buy_quote_asset_volume: Float,
    ignore: String,
  )
}

/// This provider's ONE normalisation into the internal standard bar (R28),
/// one external interval to the standard variant of the same interval. It takes
/// ONLY its own bar: the interval is read from the `BinanceKline` variant, never
/// handed in as a parameter that could disagree with it (R13).
///
/// Failure has nothing to say here, so the error type is `Nil` (core §6);
/// a real reason becomes a domain error type when its consumer exists
/// (R13 / R26). `open_time` already arrives as a `Timestamp` (R27), so this
/// exit carries it across unchanged instead of folding an epoch a second
/// time. `volume` arrives as a `Float` while the standard bar holds an `Int`,
/// so the exit truncates it here — R28 puts every conversion at this exit
/// only. SourceBar has NO ordinal field (owner 2026-12-05): the global count
/// is the archived bar's idx plus one, and it is passed into `to_databar(..)`
/// at the ONE conversion door.
/// This function names every interval, so a tenth span becomes an
/// `Inexhaustive patterns` error here (R13).
pub fn to_sourcebar(kline: BinanceKline) -> Result(SourceBar, Nil) {
  let open_time = kline.open_time
  let open = kline.open
  let high = kline.high
  let low = kline.low
  let close = kline.close
  let volume = float.truncate(kline.volume)
  Ok(case kline {
    BinanceKlineOneMinute(..) ->
      SourceBarOneMinute(
        timestamp: open_time,
        open:,
        high:,
        low:,
        close:,
        volume:,
        closed: Some(True),
      )
    BinanceKlineThreeMinute(..) ->
      SourceBarThreeMinute(
        timestamp: open_time,
        open:,
        high:,
        low:,
        close:,
        volume:,
        closed: Some(True),
      )
    BinanceKlineFifteenMinute(..) ->
      SourceBarFifteenMinute(
        timestamp: open_time,
        open:,
        high:,
        low:,
        close:,
        volume:,
        closed: Some(True),
      )
    BinanceKlineThirtyMinute(..) ->
      SourceBarThirtyMinute(
        timestamp: open_time,
        open:,
        high:,
        low:,
        close:,
        volume:,
        closed: Some(True),
      )
    BinanceKlineOneHour(..) ->
      SourceBarOneHour(
        timestamp: open_time,
        open:,
        high:,
        low:,
        close:,
        volume:,
        closed: Some(True),
      )
    BinanceKlineFourHour(..) ->
      SourceBarFourHour(
        timestamp: open_time,
        open:,
        high:,
        low:,
        close:,
        volume:,
        closed: Some(True),
      )
    BinanceKlineOneDay(..) ->
      SourceBarOneDay(
        timestamp: open_time,
        open:,
        high:,
        low:,
        close:,
        volume:,
        closed: Some(True),
      )
    BinanceKlineOneWeek(..) ->
      SourceBarOneWeek(
        timestamp: open_time,
        open:,
        high:,
        low:,
        close:,
        volume:,
        closed: Some(True),
      )
    BinanceKlineOneMonth(..) ->
      SourceBarOneMonth(
        timestamp: open_time,
        open:,
        high:,
        low:,
        close:,
        volume:,
        closed: Some(True),
      )
  })
}

/// A Binance spot WebSocket kline — the WS-facing shape, DISTINCT from the REST
/// `BinanceKline` above. OFFICIAL `<symbol>@kline_<interval>` `k` object (spot
/// WebSocket market-data page, surveyed 2026-12-01): 17 fields
/// `t,T,s,i,f,L,o,c,h,l,v,n,x,q,V,Q,B`. ALL are carried here, none discarded —
/// owner: *"不要丢失有用信息，即便暂时没有用到，也不要丢失，要保留"*.
/// Binance's single letters exist ONLY on the wire: they shrink the JSON
/// payload. They are NOT copied into this type — where the full official name
/// is known the field spells it out, so a reader never has to decode a letter
/// (owner 2026-12-01; R21 full names). Mapping (ISSUE §3.2):
/// `t`→`open_time`, `T`→`close_time`, `s`→`symbol`, `f`→`first_trade_id`,
/// `L`→`last_trade_id`, `o/c/h/l/v`→OHLCV, `n`→`number_of_trades`,
/// `x`→`is_closed`, `q`→`quote_asset_volume`,
/// `V/Q`→`taker_buy_base/quote_asset_volume`, `B`→`ignore`. `i` (interval) is
/// NOT a field: it is the VARIANT (R13) — storing it as data could disagree
/// with the type. That leaves 16 named fields + the interval variant = 17.
/// Field types follow the REST `BinanceKline`: LONG→`Int`/`Timestamp`,
/// decimal STRING→`Float`, symbol/ignore STRING→`String`.
/// Nine variants, one per interval the system serves, all with the SAME fields
/// so a reader writes `kline.is_closed` without matching (R21: full names,
/// type prefix). This is a Binance boundary fact defined in the Binance module;
/// the wire spelling (`@kline_1m`, `k.x`) stays in the adapter, never a ctor.
pub type BinanceRealtimeKline {
  BinanceRealtimeKlineOneMinute(
    open_time: Timestamp,
    close_time: Timestamp,
    symbol: String,
    first_trade_id: Int,
    last_trade_id: Int,
    open: Float,
    high: Float,
    low: Float,
    close: Float,
    volume: Float,
    number_of_trades: Int,
    is_closed: Bool,
    quote_asset_volume: Float,
    taker_buy_base_asset_volume: Float,
    taker_buy_quote_asset_volume: Float,
    ignore: String,
  )
  BinanceRealtimeKlineThreeMinute(
    open_time: Timestamp,
    close_time: Timestamp,
    symbol: String,
    first_trade_id: Int,
    last_trade_id: Int,
    open: Float,
    high: Float,
    low: Float,
    close: Float,
    volume: Float,
    number_of_trades: Int,
    is_closed: Bool,
    quote_asset_volume: Float,
    taker_buy_base_asset_volume: Float,
    taker_buy_quote_asset_volume: Float,
    ignore: String,
  )
  BinanceRealtimeKlineFifteenMinute(
    open_time: Timestamp,
    close_time: Timestamp,
    symbol: String,
    first_trade_id: Int,
    last_trade_id: Int,
    open: Float,
    high: Float,
    low: Float,
    close: Float,
    volume: Float,
    number_of_trades: Int,
    is_closed: Bool,
    quote_asset_volume: Float,
    taker_buy_base_asset_volume: Float,
    taker_buy_quote_asset_volume: Float,
    ignore: String,
  )
  BinanceRealtimeKlineThirtyMinute(
    open_time: Timestamp,
    close_time: Timestamp,
    symbol: String,
    first_trade_id: Int,
    last_trade_id: Int,
    open: Float,
    high: Float,
    low: Float,
    close: Float,
    volume: Float,
    number_of_trades: Int,
    is_closed: Bool,
    quote_asset_volume: Float,
    taker_buy_base_asset_volume: Float,
    taker_buy_quote_asset_volume: Float,
    ignore: String,
  )
  BinanceRealtimeKlineOneHour(
    open_time: Timestamp,
    close_time: Timestamp,
    symbol: String,
    first_trade_id: Int,
    last_trade_id: Int,
    open: Float,
    high: Float,
    low: Float,
    close: Float,
    volume: Float,
    number_of_trades: Int,
    is_closed: Bool,
    quote_asset_volume: Float,
    taker_buy_base_asset_volume: Float,
    taker_buy_quote_asset_volume: Float,
    ignore: String,
  )
  BinanceRealtimeKlineFourHour(
    open_time: Timestamp,
    close_time: Timestamp,
    symbol: String,
    first_trade_id: Int,
    last_trade_id: Int,
    open: Float,
    high: Float,
    low: Float,
    close: Float,
    volume: Float,
    number_of_trades: Int,
    is_closed: Bool,
    quote_asset_volume: Float,
    taker_buy_base_asset_volume: Float,
    taker_buy_quote_asset_volume: Float,
    ignore: String,
  )
  BinanceRealtimeKlineOneDay(
    open_time: Timestamp,
    close_time: Timestamp,
    symbol: String,
    first_trade_id: Int,
    last_trade_id: Int,
    open: Float,
    high: Float,
    low: Float,
    close: Float,
    volume: Float,
    number_of_trades: Int,
    is_closed: Bool,
    quote_asset_volume: Float,
    taker_buy_base_asset_volume: Float,
    taker_buy_quote_asset_volume: Float,
    ignore: String,
  )
  BinanceRealtimeKlineOneWeek(
    open_time: Timestamp,
    close_time: Timestamp,
    symbol: String,
    first_trade_id: Int,
    last_trade_id: Int,
    open: Float,
    high: Float,
    low: Float,
    close: Float,
    volume: Float,
    number_of_trades: Int,
    is_closed: Bool,
    quote_asset_volume: Float,
    taker_buy_base_asset_volume: Float,
    taker_buy_quote_asset_volume: Float,
    ignore: String,
  )
  BinanceRealtimeKlineOneMonth(
    open_time: Timestamp,
    close_time: Timestamp,
    symbol: String,
    first_trade_id: Int,
    last_trade_id: Int,
    open: Float,
    high: Float,
    low: Float,
    close: Float,
    volume: Float,
    number_of_trades: Int,
    is_closed: Bool,
    quote_asset_volume: Float,
    taker_buy_base_asset_volume: Float,
    taker_buy_quote_asset_volume: Float,
    ignore: String,
  )
}

/// Transform (R28): ONE WS kline → the matching standard `SourceBar`, in the
/// Binance module, the ONLY exit to the standard layer. The interval is read
/// from the variant (R13), never a caller parameter that could disagree.
/// `closed: Some(is_closed)` carries Binance's OWN `k.x` flag faithfully — a
/// forming kline stays `Some(False)`; whether to DROP a forming kline is the
/// live feed's job (frozen glib `trading/live.gleam`: *"the provider drops every
/// kline the exchange has not closed"*), not this transform's. No local clock
/// is consulted (R30). Names all nine variants, so a tenth is a compile error
/// (R13). `float.truncate` puts the volume conversion at this exit only (R28).
/// SourceBar has NO ordinal field (owner 2026-12-05): the WS payload has none
/// either; the global count is the archived bar's idx plus one.
pub fn realtime_kline_to_sourcebar(
  kline: BinanceRealtimeKline,
) -> Result(SourceBar, Nil) {
  let open_time = kline.open_time
  let open = kline.open
  let high = kline.high
  let low = kline.low
  let close = kline.close
  let volume = float.truncate(kline.volume)
  let is_closed = kline.is_closed
  Ok(case kline {
    BinanceRealtimeKlineOneMinute(..) ->
      SourceBarOneMinute(
        timestamp: open_time,
        open:,
        high:,
        low:,
        close:,
        volume:,
        closed: Some(is_closed),
      )
    BinanceRealtimeKlineThreeMinute(..) ->
      SourceBarThreeMinute(
        timestamp: open_time,
        open:,
        high:,
        low:,
        close:,
        volume:,
        closed: Some(is_closed),
      )
    BinanceRealtimeKlineFifteenMinute(..) ->
      SourceBarFifteenMinute(
        timestamp: open_time,
        open:,
        high:,
        low:,
        close:,
        volume:,
        closed: Some(is_closed),
      )
    BinanceRealtimeKlineThirtyMinute(..) ->
      SourceBarThirtyMinute(
        timestamp: open_time,
        open:,
        high:,
        low:,
        close:,
        volume:,
        closed: Some(is_closed),
      )
    BinanceRealtimeKlineOneHour(..) ->
      SourceBarOneHour(
        timestamp: open_time,
        open:,
        high:,
        low:,
        close:,
        volume:,
        closed: Some(is_closed),
      )
    BinanceRealtimeKlineFourHour(..) ->
      SourceBarFourHour(
        timestamp: open_time,
        open:,
        high:,
        low:,
        close:,
        volume:,
        closed: Some(is_closed),
      )
    BinanceRealtimeKlineOneDay(..) ->
      SourceBarOneDay(
        timestamp: open_time,
        open:,
        high:,
        low:,
        close:,
        volume:,
        closed: Some(is_closed),
      )
    BinanceRealtimeKlineOneWeek(..) ->
      SourceBarOneWeek(
        timestamp: open_time,
        open:,
        high:,
        low:,
        close:,
        volume:,
        closed: Some(is_closed),
      )
    BinanceRealtimeKlineOneMonth(..) ->
      SourceBarOneMonth(
        timestamp: open_time,
        open:,
        high:,
        low:,
        close:,
        volume:,
        closed: Some(is_closed),
      )
  })
}
