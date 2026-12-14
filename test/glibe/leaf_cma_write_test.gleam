//// RED — the leaf's CMA is written ONTO THE BAR by the leaf module.
////
//// Owner 2026-12-15 (R101): *"你需要系统地复查一下，你之前莫名其妙地认为函数参数
//// 不得传递 databar_dict and working_databar and archived_databar 造成的混乱，也就是，
//// 本来极其简单的计算，弄得非常绕，弄了n个helper function还没计算出来。"*
////
//// The "拆了又装" this pins: `leaf_cma` used to TAKE a `DataBar` and hand back
//// a `Float`, and the TIMEFRAME put that Float into a `DataBar` itself:
////
////   let computed_databar =
////     DataBar(..working_databar,
////       yin_leaf_cma: leaf.leaf_cma(working_databar, previous, leaf))
////
//// The bar goes in, a number comes out, the number goes back into a bar — a
//// whole layer of putting-together for one mean. The leaf module already
//// OWNS the two fields it writes (`yin_leaf_cma` / `yang_leaf_cma`), so it
//// should hand back the FINISHED bar.
////
//// This test is RED by construction: `leaf_cma` returns a `Float` today, and a
//// Float has no `yin_leaf_cma` field. The compiler says so.

import gleam/option.{None, Some}
import gleam/time/timestamp
import gleeunit
import glibe/api/sourcebar.{SourceBarOneMinute}
import glibe/databar.{type DataBar, DataBar}
import glibe/leaf

pub fn main() {
  gleeunit.main()
}

fn a_bar(idx: Int, sma_tiny: Float) -> DataBar {
  // Built with the PRODUCTION constructor and updated field by field — this
  // file does not spell out the whole 34-field record again.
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
      idx,
    )
  DataBar(..plain_databar, sma_tiny: sma_tiny)
}

/// The leaf module hands back the bar WITH the mean on it — the caller does
/// not assemble a bar out of a number.
pub fn leaf_cma_writes_onto_the_bar_test() {
  let working_databar = a_bar(0, 30.0)
  let yin_leaf = leaf.born_yin(working_databar)

  let databar_with_cma = leaf.leaf_cma(working_databar, None, yin_leaf)
  assert databar_with_cma.yin_leaf_cma == 30.0
    as "a leaf born on this bar carries this bar's own moving average"
}

/// The mean is the twin's carried mean, not the price (R3) — and the bar comes
/// back with it, whole.
///
/// The leaf must START on the previous bar for this to be the second bar of
/// its life: `held = working_databar.idx - leaf.start_bar.idx`. A leaf born
/// on the bar in hand has `held = 0` and carries its own moving average.
pub fn leaf_cma_writes_the_twin_mean_onto_the_bar_test() {
  let previous_databar = DataBar(..a_bar(0, 20.0), yin_leaf_cma: 20.0)
  let working_databar = a_bar(1, 30.0)
  let yin_leaf = leaf.born_yin(previous_databar)

  let databar_with_cma =
    leaf.leaf_cma(working_databar, Some(previous_databar), yin_leaf)
  // held = 1 (one bar of the leaf so far), previous mean 20, raw 30
  // → (1 * 20 + 30) / 2 = 25
  assert databar_with_cma.yin_leaf_cma == 25.0
  assert databar_with_cma.close == 11.0 as "the rest of the bar is untouched"
}
