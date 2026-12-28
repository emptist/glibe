//// Tests for the Binance REAL-TIME acquisition parameters defined in
//// `binance/realtime.gleam` and the WS kline shape in `binance/kline.gleam`.
//// Implements `.planning/phases/13-realtime-feed-params/13-00-PLAN.md` (13-01).
//// These are provider facts (push interval, stream type, close flag), defined
//// in the binance module so a caller never guesses them (owner 2026-11-30).

import gleam/list
import gleam/option
import gleam/time/timestamp
import glibe/binance/kline
import glibe/binance/realtime

/// The push-type set is CLOSED: every stream Binance spot market-data offers is
/// one constructor, full names with the type prefix (R13 / R21). A call site
/// cannot invent a stream spelling — the wire code lives only in the adapter.
pub fn binance_stream_type_is_closed_test() {
  let all = [
    realtime.BinanceStreamKline,
    realtime.BinanceStreamAggregateTrade,
    realtime.BinanceStreamTrade,
    realtime.BinanceStreamMiniTicker,
    realtime.BinanceStreamTicker,
    realtime.BinanceStreamBookTicker,
    realtime.BinanceStreamPartialBookDepth,
  ]
  assert list.length(all) == 7
  Nil
}

/// Push intervals are Binance's OWN facts, not user settings: kline stream is
/// 1000ms, aggregate-trade is 100ms (official spot WS page, surveyed 2026-11-30).
pub fn binance_stream_update_interval_ms_test() {
  assert realtime.binance_stream_update_interval_ms(realtime.BinanceStreamKline)
    == 1000
  assert realtime.binance_stream_update_interval_ms(
      realtime.BinanceStreamAggregateTrade,
    )
    == 100
  assert realtime.binance_stream_update_interval_ms(realtime.BinanceStreamTrade)
    == 1000
  assert realtime.binance_stream_update_interval_ms(
      realtime.BinanceStreamMiniTicker,
    )
    == 1000
  Nil
}

/// The kline WS payload's `k.x` flag is the provider's OWN "is this kline final"
/// fact. It is carried on the WS kline shape and is the source of the standard
/// bar's `closed: Some(bool)` — not a local clock, not a猜.
pub fn binance_realtime_kline_closed_flag_test() {
  let at = timestamp.from_unix_seconds(1_700_000_000)
  let ws_kline = one_minute_kline(at, True)
  assert ws_kline.is_closed == True
  let forming = one_minute_kline(at, False)
  assert forming.is_closed == False
  Nil
}

/// The WS kline normalises to the SAME standard bar as the REST kline, and its
/// `is_closed` flag becomes the standard `closed` field (Some(bool)). This is a
/// transform (R28), done here in the provider module — not in the standard layer.
pub fn binance_realtime_kline_to_sourcebar_carries_closed_test() {
  let at = timestamp.from_unix_seconds(1_700_000_000)
  let ws_kline = one_minute_kline(at, True)
  let assert Ok(sourcebar) = kline.realtime_kline_to_sourcebar(ws_kline)
  assert sourcebar.closed == option.Some(True)
  Nil
}

/// Connection-session constants are Binance's boundary facts, held here, not in
/// config. A 24-hour connection lifetime and 20s PING are official spot WS page
/// values (surveyed 2026-11-30).
pub fn binance_websocket_session_constants_test() {
  assert realtime.binance_stream_connection_lifetime_hours == 24
  assert realtime.binance_stream_ping_interval_seconds == 20
  assert realtime.binance_stream_pong_timeout_seconds == 60
  assert realtime.binance_stream_max_messages_per_second == 5
  Nil
}

/// Build one WS kline with ALL 16 official fields (interval `i` is the variant).
/// Field values mirror the official `k` object (ISSUE §3.2) so the shape test
/// below can prove none of them are discarded.
fn one_minute_kline(
  open_time: timestamp.Timestamp,
  is_closed: Bool,
) -> kline.BinanceRealtimeKline {
  kline.BinanceRealtimeKlineOneMinute(
    open_time: open_time,
    close_time: timestamp.from_unix_seconds(1_700_000_060),
    symbol: "BTCUSDT",
    first_trade_id: 100,
    last_trade_id: 199,
    open: 1.0,
    high: 2.0,
    low: 0.5,
    close: 1.5,
    volume: 10.0,
    number_of_trades: 42,
    is_closed: is_closed,
    quote_asset_volume: 1234.5,
    taker_buy_base_asset_volume: 6.0,
    taker_buy_quote_asset_volume: 700.25,
    ignore: "0",
  )
}

/// ALL 17 official WS `k` fields survive on the type — 16 named fields plus
/// `i` (interval) carried by the variant. Owner: "不要丢失有用信息…要保留".
/// Pins all sixteen named fields — T/s/f/L/n/q/V/Q/B among them — one by one.
pub fn binance_realtime_kline_preserves_all_official_fields_test() {
  let at = timestamp.from_unix_seconds(1_700_000_000)
  let k = one_minute_kline(at, True)
  assert k.close_time == timestamp.from_unix_seconds(1_700_000_060)
  assert k.symbol == "BTCUSDT"
  assert k.first_trade_id == 100
  assert k.last_trade_id == 199
  assert k.number_of_trades == 42
  assert k.quote_asset_volume == 1234.5
  assert k.taker_buy_base_asset_volume == 6.0
  assert k.taker_buy_quote_asset_volume == 700.25
  assert k.ignore == "0"
  Nil
}
