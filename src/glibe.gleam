//// The ONE app: composition root. Implements Phase 08 native-MVU rewrite.
////
//// ONE `plushie.start` for the whole system. `app.simple(engine.init,
//// engine.update, engine.view)` is the entire App (official app-lifecycle):
////   - `init` returns a `command.stream(work, tag)` — plushie owns that input
////     process, so there is no publisher we spawn, no named Subject, no
////     `process.register` race, and no `Instance` late-binding cell.
////   - `view` returns several `ui.window` nodes sharing the one model.
////   - `update` is the only writer of the model, delegated to `mutate.gleam`.
////
//// STRICT MVU LAYERING: this root holds NO business logic. Every state change
//// is in `mutate`, every projection in `view`, every state type in `model`.
//// The GUI layer can be deleted or swapped without touching the domain Desk.

import gleam/erlang/process
import gleam/io
import glibe/app/engine
import glibe/app/model.{type DashboardModel}
import plushie
import plushie/app

/// Start the ONE App. The stream input is owned by plushie (from `init`), so
/// this root needs nothing but `start` — no publisher process, no channel.
pub fn start() -> Result(plushie.Instance(DashboardModel), plushie.StartError) {
  plushie.start(
    app.simple(engine.init, engine.update, engine.view),
    plushie.default_start_opts(),
  )
}

/// The executable entry point. The renderer is a separate OS process, so main
/// blocks on `sleep_forever` to keep the BEAM node alive (same reason the
/// official examples block). The LIVE Binance feed runs inside plushie's stream
/// work from `mutate.initial()` — real klines, no synthetic fallback.
pub fn main() -> Nil {
  case start() {
    Error(err) -> io.println_error(plushie.start_error_to_string(err))
    Ok(_instance) -> process.sleep_forever()
  }
}
