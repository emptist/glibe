//// RED — BB's centre is the moving average the CONFIG selects.
////
//// owner 2026-12-12 (verbatim): *"其实不就是 config里面用enum设置了bbm用什么吗？
//// 这种复杂不是说你的代码多高深，是说多么冗余，也就是你的函数参数选择问题，如果参数
//// 传递的是Databar类型的value，那么(pseudo)： case sma_for_bbm { Smatiny ->
//// databar.sma_tiny ..... } 需要那么横跨多个module各种imports然后得到一个就在鼻子
//// 底下的数值？"*
////
//// **This test was MISSING**: `calc_bb(..)` had no direct assertion at all, so the
//// whole "which line is the BB centre" path was untested. It pins the
//// BEHAVIOUR — change what the config selects and the centre follows.
//// Whether the translation is spelled out in the step that uses it or
//// reached through a helper, the numbers must be the same.
////
//// The bar is built with the PRODUCTION constructor (`sourcebar.to_databar(..)`)
//// and then updated field by field — so no test file spells out the whole
//// 34-field record again (the disease `test/fixture.gleam` warns about).

import fixture
import gleam/option.{None, Some}
import gleam/time/timestamp
import gleeunit
import glibe/api/sourcebar.{SourceBarOneMinute}
import glibe/config.{
  type IndicatorNumbers, type SmaSeries, IndicatorNumbers, SmaHuge, SmaSmall,
  SmaTiny,
}
import glibe/databar.{type DataBar, DataBar}
import glibe/timeframe

pub fn main() {
  gleeunit.main()
}

/// A bar whose five moving averages are all DIFFERENT, so "which line is the
/// centre" is observable.
fn bar_with_five_smas(
  tiny: Float,
  small: Float,
  medium: Float,
  large: Float,
  huge: Float,
) -> DataBar {
  let plain_databar =
    sourcebar.to_databar(
      SourceBarOneMinute(
        timestamp: timestamp.from_unix_seconds(1_499_040_000),
        open: 10.0,
        high: 12.0,
        low: 9.0,
        close: 11.0,
        volume: 0,
        closed: Some(True),
      ),
      0,
    )
  DataBar(
    ..plain_databar,
    sma_tiny: tiny,
    sma_small: small,
    sma_medium: medium,
    sma_large: large,
    sma_huge: huge,
  )
}

/// The indicator numbers with ONE field changed: which line the BB centre is.
fn settings_using(series: SmaSeries) -> IndicatorNumbers {
  IndicatorNumbers(
    sma_tiny_window_size: 7,
    sma_small_window_size: 70,
    sma_medium_window_size: 140,
    sma_large_window_size: 252,
    sma_huge_window_size: 504,
    kdj_window_size: 7,
    kdj_k_period: 3,
    kdj_d_period: 2,
    kdj_m_period: 10,
    bb_multiplier: 2.0,
    sma_for_bbm: series,
  )
}

fn timeframe_with(bar: DataBar) -> timeframe.Timeframe {
  // The FIXTURE builds the record — this file does not spell out the whole
  // 20-field Timeframe again (owner 2026-12-12: the duplication in the test
  // tree is a real defect; `test/fixture.gleam` is the one place the field
  // list lives).
  fixture.timeframe_with(Some(bar), [])
}

fn bb_m_of(timeframe: timeframe.Timeframe) -> Float {
  case timeframe.working_databar {
    Some(bar) -> bar.bb_m
    None -> -1.0
  }
}

/// The BB centre IS the moving average the config selects: select the small
/// line and the centre is its value; select the huge line and the centre
/// moves to that one.
pub fn calc_bb_centre_follows_the_configured_line_test() {
  let bar = bar_with_five_smas(1.0, 2.0, 3.0, 4.0, 5.0)

  let centre_from_small_line =
    timeframe.calc_bb(timeframe_with(bar), settings_using(SmaSmall))
  assert bb_m_of(centre_from_small_line) == 2.0
    as "the config selected the SMALL line, so the centre is its value"

  let centre_from_huge_line =
    timeframe.calc_bb(timeframe_with(bar), settings_using(SmaHuge))
  assert bb_m_of(centre_from_huge_line) == 5.0
    as "the config selected the HUGE line, so the centre is ITS value"

  let centre_from_tiny_line =
    timeframe.calc_bb(timeframe_with(bar), settings_using(SmaTiny))
  assert bb_m_of(centre_from_tiny_line) == 1.0
    as "the config selected the TINY line, so the centre is its value"
}
