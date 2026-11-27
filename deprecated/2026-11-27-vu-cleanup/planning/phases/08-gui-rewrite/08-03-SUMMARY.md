# Phase 08-03: view + interaction Summary

**Multi-window native-MVU view with window-scoped zoom/pan/crosshair/keyboard interaction, restructured into four single-ownership modules (model / input / mutate / view) per owner's strict-layering ruling**

## Accomplishments
- `view` returns one `ui.window` per chart, all sharing the one model; O(1) assembly over carried PropValue layers.
- All interaction is native MVU: `Scroll`→zoom, `Move`→crosshair+drag-pan, `Press`/`Release`→drag, arrow keys→navigate, each scoped by `EventTarget.window_id` to exactly one chart; unknown window changes nothing (R82).
- Strict MVU layering: the model module now holds ONLY state types (zero functions); a GUI swap or deletion touches no model/domain code.

## Files Created/Modified
- `src/glibe/app/model.gleam` - state TYPES only (ChartKey/ChartState/DashboardModel); input wire value moved out.
- `src/glibe/app/input.gleam` (new) - input boundary value: `BarArrived` payload + `stream_tag`.
- `src/glibe/app/mutate.gleam` (new) - the ONLY writer of the model: stream ingest + all interaction branches + push-time translation.
- `src/glibe/app/view.gleam` (new) - the ONLY projection: multi-window, affine groups, `key_of_window` scoping.
- `src/glibe/app/engine.gleam` - reduced to a thin `app.simple` adapter delegating to mutate/view.
- `test/engine_interaction_test.gleam` (new) - 4 interaction tests + multi-window + R82 wrong-window test.

## Decisions Made
- Interaction math from `bar_stream_chart` library API (`zoom_at`/`pan_by_pixels`/`zoom_step`/`pan_step`), matching try_plushie `normal_chart_update` source — not from glibe's deleted `dashboard.gleam`.
- `ChartState`'s four `*_pv: List(PropValue)` fields are retained as CACHED view data (O(1) view requires push-time translation); they are state, not view code — no function in `model.gleam` touches them.

## Deviations from Plan

### Architectural (owner decision, Rule 4)
**1. Strict model/view/update layer split requested mid-phase**
- **Found during:** Task 3 (interaction GREEN).
- **Issue:** Owner 2026-11-27: "view 和 update 代码绝不容许窜入 model 模块，这样才能干净删除或多 gui 方案切换." At that point `engine.gleam` held init/update/view/ingest/push/window construction together and `model.gleam` held the input wire value (`BarArrived`/`stream_tag`) and a `PropValue` import.
- **Fix:** Split into four single-ownership modules: `model` (types only), `input` (wire value), `mutate` (all update logic), `view` (all projection); `engine` reduced to an adapter. Moved `BarArrived`/`stream_tag` out of model; updated `live_feed` and `engine_stream_test` imports accordingly.
- **Files modified:** model.gleam, input.gleam (new), mutate.gleam (new), view.gleam (new), engine.gleam, live_feed.gleam, engine_stream_test.gleam.
- **Verification:** `gleam check` 0, WAE 0, 170 passed (pre-deletion baseline). `grep` confirms model.gleam contains zero functions.
- **Commit:** eea08f9 (split), 65d2b6b (imports).

### Auto-fixed Issues
**2. [Rule 1 - Bug] RED test draft had compile errors (uncommitted from 08-03 start)**
- **Found during:** Task 1 (RED baseline).
- **Issue:** `engine_interaction_test.gleam` used a module path as a value (`plushie/event.EventTarget`), lacked `type Modifiers` import, `gleam/list` import, and the `lost` field on `Release`.
- **Fix:** Corrected imports and constructor fields; test then compiled and showed 4 genuine RED failures.
- **Verification:** check 0 with 4 attributable test failures (166 passed, 4 failures).
- **Commit:** 323d26a (RED test), fixes folded into the same test file before that commit.

**3. [Rule 1 - Bug] `dict.update` does not exist in gleam_stdlib 1.0.5**
- **Found during:** Task 3 (interaction GREEN).
- **Issue:** `mutate.scope` called `dict.update`, which is unavailable; `Some`/`None` were not imported.
- **Fix:** Replaced with `dict.get` + `dict.insert` (the pattern already used by `move_chart`).
- **Verification:** check 0, WAE 0, 170 passed.
- **Commit:** folded into eea08f9.

### Deferred Enhancements
None.

---

**Total deviations:** 1 architectural (owner ruling), 2 auto-fixed bugs, 0 deferred
**Impact on plan:** The layer split is an owner-mandated architectural change (Rule 4); it strengthened the design without changing behavior — all 4 interaction tests and the multi-window/R82 tests stayed green. No scope creep.

## Issues Encountered
- Interaction scoping needed a chart-key lookup from `window_id`; implemented `view.key_of_window` as a plain-id lookup over `dict.keys`, reused by every interaction branch.

## Next Phase Readiness
- 08-04 (teardown) is unblocked: the new GUI lives entirely in model/input/mutate/view/engine + chart_view, so deleting the five old GUI files and their tests cannot break the new engine. Note: 08-04 teardown actions were started under this phase's follow-up; see 08-04-SUMMARY.

---
*Phase: 08-gui-rewrite / 08-03*
*Completed: 2026-11-27*
