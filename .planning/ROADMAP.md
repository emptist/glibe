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
| 15. State dict for indicators (R92) | 1/3 | In progress | 15-01 done 2026-12-06: IndicatorKey + fixed tuple container, +7 tests (144 passed); 15-02/15-03 PLAN ready 2026-12-07 |
| 16. Top-down app structure | 3/4 | In progress 2026-12-07 | 16-01/16-02/16-04 done: 3-probe experiment, provider Account types, Broker variants; 16-03 auto+manual pending. 147 passed; WAE +1 = broker_at birth todo |
| 17. Assignment fixes | **1/3** | In progress | 17-01 **DONE 2026-12-08** (`6fd9f49`): `databar_processing` no longer takes the settings bag — it derives this interval's numbers from the closed `SourceBar` variant at the head of `sourcebar_list`; each step receives only the value its own body reads. 155 passed. 17-02 / 17-03 pending |
| 18. Signal / strategy | 0/2 | Planned 2026-12-07 | 18-01 four states / 18-02 function module; owner settled, no decisions pending |
| 19. Closeout | 0/1 | Planned 2026-12-07 | WAE **9** item-by-item (8 IB skeleton + 1 `broker_at` birth todo) + six gates + mutation-proven guards |
| 20. Top-down structure repair | 1/5 | In progress 2026-12-09 | 20-02 DONE (`archived_databar`, 159 passed); 20-01 gate/convert (R93 §2.2/§2.3) · 20-03 部门层 · 20-04 路由+birth · 20-05 上一根 bar 传参（R93 §3.2） |
| 21. kdj rsv + indicators on archived_databar | 0/4 | Planned 2026-12-09 | owner 批注（`kdj.gleam:18-24`）：21-01 `DataBar.rsv` 字段 · 21-02 5 处 A 类读点接 `archived_databar` · 21-03 退役 sma 旧链 · 21-04 Signal 四态（glib 六态 = ibOptions 遗留） |

### Phase 15: State dict for indicators (R92)
**Goal**: indicator process state moves from wide `DataBar` fields into one
`Dict(IndicatorKey, fixed tuple)`; assemble a flat `DataBar` once at stream end
(27–31× isolated, `docs/ISSUE-2026-12-06-perf-state-dict.md`).
**Depends on**: Phase 10 (`databar_dict` model).
**Plans**: 3.
- [x] 15-01 (DONE 2026-12-06, `15-01-SUMMARY.md`): `IndicatorKey` + `IndicatorState`
  tuple + `StateDict` container in `indicator_state.gleam`; zero behaviour change.
- [x] **15-01 REVERTED 2026-12-16 (R103)**: the container is **DELETED**
  (`src/glibe/indicator_state.gleam` + its test gone; 162 passed, five gates 0,
  WAE 9). Owner 2026-12-16: *"严禁再出现一堆数字的tuple"* — and the 13-slot
  UNTITLED tuple was in fact **against R92 itself** (R92 wanted one dict PER
  indicator, so each could have its own value type; one shared dict forces one
  shared value type ⇒ unnamed slots). It was also never used: production zero
  references, and its own 30-line header made it look finished. **R92's ruling
  stands; its implementation never existed.** The redo (below) must follow
  **R103**: the carrier is a helper type or a dict, chosen by cost; a helper
  type is named `pub type OriginalTypeNameHelper`; **no tuple of numbers, ever**.
  ⇒ The redo FIRST needs each indicator to have its own type (R32/R46) — a
  helper type must hang off a type that really exists.
- [ ] 15-02 (**PLAN ready 2026-12-07**): migrate KDJ cached extrema into the dict (values looked back from
  `databar_dict`, UC-64 amortisation unchanged); stream-end one-time assembly.
- [ ] 15-03 (**PLAN ready 2026-12-07**): migrate Bollinger Welford / SMA five series by measured speed.

### Phase 16: Top-down app structure (owner 2026-12-07, task part 1)
**Goal**: top-to-bottom app structure + type deployment. One `Desk`; analysis / trading
departments; trading supports auto + manual. Design spec `docs/DESIGN-2026-12-07-top-down-app-structure.md`.
**Depends on**: Phase 15 (uses `indicator_state` container). **Plans**: 4.
- [x] 16-01 (DONE 2026-12-07): S12 experiment — THREE skeletons (A union / B separate / C hybrid)
  in `/tmp/glibe-shape-probe/`, compiler-measured FINDINGS. Recommended C (variant Broker +
  per-provider Account), the only shape satisfying both L5077 single Dict and R85. Zero `src/` change.
- [x] 16-02 (DONE 2026-12-07, `b3697a6`/`7c62547`): provider-specific Account types in own folders
  (`binance/account.gleam`, `ib/account.gleam`), shape tests, 145→147 passed.
- [ ] 16-03: trading department auto + manual path skeletons (spec + shape tests; no invented
  Account/Order/Fill fields).
- [x] 16-04 (DONE 2026-12-07, `e989639`/`594dabb`): Broker → `BinanceBroker | IBBroker` variants,
  per-provider account read/write; `broker_at` miss birth left as `todo` (provider source belongs to
  Phase 17 feed — no fabricated default). 147 passed; WAE +1 = that todo.

### Phase 17: Assignment fixes (four owner annotations 2026-12-07)
**Goal**: G1–G3 — the same "ownership / parameter" defect class, fixed together (补课铁律).
**Depends on**: Phase 16. **Plans**: 3.
- [x] 17-01 (DONE 2026-12-08, `6fd9f49`): removed the 12-field `IntervalSettings` bag from
  `databar_processing` (new annotation overrides R91; `config.gleam` kept per R46). The pipe
  derives this interval's numbers from the closed `SourceBar` variant at the head of
  `sourcebar_list` and hands each step only what its own body reads. 155 passed; six gates 0.
- [ ] 17-02: `sourcebar_gate` — **superseded in shape by R93 (2026-12-09)**: the gate returns
  the **SourceBar variant**, and a NEW `timeframe.sourcebar_to_databar` does the conversion
  before the bar becomes `working_databar`; the call site is a step inside `databar_processing`
  (R93 §2.1). R71 (stay in `timeframe`, do not delete) still holds.
- [ ] 17-03: split `desk_ingest.feed` by R50/R80 ownership (decide from ownership, not "looks messy").

### Phase 18: Signal / strategy (owner settled, not pending decisions)
**Goal**: Signal four states `Buy/Hold/Sell/Watch` (L5579); strategy as function module, non-container
(L5579/5966/6375/7182/7536). **Depends on**: Phase 17. **Plans**: 2.
- [ ] 18-01: Signal three → four states; no Action type; wire spelling codec-only (R21).
- [ ] 18-02: strategy function module skeleton + wiring into `databar_processing`.

### Phase 19: Closeout
**Goal**: WAE 9 warnings resolved item-by-item (no baseline-raising), six gates green, docs synced,
guards mutation-proven. **Depends on**: Phases 15–18. **Plans**: 1.
- [ ] 19-01: classify all 9 warnings; mutation-test a guard; sync ROADMAP/docs.

### Phase 20: Top-down structure repair (owner 2026-12-09; R93 + audit findings)
**Goal**: the top-down structure owner says was never really built — **Desk 之下分分析 / 交易
两个部门，交易同时支持自动 + 手动** — plus the three `timeframe` improvements of R93.
**Depends on**: Phase 16 (four-level skeleton exists), Phase 17 (17-02 is R93 §2).
**Plans**: to be written with the create-plans skill (P stage) before any code.
- [ ] 20-01: **R93 §2 / R95** — **DONE 2026-12-11** (`2e012aa` RED → `f4c41b9` GREEN):
  the handover between the two eras. `sourcebar_gate(sourcebar)` returns the
  qualified SourceBar (no Timeframe in or out); NEW `sourcebar_to_databar(
  timeframe, sourcebar)` records it in `sourcebar_list`, numbers it with
  `next_idx` and writes `working_databar`; `databar_processing` is the INNER
  pipe only; NEW `sourcebar_ingested` is the OUTER pipe
  (`sourcebar_to_databar |> databar_processing |> working_databar_archived`).
  `databar_processing` does NOT take a `databar` argument (glib's is not
  ported). `working_databar_born` retired. 172 passed, five gates 0, WAE 9.
  **Still open**: `growing_target_sourcebar` pairing (R93 §2.3.1 — the field
  stays, the gate must consume it) and `apply_manual_strategy` (Phase 18).
- [ ] 20-02: **R93 §3** — `Timeframe.archived_databar`: `working_databar_archived` assigns the
  just-archived bar to it, so the next bar reads `idx` and the previous bar's computed values
  (SMA series, bb lines, KDJ state) without re-querying `databar_dict`. Readers: the SMA /
  Bollinger / KDJ / leaf steps and `strategy`. MUST NOT replace `databar_dict` (R93 §1).
  **DONE 2026-12-09** (`bf103d0` RED → `6e3fe15` GREEN): field added, writer
  `working_databar_archived`, first reader `calc_sma` (the dict lookup stays as the fallback
  for the first bar). 159 passed; five gates 0; WAE still 9. **It is a SEMANTIC change, not a
  speed-up** (R93 §3.1).
- [ ] 20-05: the other 5 of the 6 "read the previous bar" sites (R93 §3.2/§3.3) — the pure
  modules must not touch the dict at all (owner 2026-12-09: *"模块之外也不应该需要
  dict.size之类的东西，因为你所有的之外都是从timeframe里面call的，所以function参数设计好
  就可以直接传递需要的东西"*). **PARTIAL DONE 2026-12-09** (`3b47d53` RED →
  `98e980a` GREEN): `leaf.cma_value` · `bollinger.sigma_value` · `kdj.kdj_value` are the
  new pure steps; `sma_stream` now delegates to the pure `sma.sma_value`; `leaf.gleam` no
  longer imports `gleam/dict` at all. 165 passed, numbers unchanged. **Remaining**: retire
  `sma.sma_stream` / `sma.sma_series` (production-dead, kept only as a test baseline) and
  move the remaining dict reads into the `timeframe` adapters.
  **⚠ 2026-12-09 owner 批注（`src/glibe/kdj.gleam:18-24`，R94 §1）**：kdj 仍未用上
  `archived_databar`；**其他指标同样存在**（实测 A 类 5 处：sma ×1、bollinger ×1、
  kdj ×2；B 类 2 处按算法定义仍须查 dict）。⇒ **20-05 的剩余部分与 20-06 是同一件事**。

### Phase 21: kdj 的 rsv 字段 + 指标接上 archived_databar（owner 2026-12-09 批注，R94）
**Goal**: owner 批注的两条真缺口 —— ① kdj（及其他指标）**没有利用
`archived_databar`**；② **`databar` 应该存 `rsv`**（*"glib如果按照我要求做的，就必定存了"*
—— 实测 glib 没存，是 ibOptions 之后的新要求）。**Depends on**: Phase 20（20-05 剩余）。
**Plans**: 待写（下次会话按 create-plans skill 先出计划）。
- [x] 21-01: `DataBar` 新增 `rsv: Float`（R32 按所有权加字段；WRITER
  `timeframe.calc_kdj`，READERS 策略/图表层；写进 `databar.gleam` 的 R47 声明）。
  **DONE 2026-12-11** (`4bf6997`): 字段落地，出生 0.0；`kdj.kdj_value` 现在**返回**
  RSV 而不丢弃；测试钉住归档 bar 带着 RSV。
- [x] 21-02: A 类读点改由 `timeframe` 侧把上一根**作为参数**传入
  （kdj ×2 · sma ×1 · bollinger ×1）。**DONE 2026-12-11** (`61e89a2`): 五个函数
  都收 `previous_databar: Option(DataBar)`；**`dict.size` 从指标模块彻底消失**
  （owner 2026-12-09 点名的那一处）；剩下的 dict 读只有 B/C 类（离场根、KDJ 区间
  重扫）—— 按算法定义必须。175 passed。
- [x] 21-03: 退役 `sma.sma_stream` / `sma.sma_series`。**DONE 2026-12-12** (`387ffd8`):
  `sma_series` 生产零调用（只被 `sma_step_test` 当基准）；`sma_stream` 唯一的生产
  调用方（kdj 算 M）改用纯 `sma.sma_value` 后也空了 ⇒ 两者皆删。
  `sma.gleam` 现在 4 个函数，**连 `gleam/dict` 都不 import**。
  **基准改了**：`sma_step_test` 不再对比旧实现，改为钉**手算期望值**（10/15/25）——
  *退役的函数不能只为让测试绿而留着*。170 passed。
- [x] 21-05: **删 `Timeframe.next_idx`**（owner 2026-12-11 判断成立，R97/R100.1 完成分析，
  **DONE 2026-12-13**）：`archived_databar.idx + 1`（None→0）逐拍等价。
  ⚠ 关键时序：`sourcebar_to_databar` 是管道第一步，此刻 `working_databar` 已被归档
  清空 ⇒ **拿不到 `working_databar.idx`，只能用 `archived_databar.idx`**。
  还要改 `databar.gleam:191` 的失真声明（*"idx is `Timeframe.next_idx`"*）。
- [ ] 21-06: **指标层的"拆了又装"与"数字游戏"**（owner 2026-12-15，**R101**）。
  **Issue 报告**：`docs/ISSUE-2026-12-15-metric-layer-detour.md`
  （含：glib timeframe 的四条权威依据 · 三处我做错的地方 · 混乱全清单 · 命名对照表 ·
  执行批次表 · **§10 参数设计病根 + 剩余数字游戏全清单 + 旧测试逐份核对 + 每批 RED 钉什么**）。
  **交接班**：`docs/HANDOVER-2026-12-24-metric-layer.md`（**新会话先读这一份**）。
  **状态：batch 1 Leaf DONE · batch 2 KDJ DONE · batch 3 Bollinger 待做 · batch 4 SMA 待做。**
  - [x] **batch 1 — Leaf**（`babfff5` RED → `17446a2` GREEN）：删 `cma_value`（拆了又装
    那层，3 个裸数字）；参数改 `archived_databar`；命名整改（`after`/`base`/`the_leaf`/
    `written_databar`/`old`/`cur`/`working.idx`）。
    ⚠ **形态以 glib 为准**（`leaf_cma` 返回**数值**，timeframe 组装 bar，不嵌套）——
    我一度改成"返回 bar"，那会逼出嵌套，是发明形态，已回退。
  - [x] **batch 2 — KDJ**（`d0e6011` RED → `19c1361` GREEN）：**8 层 → 5 个函数**
    （1 入口 `kdj_stream` + 4 个算法函数 `rsv_extrema`/`batch_window`/`fold_window`/
    `fold_extrema`）。删 `kdj_value`（**6 个裸数字**）、`kdj_stream_with`（转发层）、
    `previous_kdj`（把 bar 拆成 (k,d)）；`kdj.gleam` 338 → 296 行。
    ⚠ **glib 形态为准**：`kdj` 收 bar + 历史、返回**写好的 bar**（glib `kdj.gleam:15-72`），
    只换载体（list → dict + `archived_databar`）。
    ⚠ **旧测试删除而非改写**：`kdj_rsv_test.gleam`（直接测 `kdj_value`）与
    `pure_functions_take_values_test` 的 `kdj_value` 绑定**都删了**；新增
    `test/kdj_step_test.gleam`（5 个端到端断言，**全走 `kdj_stream` 一个入口**）。
    ⚠ 我这次测试数据错了一次：archived bar 必须带它自己的 `kdj_h`/`kdj_l`
    （生产一定有，我漏了 ⇒ 窗口极值变 0 ⇒ K 算错）——**测试数据必须符合生产不变量**。
  - [x] **batch 3 — Bollinger**（issue §10.4 + **§11**）：**glib 的形状是答案** ——
    glib 有 `SigmaState` 与 `Band` 两个 record（`glib/src/glib/bollinger.gleam:51/69`），
    `sigma_add` / `sigma_remove` 收的是 record 而非四个裸数字 ⇒ **glib 从来没有数字游戏，
    是 glibe 2026-12-09「纯函数只收值」那一步拆坏的**。
    - **施工单（2026-12-25）**：`docs/BATCH3-BOLLINGER-2026-12-25.md`
      （目标形态 + RED 该钉什么 + **G1-G5 五个规格缺口**）。
      ⚠ **该施工单的 G1-G5 已被 owner 2026-12-25 的判词取代** ⇒ 以 **issue §11** 为准。
    - ✅ **最终形状（issue §11）**：**`bollinger.band(working, archived, dict, settings) -> DataBar`**
      —— 一个入口、**无裸数字参数**、settings 整个传进来、`SigmaState` 一个 record、
      **没有 `Band`**（建了就要立刻拆进 bar ⇒ 那正是"拆了装"）。
      删 `sigma_value`(6 裸数字) / `band`(7 元 tuple) / `write_band` / `sigma_stream`(撒谎的名字)；
      中轨的 case 从 timeframe 搬进 bollinger（布林线的算法归布林线模块，R80/R81）。
      测试侧：三处 `IndicatorNumbers` 11 字段副本收进 `test/fixture.gleam` 一处。
      **168 passed · 六门禁 0 · WAE 9。**
    - ⚠ **G1 待裁决**：目标签名缺中轨 `bb_m`，与 issue §10.10 的 RED 期望**自相矛盾**
      ⇒ RED 写不出来。倾向：加 `bb_m: Float` 参数（`calc_bb` 的就地 case 结果直接传进去）。
      ⚠ **G2**：`Band` **不写 `bb_sigma`**（glib 里也是死字段，R105 判据②）。
      ⚠ **G3**：issue §10.3 的 `Band` 字段顺序是笔误（已改成 glib 实况）。
      ⚠ **G4**：`test/glibe/sma_step_test.gleam` **是空文件** ⇒ 手算基准已丢（属 batch 4）。
    - RED：端到端走**一个** `sigma_stream`（收 bar + 上一根 + dict + 窗口 + **中轨** + 宽度），
      断言 bar 上的 `bb_m` / `bb_u3` / `bb_l3` / `bb_u2` / `bb_u1` / `bb_l1` / `bb_l2`
      与 `sigma_n` / `sigma_mean` / `sigma_m2`。
    - **先删** `test/glibe/pure_functions_take_values_test.gleam` 里那四个
      「纯函数只收值」的测试（**它把病当成了规格**）+ `test/sma_stream_test.gleam`
      （随 `sma_value` 一起删）。
    - GREEN：删 `sigma_value`（6 裸数字）· `band`（7 元 tuple）· `write_band`；
      `sigma_add` / `sigma_remove` 改收 record；新增 `sigma_stream` 返回写好的 bar。
    - ⚠ **D-1 待 owner 一句话**：record 叫 `SigmaState` / `Band`（glib 的名字）
      还是 `XxxHelper`（R103 的规则是为"挂在真实 type 上的 helper"定的，
      这两个是独立值 ⇒ 规则可能不适用）。
  - [x] **batch 4 — SMA**（issue **§13**）：owner 2026-12-26 追问后落地 ——
    *"参数设计应该使用完整 type records，不应该拆成数字，如果为了抽象出一种方法而搞数字游戏，
    那不如不要抽象"* ⇒ **抽象留着（两个使用者：五条 series + KDJ 的 M）**，**数字游戏删掉**。
    - 形状（glib 两层，载体 list→dict）：`sma.sma_series(working, archived, dict, settings,
      series)` + `sma.sma(working, archived, dict, window, raw_of, mean_of, set_mean)`。
      glib 的 `sma_of`/`set_sma_of`/`size_of` 不抄（owner 12-12 骂过的名字）⇒ 字段与窗口就地展开。
    - **删**：`sma_value`（5 裸数字）· `timeframe.calc_sma`（拆 bar 那层）· 五个 `calc_sma_*`
      ⇒ 一个 `calc_sma_series(timeframe, settings, series)`；KDJ 的 M 改调 `sma.sma(..)`。
    - **G4 结清**：手算基准 10/15/25 重建在 `test/glibe/sma_step_test.gleam`。
    - **165 passed · 六门禁 0 · WAE 9**。
  - [ ] **batch 5 — 命名收尾**：按 issue §4 扫全仓（含 `docs/`、`.planning/` 历史文档）。
  - [ ] **待 owner 一句话**：指标层返回数值（glib 形态）还是更新后的 bar？
    KDJ/Bollinger 写多个字段，若返回 bar 会像 leaf 那样被迫嵌套。
- [ ] 21-07: **fixture 的覆盖面**（owner 2026-12-11 追问）：现在 7 个文件 import 它，
  但**至少 13 处仍手写全字段**（含我 12-11 新增的 1 处）⇒ 它没消除重复，形同虚设。
  要做的是**让 fixture 覆盖测试真正需要的那几种形状**，把那 13 处收拢。
- [ ] **21-08: 全局扫除垃圾代码**（owner 2026-12-27 逐字：*"全局扫除垃圾代码是你的
  使命，按照 PDCA 流程去做即可。Plan，然后 GDLTDD"*）。
  **计划**：`docs/ISSUE-2026-12-27-global-cleanup.md`（五条判据 G1-G5 + 扫描结果 +
  批次表 + 风险）。**机制**（两个都会大声响）：
  `scripts/check-split-types.sh`（G1 拆骨，38 个已登记）·
  `scripts/check-dead-code.sh`（G2 无读者，42 个已登记，理由见 `docs/DEBT-REGISTER.md`）。
  - [x] **21-08-1 机制 + 欠账登记**：两个脚本 + `DEBT-REGISTER.md` + 允许清单；
    **探针自证**（塞一个死函数 ⇒ 脚本红 ⇒ 移除 ⇒ 绿）。
  - [x] **21-08-2 A2+A3（IB）**：**一个** `accumulate(growing_ib_sourcebar,
    arriving_ib_sourcebar, target_interval)` —— 九个 `five_second_to_*` 全删（那九个名字
    = `Interval` 的九个变体手工抄成的 ⇒ R102 一个概念一个名字）· **八参数函数类型删**
    （R107 拆骨）· 变体选择收进 `first_ib_sourcebar` / `merged_ib_sourcebar`（Gleam 不能
    泛型构造变体 ⇒ 代价只付一次）· **修真缺陷**：`sourcebar_closed(IntervalOneMinute, _)`
    从 `True` 改成 `seconds % 60 == 0`（唯一读者是五秒合成 ⇒ `True` 会让一分钟产出 12 根）。
    **172 passed · 六门禁 0 · WAE 9**；见 issue §11。
  - [x] **21-08-3 A1（binance）**：**删掉 `build_binance_kline`**（R107 拆骨：12 个裸参数）——
    解码处按 interval 取**构造子**（Gleam 构造子是一等值）⇒ **12 个字段名只写一遍**；
    新增 `decode_picks_the_variant_of_the_interval_test`（九个周期的变体映射，变异测试验过有牙齿）。
    **173 passed · 六门禁 0 · WAE 9**；见 issue §12。
  - [x] **21-08-4 G3**：**注释引用正确性**（R83 第 4 条：只写系统里真实发生的事）——
    修 8 处：`databar.gleam:161`（`sma_stream` ⇒ `sma.sma(..)`）· `kdj.gleam:48-53` 与
    `test/kdj_step_test.gleam:3-7`（八层结构 ⇒ 正面陈述）· `bollinger.gleam:18-25`
    （「WHAT CAME BEFORE」⇒ 保留 owner 逐字 + 正面陈述）· `kline.gleam:251/377/552` 与
    `ib/sourcebar.gleam:370`（混引 `R23/R37` ⇒ `R13`）。
    ⚠ **G3-3 是误判**：`timeframe.gleam:315` 引的是 **glib 的** `sourcebar_export.accumulate(..)`
    —— 真实存在（`glib/src/glib/sourcebar_export.gleam:41`）⇒ 代码不动。
    **173 passed · 六门禁 0 · WAE 9**；见 issue §13。
  - [x] **21-08-5**：`Timeframe.next_idx`（12 处）· `cma_value`（6 处）等**已删符号的残留引用** ——
    逐处判定"owner 逐字（保留）还是撒谎（改正）" ⇒ **改 20 处**；
    **新机制**：`scripts/check-dead-symbols.sh` + `docs/DELETED-SYMBOLS.txt`
    （R83 第 4 条：活动文档只写真实发生的事）⇒ 变异测试验过**会红到 file:line**；
    新判词 **R109：机制必须先证明它会红**。
    **173 passed · 六门禁 0 · WAE 9 · 三机制绿**；见 issue §14。
  - [x] **21-09-1**：**R110** —— "一个 record 取代一个数字 ⇒ 那些只为找回它的查表也一起消失"
    （owner 2026-12-29 逐字）⇒ `desk_ingest.feed(..)` 不再把 `archived_databar`
    按 idx 查回 dict（它**就是**刚写进 dict 的那个 `working_databar`，同一处更新）；
    `gleam/dict` import 删除 ⇒ **174 passed · 六门禁 0 · WAE 9 · 三机制绿**；见 issue §15。
  - [x] **21-09-2**：删 `sma.gleam` · `timeframe.gleam` `leaves` 两条 **idx−1 fallback**
    ⇒ 先把 `test/fixture.gleam` 改忠实于生产（已核旧测试不变）⇒ RED（2 failures，`77ff0a5`）⇒
    GREEN（**176 passed · 六门禁过 · WAE 9 · 三机制绿**，`73ffb3d`）。见 issue §16 / RULINGS R110 补记。

- [ ] **Phase 22: 自上而下骨架重建与现有实现处置（当前主线，2026-12-29 owner 指令）**
  - **起因（owner 判词）**：之前的 AI 在整体布局未做好时就开始局部 implementation；现有实现**暂时保留**，
    明显错误已先清一批并落纸；此后**自上而下 skeleton → unit test → 自上而下实现**，最后对现有实现
    按档处置（采纳 / 部分采纳 / 替换 / 局部替换 / 移入 `deprecated/` / 测试完成后删除）。
  - **路线 law R111**：BEAM 为主；Gleam 主语言（对人清洁极简），Elixir（AI 少错）；本项目 = Gleam + BEAM；
    glibe 成功则停 `exib`，失败则基于 glibe 积累由 AI 用 Elixir + BEAM 开发 `exib`。
  - **总纲**：`.planning/phases/22-top-down-rebuild/22-00-MASTER-PLAN.md`
  - **交接与新会话入口**：`docs/HANDOVER-2026-12-29-top-down.md`
  - 进度：**22-01 DONE 2026-12-29**（`a5b28b3`，`scripts/check-provider-boundary.sh`，4 处变异全验红，`22-01-SUMMARY.md`）；
    **22-02 DONE 2026-12-29**（`7b07553`，`22-02-SIGNAL-CONTRACT.md`：辨声出 AI 代码块与 owner 逐字、核回价格过滤 2026-11-01 原话、新增待裁决 S1/S2）；
    **22-03 DONE 2026-12-29**（STATE 加 2026-12-29 最新节、DEVELOPER_GUIDE/desk.gleam `////` 去掉已移走空目录与假「无 todo」陈述、WAE 9 准确构成核正为 IB 8 条 + `desk.gleam` `broker_at` 1 条）。
    **S1/S2 已于 2026-12-29 22:17 / 22:27 由 owner 裁决（R112 + 补正）**：type `Action`（analysis phase），上一根 `Buy/Hold` ⇒ `Hold` 否则 `Watch`，首根 `Watch`；PENDING_DECISIONS 只剩 C、E1。
    **22-04 DONE 2026-12-30**（骨架 `src` `3249f64` + 形状 `test` `dca3146` 分开 commit；`22-04-PLAN.md` / `22-04-SUMMARY.md`；180 passed，4 机制绿，新增 9 条骨架 WAE 全部逐条入 gap list 未用 `_` 静音，当前 WAE 18 随骨架登记跟踪到 Checkpoint C 归 0）。
    **22-05 DONE 2026-12-30**（`22-05-TIMEFRAME-CONTRACT.md` + S12 编译探针归档 `s12-probe/` + `22-05-SUMMARY.md`；`src/` 仅 3 个模块 `////` 指针修订；settings 四切片、内管拉直 `apply_manual_strategy`、`sma_mean` 方案乙、`KdjHelper`（R114 定名）、`desk_ingest` 薄路由保留（R114））。
    **Checkpoint B 已过（owner 2027-01-01「有680.77积分，你可以按计划继续」）**。
    **22-06 DONE 2027-01-01**（Step B 骨架 `5daa824` → 纯测试 RED `58bdd5c` + `a2ff790`（171 passed, 20 todo 失败）→ 纯实现 GREEN `cd1e52e`（191 passed, no failures）；旧 `trading/signal.gleam` 删除，`DataBar.action: Action` 与 `apply_manual_strategy` 落地；WAE 14，22-04 action 4 条 WAE 清零）。技术选型与命名已由 owner R113/R114 定为 AI 自裁（见 R114 自裁表），不再逐题问。
    **22-07 DONE 2027-01-01**（Step B `d49460d` → 纯测试 RED `a7123b4`（192 passed, 3 todo failures）→ 纯实现 GREEN `095235c`（195 passed, no failures）；KDJ 4 元 tuple → `KdjHelper` record、窗口参数打包 `KdjWindow`，`SPLIT-TYPE-ALLOWED` 删 3 条（29→26 条登记），代码 `#(` 为 0；WAE 回到 14；settings 切片与 `sma_mean` 按契约 §7 并入 22-08）。
    **22-08 DONE 2027-01-01**（Step B `3c539b8` → 纯测试 RED `b191492`（161 passed, 38 todo failures）→ 纯实现 GREEN `50c7bcf`（199 passed, no failures）；内管无 `indicator` 包装层一条直管、四切片替换与 `MovingAverage` 改名、`sma_mean` 1 参纯递推、删 `interval.all()` 改两个 9 臂穷尽 `case`（方案乙）、删 `feed`/`desk.broker_at` 改薄路由 `ingest_sourcebar`（gate 先行、`missing_broker` 不覆盖已有 broker、D1 准入守卫、返回 `Result(Desk, IngestError)`）；9 条临时骨架 WAE 清零，`broker_at` 消基线 1 条 ⇒ IB 基线 **9→8**，当前总 WAE **13**（IB 8 + `price_filter` 2 + R115.1 挂账 3）；`SPLIT-TYPE-ALLOWED` 删 6 条至 20 条登记）。
    **22-14 DONE 2027-01-01**（五通道官方完结事实卡 `22-14-PLAN.md` §1 + `22-14-SUMMARY.md`；22-14a Step B `1429bd7` → RED `e28a0d0` 201 passed, 2 failures（Binance WS `Some(False)` 漏进 dict/branch 实证）→ GREEN `3939a9e` 203 passed（gate 拒 `Some(False)`/`NotClosed`，接纳 `Some(True)`/`None`，`closed` 有读者）；22-14b C1 `a5771bf` 203 passed, 3 failures → R19 替换 C2 `0bec4dc` 201 passed, 5 failures → GREEN `107163a` 206 passed（`accumulate` 边界到达根不再丢而是开新桶、`sourcebar_closed` 日/周/月去裸 `True` 改真 UTC 网格含闰年）。零系统时钟比较、零 timer/poll；IB `historicalDataUpdate` partial 禁直喂契约写进 `ib/sourcebar.gleam` `////` 交 22-11c；`sourcebar_gate` owner 批注原字保留待确认；WAE 13）。
    **22-09 DONE 2027-01-01**（PLAN `b5467df` → Doc `84f4f13` → RED `de236ea`（207 passed, 1 failure）→ GREEN `d503f69`（208 passed, no failures）；`lower_case_type_name` 改回整名 `"yin_branch"`/`"yang_branch"` 合 NAMING 1.25；实测 `leaf_depth` 在 glib 也无生产调用方、move 两函数读者在 View/报告层（总纲 §5.4 延后）⇒ 不造假 `src/` 调用，留 R105 欠账并强化断言与 3 变异验红；`next_*_branch`/`leaf_cma` R107 核查不改签名；`DEAD-CODE-ALLOWED` 非注释 37→35；WAE 13）。详见 `22-09-SUMMARY.md`。
    **22-10 DONE 2027-01-01**（PLAN `eadefd3` → 纯 test RED `77e5084`（208 passed, 7 todo failures）→ 纯 src GREEN `0e936d5`（**215 passed, no failures**）：`price_filter.check` 按 owner 2026-11-01 两不等式填体（buy `price <= cma*(1+tol)`、sell `price >= cma*(1-tol)` ⇒ `PriceCheckSilent`，否则 `PriceCheckVoiceConfirmation`），容差只读 `request.tolerance`；4 变异验红；`DEAD-CODE-ALLOWED` 保留 `check` 条目（填体后成真 G2 候选仍绿）；WAE **13→11**（IB 基线 8 + R115.1 挂账 `account_entry_applied` 3，已裁定落地非基线骨架 WAE 清零；`AccountEntry` 与 `account_entry_applied` 按 R115.1 暂停待 22-13）。详见 `22-10-SUMMARY.md`。**Checkpoint C 已到达，按 owner 指令停下汇报，不自行进入 Stage D 或 22-13**。
    **R115 修订（owner 2026-12-31 00:29 law，`docs/RULINGS.md`）**：① 交易严格按 broker API、禁预抽象通用 trading types（非 OOP）、Binance 为主、先参考 seib（`~/gits/hub/tools_ib/seib`）与 ibOptions（`~/gits/hub/ibOptions`）；Binance 手工/自动交易 types 研究属分析设计工作，**等积分足够时做**（任务 **22-13**，方法文档 `22-TRADING-RESEARCH-METHOD.md`），本次只记方法。22-10 原「统一 `AccountEntry` 入口」范围作废，`AccountEntry`/`account_entry_applied` 暂停填体待 22-13 裁定。② sourcebar 完结先看 provider API（自带标识 / 无标识 / 需自拼装），时钟比较仅最后办法；原决策 C 撤题，新增任务 **22-14** 修 `sourcebar_gate` 与 `closed` 0 读者缺口（方法文档 `22-SOURCEBAR-CLOSED-METHOD.md`）。
  - 任务序列：~~22-01 守门机制~~ → ~~22-02 信号/价格规则原话核查~~ → ~~22-03 清理收尾核验~~ →
    Checkpoint A → 22-04 交易/信号四态空骨架 → 22-05 Timeframe/指标/KDJ 契约 → Checkpoint B（请 owner 看骨架）→
    22-06 四态 GREEN → 22-07 KDJ 四元组 record 化 → 22-08 内管管道/desk_ingest → 22-09 leaf/branch 读者归位 →
    22-10 交易 body（价格把关）→ Checkpoint C → 22-11a/b/c 出口与 provider SKELETON（WAE → 0）→ 22-12 废弃终检。
    **22-15 DONE 2027-01-01**（PLAN `b4c0172` → Step B `468c6d9`+补导入修复 `926a049` → R117 更名 `8b10df1`/`05906ba` → 纯 test RED `d8b85b7`（`215 passed, 10 failures` 全为新骨架 `todo` 崩溃）→ 纯 test 变异补强 `def1f84` → 纯 src GREEN `bddcf63`（**`225 passed, no failures`**）→ Step E SUMMARY/索引同步）。依赖清理 `mist`/`wisp` 并接入 hex `plushie_gleam 0.6.0` 与 `bar_stream_chart 1.2.1`（`gleam run -m plushie/download` 下载预编译二进制，零 Rust，R116.6 笔误更正）；新建 L5 UI 三模块：`view/chart_projection`（UI-A `databar_to_chart_bar` 15 字段与 `Action`→`Signal` 四态映射）、`view/branch_projection`（UI-B `BranchSummary`/`branch_summary` 接回 4 个 `branch` 读者）、`view/chart_app`（UI-C Plushie MVU 壳，`chart_plushie_app` 遵 R117）；Step B 21 条临时骨架 WAE 在 GREEN 全部清零，总 WAE 维持 **11**；`DEAD-CODE-ALLOWED` 35→33，G2 候选 32；R107 允许清单 20→21（`update` 框架回调签名）。canvas 细节翻译与 L6 进程泵接线留待整体架构后细节阶段。详见 `22-15-SUMMARY.md`。
    **22-16 DONE 2027-01-01**（PLAN `9490e4c` → Step B `9801c0b`（临时 WAE 恰 13，GREEN 清零）→ 纯 test RED `edb7e9a`（`225 passed, 4 failures`）→ GREEN `ee06de4`（**`229 passed, no failures`**）→ R117.3 补正 `67bb263`（owner「application in Elixir is very different」）→ 纯 test 变异补强 `04ffa25` → Step E）。落地 L5↔L6 实时喂入接缝：`databar_feed_event`（私有 tag `"chart_feed"` + R89 ETF `BitArray` 载荷，零 JSON）与 `update` 的 `Stream` 分支（tag 校验 + `decode.bit_array` + `platform.try_call` 包住 `binary_to_term`——实测 BEAM `String` 也是 `BitArray` 会过 `decode.bit_array`）+ `databar_pushed` 连续 `idx == len` 守护。G2 与 allowlist 一出一进仍 **32/33**；4 变异精确红；隔离 worktree 一次性 mock 会话与真实双实例 `plushie.dispatch_event` 探针全通。详见 `22-16-SUMMARY.md`。
    **22-17 DONE 2027-01-01**（PLAN+R119 `c2ae526` → Step B `f5f0ec8`（临时 WAE 12，含旧测试机械参数适配，测试仍 229 passed）→ 纯 test RED `19405bf`（`231 passed, 4 failures` 全真断言红于未收到 emit 消息）→ 纯 src GREEN `729d456`（**`235 passed, no failures`**）→ Step E）。按 R119（owner 19:38）把单根 bar 处理定位收拢到 **`Timeframe` 层**（`sourcebar_gate` → `sourcebar_ingested(tf, sourcebar, emit)`，不每次惊动 `Desk`），并把 model→view control 触发**内聚进 `working_databar_archived(tf, emit)`**：`Some` 分支构造完静止态新 record 后内部 `emit(archived_timeframe)` 一次，`None` 绝不 emit；内管 `databar_processing` 保持单参数（R95）。`desk_ingest.ingest_sourcebar`（AI 方案乙，非 owner 命名）透传 `emit` 并降为可选槽位写回工具（R116.3 不删）。R118 §3 外部触发细则作废。WAE 回基线 **11**，R107 **23**，G2/allowlist 仍 **32/33**；3 个定向变异（删 emit / `None` 也 emit / 传旧 record）全部精确抓红。详见 `22-17-SUMMARY.md`。
    **R116 七条新 law 与方向更新 2027-01-01**（owner 11:31 原话见 `docs/RULINGS.md` R116）：① 已修复代码的旧 `<**human:` 批注与失效注释可删改（`src/` 已由 7 处清到 **0 处**，纯注释 commit `0a37f2f`，原文在 RULINGS 与 issue 留档，总纲 §6 台账已同步）；② 手工 strategy 从简，只看 `YangBranch` 的 `enter_bar`/`exit_bar`（或 idx），现有 `apply_manual_strategy` 细节整体架构期先原样保留；③ top-down 未用到的函数/类型**暂不删除**，总索引专档 = `docs/UNUSED-SYMBOLS.md`；④ 全局名词统一 ≠ 变量/信息全局化（化学元素命名隐喻，`yin_branch`/`yang_branch` 整名修正确认）；⑤ **UI = Plushie + `bar_stream_chart`**（先遣 `try_plushie` 验证，覆盖 R24 与 R35 SwiftUI 栈指向，R30/R35 纯 View 原则保留）；⑥ **继续 PDCA 从大到小：先整体架构后细节** ⇒ 下一步主线 = 按 `docs/DESIGN-2027-01-01-overall-architecture.md` 做整体架构骨架 Step B（含 Plushie UI 边界与清理 `mist`/`wisp` 死依赖、加 `plushie_gleam`/`bar_stream_chart`），Stage D（22-11x）细节填体与 22-13 深研排到整体架构搭成之后；未用符号与 provider 细节一律不提前清理/深挖。
  - [ ] **21-08-6**：`docs/` 下的活动文档还没被机制覆盖（要人工分"活动 vs 存档"）+
    **21-08-8** `check-doc-refs.sh`（查"引用了从不存在的东西"）·
    **21-08-5 B1**（KDJ 的 4 元数字 tuple ⇒ 一个 record）。
  - [x] **21-08-5 B1（KDJ）**：`#(Float, Int, Float, Int)` ⇒ 一个 record（**22-07 已完成**：`KdjHelper`，见上）。
  - [ ] **21-08-6 G5-1（timeframe 三个薄适配器）** ⇒ 只在能收 record 不加数字的前提下改。
  - [x] **21-08-7 B2（config）**：`per_interval -> #(SmaSeries, Int)` —— **22-08 已闭环**：`per_interval` 已删，改为两个 9 臂穷尽 `case`（R114 方案乙自裁，`default_sma_for_bbm`/`default_branch_exit_leaf_size`）。
  - [ ] **21-08-8 G5 机制**：`scripts/check-doc-refs.sh`（裸名/限定名/`(..)` 三形态）+ 重复块扫描。
  ⚠ **批次表以 `docs/ISSUE-2026-12-27-global-cleanup.md` §9 为准**（§4 的旧表已被 §8 复查取代）。
  ⚠ **不许把欠账当垃圾删**（R105 判据②）：欠账清单在 `docs/DEBT-REGISTER.md`。
  ⚠ **G5 判定规则**：极性对 / 镜像函数 / 同形变体**不算**复制残渣（glib 同款 ⇒ 设计）。
- [ ] 21-04: **Signal 四态**（R94 §3）：`Buy/Hold/Sell/Watch` ——
  **glib 的六态是 ibOptions 历史包袱，不移植 Call/Put**（owner 2026-12-09 逐字）。
- [ ] 20-03: **部门层** — Desk 之下建分析部门与交易部门（自动 + 手动两条路径），
  按 R50/R80 定归属；Order / Fill 类型无 owner 逐字依据，**先查
  `docs/QUESTIONS-2026-12-08-trading-path.md` 的记录，不编造字段**。
- [ ] 20-04: **路由** — 把 bar 从上往下送的真实路径；领域侧薄路由 **22-08 已落地为 `desk_ingest.ingest_sourcebar`**（`feed` 与 `desk.broker_at` 已删，provider miss birth 由 `IngestRequest.missing_broker` 承担）；`desk_ingest.gleam` 第 1 行 owner 批注保留，剩余 provider 入口接线归 **22-11b/22-11c**。

## PDCA handoff (2026-12-07; updated 2026-12-09)
Owner instruction: investigation done → task structure finalised → planning skill → **P stage ends here**;
DCA runs via GDLTDD, self-paced, continuous until complete. Evidence: `docs/EVIDENCE-INDEX-2026-12-07.md`;
audit: `docs/AUDIT-2026-12-07-evolution-structure-plan.md` — **该审计的断言已于 2026-12-09 被实测更正，
见其顶部更正表；引用前必须核当前代码**。Owner's four `src/` annotations are **input**, not
my work (they are now committed in-tree, still unhandled).

Phases 01–02 + 04–05(domain) + 09 done. R74–R93 recorded in `docs/RULINGS.md` / `docs/STATE.md`; the VU-era review record is archived in `deprecated/2026-11-27-vu-cleanup/docs/`. Working rules: `.planning/GDLTDD.md` (doc → types → skeleton → RED → GREEN → six gates → SUMMARY).
    **22-18 PLANNED（仅立项未动代码）2027-01-01**：按 R120（owner 19:49 指示 + 授权 AI 实判）——整体 `Desk` 仍沿 `Timeframe → Instrument → Broker → Desk` type value spine 重建，但明确①替换整体根 `Desk` 的时机（本根 `Timeframe` 完成后由唯一 Desk 持有者串行合并替换，并发方不得各拿旧 `Desk` 快照覆盖）②SourceBar 入口归属（撤掉 AI 方案乙 `desk_ingest` 的 SourceBar/gate/`expected_idx` 查表/`missing_broker` 混装入口定位，SourceBar 业务回 Timeframe 层；R119 归档内 `emit` 不动）。因 owner 提示积分有限，本批只落 R120 与 `22-18-PLAN.md` 完整执行清单，RED→GREEN 留下次执行。
      **R120.1 补充（owner 19:52）**：根 `Desk` 放在 `src/glibe.gleam` `main` 函数里作局部循环状态持有（`main` 循环是唯一合并者，worker 只持 `Timeframe` 不持 `Desk` 副本），22-18-PLAN 与 DESIGN §3 已同步。
    **22-18 DONE 2027-01-02**（定稿 `5e0f20e`（R120.2）→ Step B `0aa040d`（235 passed，临时 WAE 12）→ 纯 test RED `dfc918c`（`225 passed, 4 failures` 全真断言红）→ 测试 import 清理 `c409498` → 纯 src GREEN `19b2b5f` → Step E）。按 R120/R120.1/R120.2 落地：`src/glibe.gleam` `main` 内持有唯一根 `Desk` 作局部循环状态（`desk_loop` 经 `process.receive_forever` 串行接收 `TimeframeSlotUpdate`），纯合并 `merge_timeframe`（2 参数、返回 `Result(Desk, MergeError)`）只沿 `put_timeframe → put_instrument → put_broker` spine 写回；SourceBar 入口归 Timeframe 层（`sourcebar_gate` + `sourcebar_ingested`），AI 方案乙 `desk_ingest` 模块作为被取代设计整体退役删除，`ingest_sourcebar` 入 `DELETED-SYMBOLS.txt` 防复活；R119 归档内 `emit` 不动（view 不等根 `Desk`）。实测 **229 passed**、WAE **11**、R107 **22**、provider 边界 **31** 文件、G2 **34** / allowlist **35**（`sourcebar_gate`/`sourcebar_ingested`/`timeframe_at` 因旧 `desk_ingest` 退出而失去唯一 `src/` 调用方，按 R116.3 如实登记待 L6 worker 泵接线）；3 变异精确抓红。L6 worker 泵 spawn 与窗口挂载留后续 L6 接线批。详见 `22-18-SUMMARY.md`。
    **22-19 DONE 2027-01-02（R120.3）**：owner 要求复核「`Desk` 在 glibe main 中生成与更新是否合适（不因曾是 owner 建议就当成对的）」。实判：保留 `main` 进程局部尾递归持有根 `Desk` 与串行合并（R120.1 核心不变），但 `TimeframeSlotUpdate`/`MergeError`/`merge_timeframe`/`desk_loop` 从入口模块 `glibe` 模块体迁至新组合根运行时模块 `src/desk_runtime.gleam`（避免 worker 为引用消息契约 `import glibe` 造成与 `main` spawn worker 的反向依赖环；且不放进 `desk.gleam`，因 R50 禁 Desk 层下钻 Timeframe）。纯归属重构（签名/逻辑零改动，测试仅改 import 模块），实测 **229 passed**、WAE **11**、R107 **22**、provider 边界 **32** 文件、G2 **34** / allowlist **35**；M1 变异在新模块上复证 `226 passed, 3 failures`（恢复后按当前时间 touch 触发重编回 229 绿）。详见 `22-19-PLAN.md` 与 `docs/STATE.md`。
    **22-20 DONE 2027-01-02（R121 / R120.4，取代 22-19 的 `desk_runtime` 拆分）**：owner 明确 *"BEAM语境里面的spawn我不禁止，我禁止的是Nodejs语境里的spawn函数，会造成资源耗竭"*（立 R121，清理把「不 spawn 新进程」当卖点的误导口吻）；并问 `desk_runtime` 是否有必要从 `desk` 分离。评估结论：没必要单独成模块 ⇒ 删 `src/desk_runtime.gleam`，`TimeframeSlotUpdate`/`MergeError`/`merge_timeframe` 归回 `src/glibe/desk.gleam`（`Desk` 纯更新同归属，只组合各层公开 `put_*` 不属 R50 越层代劳），私有 `desk_loop` 邮箱循环归 `src/glibe.gleam` 紧邻 `main`（R33 actor 循环不进 `desk.gleam`）。实测 **229 passed**、WAE **11**、R107 **22**、provider 边界回 **31** 文件、G2 **34** / allowlist **35**；`UNUSED-SYMBOLS` §2 25→**24**；最终模块 M1 变异 `226 passed, 3 failures`（确认重编）后恢复 229 绿。
    **22-21 PLANNED / 新会话交接已备 2027-01-02（未动代码）**：owner 剩余约 44.18 积分，要求 review 原计划后写规划与交接 md 供新会话接着做。已写入 **`.planning/NEXT-SESSION-L6.md`**（含 6 条经源码与 `gleam_erlang` FFI 核实的 review 修正、22-21 批次 GDLTDD 计划、门禁/变异清单、新会话 prompt）。本次纯文档，代码基线仍为 229 passed / WAE 11。
