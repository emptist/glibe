//// S12 ingest candidate B: `desk_ingest` thin route — uses each level's own get/put pair,
//// interval derived from `sourcebar.interval(..)` (not a duplicate param), gate BEFORE any
//// holder birth, no `broker_at` todo, domain error type, NO tuple return.

import glibe/api/sourcebar.{type SourceBar, type SourceBarRejection}
import glibe/api/symbol.{type Symbol}
import glibe/broker.{type Broker}
import glibe/desk.{type Desk}
import glibe/id.{type BrokerId}

pub type IngestRequest {
  IngestRequest(
    broker_id: BrokerId,
    symbol: Symbol,
    /// Birth value used ONLY when `Desk.get_broker` misses (provider known by caller, R86).
    missing_broker: Broker,
    sourcebar: SourceBar,
  )
}

pub type IngestError {
  GateRejected(SourceBarRejection)
  BarNotAdmitted
}

pub fn ingest_sourcebar(
  desk: Desk,
  request: IngestRequest,
) -> Result(Desk, IngestError) {
  todo as "probe ingest B route"
}
