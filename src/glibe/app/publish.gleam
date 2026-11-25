//// The one effect carrier between `runtime.update` and the plushie runtime.
//// Implements `.planning/phases/07-native-stream/07-02-PLAN.md` Task 2.
////
//// WHY THIS MODULE EXISTS: plushie commands cannot reach widget state
//// (`Command.Done`/`SendAfter` only re-enter `update`, `Renderer` goes to the
//// native wire). The ONLY legal path to a chart widget is a `CustomWidget`
//// event injected with `plushie.dispatch_event`, which needs the `Instance`.
//// The composition root owns that Instance; this module owns the typed
//// `Subject` hop to it.
////
//// THE SEND LEAVES FROM THE CALLING PROCESS — and that is the whole point of
//// this module's shape (D2, measured): `runtime.update` runs inside plushie's
//// runtime process (`plushie/runtime.gleam:2123-2140`), so every archived bar
//// of one App leaves from ONE sender, and BEAM's message ordering — which
//// holds per sender-receiver pair — carries the bars to the chart in the
//// order they were archived. The earlier shape (`command.task`, one task per
//// bar) made plushie spawn one PROCESS PER TASK (`plushie/runtime.gleam:
//// 2334-2360`), so every bar had its own sender and the order was lost:
//// measured on a real 60-bar burst, 38 of 59 adjacent pairs arrived inverted,
//// and `bar_stream_chart.push_generating` writes `count: bar.idx + 1` and
//// draws its connectors against the previously PUSHED bar — an inverted push
//// corrupts both. The per-bar task tag existed only to stop plushie's
//// same-tag cancellation from dropping a bar; with no task there is nothing
//// to cancel, so the tag is gone.
////
//// THE MODEL STEP STAYS PURE: `runtime.step` is unchanged and still returns
//// the new `Desk` and the one publish request. What changed is WHERE the
//// effect leaves from — the App's one output, issued from the process that
//// owns the App.
////
//// READS: `ChartPushRequest` from `app/wire.gleam`. WRITES: that value to the
//// publisher's Subject, and a receive loop that calls a `dispatch` closure
//// supplied by the composition root. This module never sees an `Instance`, a
//// `Chart`, or a `Desk`, and holds no second copy of model state (R50).
////
//// R47 (who writes / who reads): `runtime.update` writes a request to the
//// Subject; `serve` reads it and hands it to the composition root's dispatch
//// closure; the composition root writes the resulting CustomWidget event.
////
//// THE SUBJECT MUST BE **NAMED** (measured): a `process.new_subject()` is
//// owned by the process that made it, and `process.receive` PANICS on a
//// non-named subject owned by another process
//// (`gleam_erlang/process.gleam:226-238`). The publisher runs in its OWN
//// process, so the channel between it and `update` is a named subject
//// (`process.named_subject`) — anybody may send to it and the owner may
//// receive from it. And the name must be REGISTERED before the first bar can
//// arrive: sending to an unregistered named subject crashes
//// (`gleam_erlang/process.gleam:194-205`), so the composition root registers
//// the publisher before it starts the App.

import gleam/erlang/process.{type Name, type Subject, named_subject, new_name}

import glibe/app/wire

/// The publish channel's name. A NAME, not a subject: the publisher runs in its
/// own process, so the channel has to be reachable by name. Created ONCE by the
/// composition root — a second `new_name` would burn another atom.
///
/// Owned here, with `channel` / `request` / `serve`: the whole publish channel
/// is ONE ownership relation (R50), so changing it means editing ONE file.
pub type PublishName =
  Name(wire.ChartPushRequest)

/// Create the one publish channel's name (once).
pub fn name(prefix: String) -> PublishName {
  new_name(prefix: prefix)
}

/// The publish channel, from its name.
pub fn channel(publish_name: PublishName) -> Subject(wire.ChartPushRequest) {
  named_subject(publish_name)
}

/// Hand ONE archived-bar request to the publisher — from THIS process.
///
/// The send is the effect; there is no command and no task. The caller is
/// plushie's runtime process, so every request of one App has one sender and
/// the publisher receives the bars in the order they were archived (D2).
pub fn request(
  publisher: Subject(wire.ChartPushRequest),
  request: wire.ChartPushRequest,
) -> Nil {
  process.send(publisher, request)
}

/// Receive requests until the app exits. `dispatch` is supplied by the
/// composition root and is the ONLY closure that holds the Instance. No timer,
/// no poll, no state copy.
pub fn serve(
  publisher: Subject(wire.ChartPushRequest),
  dispatch: fn(wire.ChartPushRequest) -> Nil,
) -> Nil {
  // Receive forever: there is no "no more bars" state to stop on — the app
  // stops, and this process goes with it. No timer, no poll, no state copy.
  let request = process.receive_forever(publisher)
  dispatch(request)
  serve(publisher, dispatch)
}
