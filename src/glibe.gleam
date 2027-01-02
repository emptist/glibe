//// App composition root and `main` entry home (owner 2026-11-27: app `main`
//// lives in this file). The ONE root `Desk` lives in `main`'s process as
//// local loop state (R120.1, owner 2027-01-01: *"desk 可以放在整个项目的main函数里面"*).
////
//// R120.4 (22-20, `22-20-PLAN.md`) duties:
//// - Pure `Desk` update side (`TimeframeSlotUpdate` contract, `MergeError`,
////   `merge_timeframe`) lives in `src/glibe/desk.gleam`, so workers only
////   `import glibe/desk` and never import this `glibe` entry module.
//// - Process-side mailbox loop `desk_loop` lives here next to `main`
////   (R33: no actor loop in `desk.gleam`), running in `main`'s BEAM process
////   via tail recursion (sharing `main`'s mailbox).
//// - BEAM `process.spawn` is NOT forbidden (R121): forbidden is Node.js
////   `spawn` exhausting resources. Workers are BEAM processes spawned by
////   `main` and given `updates` at spawn time.
//// - View `emit` fires inside `working_databar_archived(..)` (R119) and
////   never waits for root `Desk` merge.

import gleam/dict
import gleam/erlang/process.{type Subject}
import glibe/desk.{type Desk, type TimeframeSlotUpdate, Desk}

/// Serial root-`Desk` merge loop running inside `main`'s BEAM process.
/// Mailbox ordering serializes concurrent worker completions: each update
/// is merged into the `desk` produced by the previous step; `Error` keeps
/// current `desk`.
fn desk_loop(desk: Desk, updates: Subject(TimeframeSlotUpdate)) -> Nil {
  let update = process.receive_forever(from: updates)
  let next_desk = case desk.merge_timeframe(desk, update) {
    Ok(updated_desk) -> updated_desk
    Error(_) -> desk
  }
  desk_loop(next_desk, updates)
}

/// Entry point (`main`, R120.1 / R120.4). Constructs the initial root `Desk`
/// locally, creates the `Subject` handle passed to future spawned workers,
/// and runs `desk_loop` on `main`'s own BEAM process.
pub fn main() {
  let initial_desk = Desk(brokers: dict.new())
  let updates = process.new_subject()
  desk_loop(initial_desk, updates)
}
