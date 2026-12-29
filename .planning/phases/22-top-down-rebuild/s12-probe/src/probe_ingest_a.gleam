//// S12 ingest candidate A: merged into `desk.gleam` (module-level fn walking Desk to Timeframe).

import glibe/api/sourcebar.{type SourceBar}
import glibe/api/symbol.{type Symbol}
import glibe/desk.{type Desk}
import glibe/id.{type BrokerId}

/// Same cross-level route placed in `desk` namespace (tests R50 boundary with compiler + R50 rule).
pub fn feed_from_desk_module(
  desk: Desk,
  broker_id: BrokerId,
  symbol: Symbol,
  sourcebar: SourceBar,
) -> Desk {
  todo as "probe ingest A merged into desk module"
}
