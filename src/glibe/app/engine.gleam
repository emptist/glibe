//// The ONE App's native-MVU callbacks — the COMPOSITION / ADAPTER layer.
//// Implements `.planning/phases/08-gui-rewrite/08-01-PLAN.md` Task 2.
////
//// Official shape (app-lifecycle §1.3, §1.4; app.simple in plushie/app):
//// `init() -> #(model, Command(Event))`, `update(model, Event) -> #(model,
//// Command(Event))`, `view(model) -> List(Node)`. `Event` is used directly as
//// the message — there is NO closed `Msg`, no `from_event`, no wire identity
//// encoding. One App owns the model; `view` returns several `ui.window` nodes
//// that all share it.
////
//// STRICT MVU LAYERING (owner 2026-11-27): this file holds NO business logic.
//// It is the thin adapter that satisfies `app.simple`: it delegates every
//// state transition to `mutate`, every projection to `view`, and holds no
//// state of its own. The four responsibilities are:
////   - model.gleam  — state TYPES only
////   - input.gleam  — the input wire value (payload + tag)
////   - mutate.gleam — the ONLY writer of the model (all update logic)
////   - view.gleam   — the ONLY projection of the model (all view logic)
//// This is what lets the GUI layer be deleted or swapped without touching the
//// model or the domain Desk.
////
//// READS: nothing of its own. WRITES: nothing of its own (delegates both).

import glibe/app/model.{type DashboardModel}
import glibe/app/mutate
import glibe/app/view
import plushie/command.{type Command}
import plushie/event.{type Event}
import plushie/node.{type Node}

/// Build the one initial model and the input command. Delegated to `mutate`.
pub fn init() -> #(DashboardModel, Command(Event)) {
  mutate.initial()
}

/// Recompute the model from one framework Event. Delegated to `mutate`.
pub fn update(
  model: DashboardModel,
  event: Event,
) -> #(DashboardModel, Command(Event)) {
  mutate.apply(model, event)
}

/// Project the model into a list of top-level windows. Delegated to `view`.
pub fn view(model: DashboardModel) -> List(Node) {
  view.nodes(model)
}
