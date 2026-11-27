//// The INPUT boundary of the ONE App — the stream payload and its tag.
////
//// Strict MVU layering: this is neither the model (state) nor view/update
//// (code). It is the WIRE VALUE that crosses from the producer (`live_feed`)
//// into `engine`'s stream branch. Keeping it here means the model module holds
//// ONLY state types, and a GUI swap never touches the input protocol.
////
//// On the BEAM a `Dynamic` IS the term — the stdlib's private `identity` is
//// the erlang identity BIF, so no codec / parser / string is involved (core §0).
////
//// READS: `ChartKey` (which chart a bar belongs to) and `SourceBar`.
//// WRITTEN by `live_feed`; READ by `engine`'s stream branch.

import glibe/api/sourcebar.{type SourceBar}
import glibe/app/model.{type ChartKey}

/// The tag of the one `command.stream` input. A wire label, not a model value
/// (R21); producer and consumer share this one spelling. A `StreamEvent` with
/// any other tag is ignored.
pub const stream_tag: String = "bars"

/// One arriving bar on the input stream: the chart key it belongs to plus the
/// qualified `SourceBar` itself. Pure data only — no subject, no capability
/// (R58). `ChartKey` carries the identity the Desk routes by (R23/R37).
pub type BarArrived {
  BarArrived(key: ChartKey, sourcebar: SourceBar)
}
