//// RED — the leaf's CMA step takes the BAR and the ARCHIVED BAR.
////
//// Owner 2026-12-13: *"所有的 databar_process 不都是在用 working_databar,
//// archived_databar, databar_dict 吗？参数传递应该传递他们而不是数值，
//// 如果你要先抽象出取数值的函数，那不是没事找事吗？"*
////
//// Owner 2026-12-15 (R101): the same sweep, one layer deeper — the leaf's CMA
//// used to be split in two: `leaf_cma(..)` took the bar apart into
//// (raw, previous_mean, held) and handed them to `cma_value`, which did the
//// mean and gave a number back. The bar went in, three numbers came out, a
//// number came back, and the caller put it into a bar.
////
//// What is pinned here:
////   1. `leaf_cma(..)` takes the WORKING bar and the ARCHIVED bar — the previous
////      bar AS A BAR, not its mean as a number.
////   2. The arithmetic lives in `leaf_cma(..)` — there is no separate value step
////      to call, so nothing can be computed "for" the leaf outside it.
////
//// The mean is returned (a number IS the mean); the timeframe step writes it
//// onto the bar — R41: a pipe step's shape is `fn(Timeframe) -> Timeframe`,
//// and the bar is the `working_databar` FIELD.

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

/// A leaf born on this bar has `held = 0` — its mean is this bar's own moving
/// average, and no previous bar is needed at all.
pub fn leaf_cma_of_a_born_leaf_is_its_own_mean_test() {
  let working_databar = a_bar(0, 30.0)
  let yin_leaf = leaf.born_yin(working_databar)

  let mean = leaf.leaf_cma(working_databar, None, yin_leaf)
  assert mean == 30.0
}

/// The previous bar comes in AS A BAR: the twin's carried mean is read off it.
/// The leaf must START on the previous bar for this to be its second bar:
/// `held = working_databar.idx - leaf.start_bar.idx`.
pub fn leaf_cma_reads_the_archived_bar_test() {
  let archived_databar = DataBar(..a_bar(0, 20.0), yin_leaf_cma: 20.0)
  let working_databar = a_bar(1, 30.0)
  let yin_leaf = leaf.born_yin(archived_databar)

  // held = 1, the archived bar's carried mean 20, raw 30
  // → (1 * 20 + 30) / 2 = 25
  let mean = leaf.leaf_cma(working_databar, Some(archived_databar), yin_leaf)
  assert mean == 25.0
}

/// The SAME bar and the SAME leaf, with and without the archived bar — the
/// difference IS the archived bar. A step that read the mean from anywhere
/// else could not tell them apart.
pub fn the_archived_bar_is_what_makes_the_difference_test() {
  let archived_databar = DataBar(..a_bar(0, 20.0), yin_leaf_cma: 20.0)
  let working_databar = a_bar(1, 30.0)
  let yin_leaf = leaf.born_yin(archived_databar)

  let with_archived =
    leaf.leaf_cma(working_databar, Some(archived_databar), yin_leaf)
  let without_archived = leaf.leaf_cma(working_databar, None, yin_leaf)
  assert with_archived == 25.0
  assert without_archived == 30.0
    as "with no archived bar there is no previous mean, so it is the raw value"
}
