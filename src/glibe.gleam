//// App composition root and `main` entry home (owner 2026-11-27: app `main`
//// lives in this file). The ONE root `Desk` lives in `main`'s process as
//// local loop state (R120.1, owner 2027-01-01: *"desk 可以放在整个项目的main函数里面"*).
////
//// R120.3 (22-19, `22-19-PLAN.md`) keeps that holding place in `main` and
//// splits module duties:
//// - `main` assembles the initial root `Desk` value and its `Subject`, then
////   calls `desk_runtime.desk_loop(..)` in THIS process (tail recursion
////   only — root `desk` stays on `main`'s process stack, `receive` reads
////   `main`'s own mailbox; nothing wraps above `Desk`, R42/R50).
//// - The message contract `TimeframeSlotUpdate`/`MergeError` and pure spine
////   write-back `merge_timeframe(..)` live in `src/desk_runtime.gleam` (not
////   in the `glibe` entry module, so workers can import them without
////   importing `glibe`; and not in `desk.gleam`, per R50).
//// - View `emit` fires inside `working_databar_archived(..)` (R119) and
////   never waits for root `Desk` merge.

import desk_runtime
import gleam/dict
import gleam/erlang/process
import glibe/desk.{Desk}

/// Entry point (`main`, R120.1 / R120.3). Constructs the initial root `Desk`
/// locally, creates the `Subject` handle passed to future workers, and runs
/// `desk_runtime.desk_loop(..)` on `main`'s own BEAM process.
pub fn main() {
  let initial_desk = Desk(brokers: dict.new())
  let updates = process.new_subject()
  desk_runtime.desk_loop(initial_desk, updates)
}
