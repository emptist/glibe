//// The ONE App's native MVU callbacks — implements
//// `.planning/phases/08-gui-rewrite/08-01-PLAN.md` Task 2.
////
//// Official shape (app-lifecycle §1.3, §1.4; app.simple in plushie/app):
//// `init() -> #(model, Command(Event))`, `update(model, Event) -> #(model,
//// Command(Event))`, `view(model) -> List(Node)`. `Event` is used directly as
//// the message — there is NO closed `Msg`, no `from_event`, no wire identity
//// encoding. One App owns the model; `view` returns several `ui.window` nodes
//// that all share it.
////
//// The bodies are filled in 08-02 (input: `command.stream` → Stream branch)
//// and 08-03 (view + interaction). This file only pins the three signatures.
////
//// READS: `DashboardModel` (model.gleam) and plushie `Event`/`Node`/`Command`.
//// WRITES: `DashboardModel` — `init` builds it, `update` recomputes it,
//// `view` only reads it. No intermediate process, no publish channel (R58).

import plushie/command.{type Command}
import plushie/event.{type Event}
import plushie/node.{type Node}

import glibe/app/model.{type DashboardModel}

/// Build the one initial model and the input command. Filled in 08-02: the
/// command is `command.stream(work, tag)`, not `command.none()`.
pub fn init() -> #(DashboardModel, Command(Event)) {
  todo as "08-01 init: pin signature; body in 08-02"
}

/// Handle one framework Event by recomputing the model. `Event` is the message
/// itself. Stream events carry arriving bars (08-02); widget/key/window events
/// change chart viewport/mouse (08-03). Non-matching events leave the model.
pub fn update(
  model: DashboardModel,
  event: Event,
) -> #(DashboardModel, Command(Event)) {
  todo as "08-01 update: pin signature; Stream body in 08-02, interaction in 08-03"
}

/// Project the model into a list of top-level windows, one per chart. O(1)
/// assembly: it reads already-translated PropValue layers from the model and
/// never walks an accumulated shapes list. Filled in 08-03.
pub fn view(model: DashboardModel) -> List(Node) {
  todo as "08-01 view: pin signature; body in 08-03"
}
