# Roadmap: glibe

## Overview

Re-baselined 2026-11-20. The old roadmap (`.planning-archived-2026-11-20/ROADMAP.md`) tracked the abandoned Elixir/Finch + JS-web design. This roadmap tracks only the pure-BEAM design in `BRIEF.md`. Phases restart at 01 because this is a new planning tree after archive; ordering follows the existing code's dependency chain, not a guess.

## Milestones

- ✅ **v1.0 BEAM domain core** — Phases 01–04 (complete 2026-11-24). Domain stream + full gate green. The Phase 03 app/view path was later discarded in the 2026-11-27 VU cleanup; only the domain core remains.
- ✅ **v1.1 real market data** — Phase 05 (complete 2026-11-25). `binance/rest.gleam` decodes real klines into standard `SourceBar`s; the former live-feed/GUI interaction work (Phase 06) was discarded in the 2026-11-27 VU cleanup.

## Phases

- [x] **Phase 01: Plan-reference integrity** — DONE 2026-11-21: all active `////` plan references repointed into this tree (24 refs), zero archived paths.
- [x] **Phase 02: Domain stream completion** — DONE 2026-11-23: `timeframe`'s four steps and the `leaf`/`branch` helpers filled with O(1) stream bodies; deferred refinements recorded as R.5 history, not open gates.
- [x] **Phase 03: App view publish path** — DONE 2026-11-23, **discarded in the 2026-11-27 VU cleanup**: the typed wire boundary, publisher, `runtime.update`/`publish_request`, Dashboard widget/view bodies and composition root were all removed; only the domain-side `working_databar_archived` gate remains. Plans archived in `deprecated/2026-11-27-vu-cleanup/planning/phases/03-app-view/`.
- [x] **Phase 04: Full gate green** — DONE 2026-11-24 (04-01-SUMMARY): six gates re-measured at real exit 0 after a clean rebuild — `format --check` 0 · `check` 0 · `test` **132 passed** · `docs build` 0 · `export package-interface` 0 · `build --warnings-as-errors` 0 (0 Todo + 0 unused). All 7 `////` plan paths in source and generated interface resolve to this tree; zero archived paths.
- [x] **Phase 05: Live feed** — DONE 2026-11-25: `binance/rest.gleam` (real kline fetch/decode from `data-api.binance.vision`) is the domain data boundary. The feed/poll/App wiring was removed in the 2026-11-27 VU cleanup; the live `////` plan `05-01-PLAN.md` is retained for the REST domain spec, its GUI-dependent SUMMARY archived.
- [x] **Phase 06: App interaction + self-review** — DONE 2026-11-25, **discarded in the 2026-11-27 VU cleanup**: all wheel zoom / drag pan / keyboard nav / crosshair work was VU-layer code. Plans and the audit that drove them archived in `deprecated/2026-11-27-vu-cleanup/`.

## Phase Details

### Phase 01: Plan-reference integrity
**Goal**: after archiving 45 old plan files, no active `src/` module names a plan path that no longer exists — R19's `//// → plan` contract holds.
**Depends on**: nothing (first phase, corrective).
**Plans**: 1 plan.

Plans:
- [x] 01-01: audit all `////`/`///` plan references in `src/**/*.gleam`; repoint each to a new-tree plan; verify no path names `.planning-archived-*` or a missing file. DONE 2026-11-21 (01-01-SUMMARY).

### Phase 02: Domain stream completion
**Goal**: the working databar finishes all its fields through the one `Desk → Desk` pipe; indicators use O(1) stream recurrence, never O(n²) batch recompute.
**Depends on**: Phase 01 (plan refs), `config.gleam` (already landed).
**Plans**: 2 plans.

Plans:
- [x] 02-01 (DONE 2026-11-23, 02-01-SUMMARY): the four `timeframe` step bodies (`indicator` → `leaves` → `branches` → `strategy`), each `fn(Timeframe) -> Timeframe`, consuming `IntervalSettings`; later refinements (carried indicator fields, settings pipe arg, 4 leaf lists) landed and are recorded in `docs/STATE.md` / RULINGS.
- [x] 02-02 (DONE 2026-11-23, 02-02-SUMMARY): the `leaf` and `branch` helpers filled against real consumers with O(1) stream algorithms from frozen glib; naming fixes (`start_end_move`, `enter_exit_move`, R51) landed.

### Phase 03: App view publish path — HISTORICAL (discarded 2026-11-27)
**Status**: the whole app/view/publish mechanism was VU-layer code and was removed. Only the domain-side identity-key route → gate → `databar_processing` → archive (and R74's birth-on-first-bar) remains, now in `desk_ingest.gleam`. Plans archived in `deprecated/2026-11-27-vu-cleanup/planning/phases/03-app-view/`; do not execute them.
**Depends on**: Phase 02 (domain fields).
**Plans**: 3 plans, archived.

### Phase 04: Full gate green
**Goal**: no skeleton warnings remain; docs and package interface match code.
**Depends on**: Phases 01–03.
**Plans**: 1 plan.

Plans:
- [x] 04-01 (DONE 2026-11-24, 04-01-SUMMARY): run all five gates; confirm `--warnings-as-errors` 0 warnings; verify `package-interface.json` links each module to its plan; no dangling design concepts in prose docs.

### Phase 05: Live feed — domain part retained, VU part discarded
**Goal**: replace the synthetic triangle-wave feed with a real market data source.
**Depends on**: Phase 04 (green gates).
**Plans**: 1 plan (`05-01-PLAN.md` retained as the live `////` target for `binance/rest.gleam`; its VU Task 3 is historical).

Plans:
- [x] 05-01 Task 1/2 (DONE 2026-11-25): `binance/rest.gleam` decodes real `/api/v3/klines` arrays into standard `SourceBar`s — **domain code, retained**. R78.
- [x] 05-01 Task 3 (historical, discarded 2026-11-27): the polling feed / App wiring was VU code; its SUMMARY is archived in `deprecated/2026-11-27-vu-cleanup/`.

### Phase 06: App interaction + self-review — HISTORICAL (discarded 2026-11-27)
**Status**: all chart-widget interaction work was VU-layer code and was removed with the GUI layer. The audit's domain lessons (R82 evidence discipline) are recorded in `docs/RULINGS.md`; plans and audit archived in `deprecated/2026-11-27-vu-cleanup/`. Do not execute.
**Depends on**: Phase 05 (domain data).
**Plans**: 3 plans, archived.

### Phase 07: Native stream — HISTORICAL (discarded 2026-11-27)
**Status**: D1 (the provider refuses a kline the exchange has not closed) landed in the domain layer and is kept. The rest of this phase was VU mechanism (`on_event → Msg → update`, publish-process ordering) and was discarded. The Phase 07 working-tree draft was deleted from git stash on 2026-11-27 (`git stash list` is empty); it was never a deliverable or design source. Plans archived in `deprecated/2026-11-27-vu-cleanup/planning/phases/07-native-stream/`; do not execute them.

### Phase 08: GUI rewrite — HISTORICAL (discarded 2026-11-27)
**Status**: owner's 2026-11-26 ruling that glibe's GUI layer had zero original value led to the opposite action from rewriting it: on 2026-11-27 the whole layer was deleted, zero code移植, and glibe became a pure domain model. No app/view/engine modules exist. The four GUI-rewrite plans were abandoned and archived in `deprecated/2026-11-27-vu-cleanup/planning/phases/08-gui-rewrite/`. The ruling source is retained at `docs/ISSUE-2026-11-26-gui-rewrite.md`; do not execute these plans.
**Plans**: 4 plans, archived.

## Progress

| Phase | Plans Complete | Status | Completed |
|---|---|---|---|
| 1. Plan-reference integrity | 1/1 | Done | 01-01 done 2026-11-21 (24 plan refs repointed, archived paths zero, full gate green) |
| 2. Domain stream completion | 2/2 | Done | 02-01 + 02-02 done 2026-11-23; four timeframe steps + leaf/branch helpers filled with O(1) stream bodies |
| 3. App view publish path | 3/3 | Discarded 2026-11-27 | VU mechanism removed; domain-side gate kept; plans archived |
| 4. Full gate green | 1/1 | Done | 04-01 done 2026-11-24: six gates exit 0; re-measured 2026-11-27 after VU cleanup (109 tests, WAE 0) |
| 5. Live feed | 1/1 | Domain part kept | 05-01 REST decode retained; polling feed / App wiring discarded 2026-11-27 |
| 6. App interaction + self-review | 3/3 | Discarded 2026-11-27 | VU chart interaction removed; plans + audit archived |
| 7. Native stream | superseded | Discarded 2026-11-27 | D1 (closed-bar filter) kept in domain; VU mechanism plans archived |
| 8. GUI rewrite | 0/4 | Discarded 2026-11-27 | GUI layer deleted, zero移植; plans archived; ruling kept in `docs/ISSUE-2026-11-26-gui-rewrite.md` |
| 9. Clean-up VU | 2/2 | Done 2026-11-27 | pure domain model retained; 28 VU tests/modules/docs removed; 23 domain modules; 109 passed |
| 15. State dict for indicators (R92) | 1/3 | In progress | 15-01 done 2026-12-06: IndicatorKey + fixed tuple container, +7 tests (144 passed); KDJ / Bollinger+SMA migration pending |

### Phase 15: State dict for indicators (R92)
**Goal**: indicator process state moves from wide `DataBar` fields into one
`Dict(IndicatorKey, fixed tuple)`; assemble a flat `DataBar` once at stream end
(27–31× isolated, `docs/ISSUE-2026-12-06-perf-state-dict.md`).
**Depends on**: Phase 10 (`databar_dict` model).
**Plans**: 3.
- [x] 15-01 (DONE 2026-12-06, `15-01-SUMMARY.md`): `IndicatorKey` + `IndicatorState`
  tuple + `StateDict` container in `indicator_state.gleam`; zero behaviour change.
- [ ] 15-02: migrate KDJ cached extrema into the dict (values looked back from
  `databar_dict`, UC-64 amortisation unchanged); stream-end one-time assembly.
- [ ] 15-03: migrate Bollinger Welford / SMA five series by measured speed.

Phases 01–02 + 04–05(domain) + 09 remain. R74–R83 recorded in `docs/RULINGS.md` / `docs/STATE.md`; the VU-era review record is archived in `deprecated/2026-11-27-vu-cleanup/docs/`. Working rules: `.planning/GDLTDD.md` (doc → types → skeleton → RED → GREEN → six gates → SUMMARY).
