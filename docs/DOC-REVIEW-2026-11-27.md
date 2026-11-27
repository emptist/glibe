# 文档与代码复查清单（2026-11-27，`clean-up-model`）

> owner 指令：复查整个 glibe 当前文档与代码；清理过期/啰嗦/对后期开发无用的文档，
> 过期的放进 `deprecated/`，无用的删掉；复查代码 Gleam documentation 完整性与一致性；
> 审查 test 是否真实、补缺失单测；最后做评审报告 + issue + GDLTDD fixing。
> 本文件是第一步（文档分类）的判定清单，逐份带证据。

## 0. 判据（先立，再分类）

1. **活引用 = 保留**：凡被 `src/`/`test/` 的 `////` 指向的 plan（R19 契约），或仍被活动文档当作当前依据的，不得归档/删除，否则断链。实测活引用见 §2。
2. **owner 逐字 = 保留**：`docs/RULINGS.md`（R83：被否概念仅在此合法）；硬链接三文件（inode 与 gl-center 共享，禁改禁删）。
3. **历史结论已被 RULINGS 收录 = 可归档**：原始论证文档若结论已逐字入 RULINGS、且内容描述的是已删 VU 或已定案的旧研究，移入 `deprecated/` 保留可检索性。
4. **一次性工作记录（分析/报告/清单）= 视后续价值**：若后续开发不会再查、且结论已并入 STATE/RULINGS，归档；若记录了防复发的判据（如"哪些差异不得仿 glib 纠正"），保留。
5. **纯垃圾 = 删除**：`.DS_Store`、`erl_crash.dump`、`binance_http.beam`（均为 untracked、无内容价值）。

## 1. 硬约束：不可动的文件

| 文件 | 原因 | inode/证据 |
|---|---|---|
| `docs/RULINGS.md`（7517 行） | owner 逐字裁定，R83 唯一合法引用处；两处引用了待归档研究文档的路径，按 R83 不改逐字原文 | inode 343358399 |
| `docs/externals.md` | 硬链接，与 gl-center 共享 | inode 339942506，links=6 |
| `docs/AI-GLEAM-BEAM-WORKFLOW.md` | 硬链接 | inode 344050065，links=3 |
| `docs/gleam-thinking-core-to-memory.md` | 硬链接，core 镜像 | inode 337552766，links=4 |

## 2. 活引用（归档会断链，必须保留原路径）

实测 `grep -rn '\.planning/' src/ test/`：

| Plan | 被谁引用 | 判定 |
|---|---|---|
| `.planning/BRIEF.md` | 13 个 src 模块 + `test/glibe_test.gleam` 的 `////` | 保留 |
| `.planning/phases/02-domain-stream/02-01-PLAN.md` | `config.gleam`、`timeframe.gleam`、`test/domain_steps_test`、`test/timeframe_steps_test` | 保留 |
| `.planning/phases/02-domain-stream/02-02-PLAN.md` | `bollinger`/`branch`/`indicator`/`kdj`/`leaf`/`move`/`sma` + 4 个测试 | 保留 |
| `.planning/phases/05-live-feed/05-01-PLAN.md` | `binance/rest.gleam:2`、`test/binance_rest_test.gleam:2` | 保留 |
| `.planning/phases/09-clean-up-vu/09-01-PLAN.md` | `desk_ingest.gleam:1` | 保留 |
| `.planning/ROADMAP.md` / `GDLTDD.md` | 活动文档引用（HANDOFF 资料地图） | 保留 |

## 3. 分类判定

### 3.1 保留（有后续价值）

| 文件 | 理由 |
|---|---|
| `README.md` / `DEVELOPER_GUIDE.md` | 当前导航；本轮刚更新目录结构（model/view/update） |
| `.planning/BRIEF.md` / `ROADMAP.md` / `GDLTDD.md` | 当前计划链 + 活引用 |
| `.planning/phases/01-plan-refs/`、`02-domain-stream/`、`04-gates/`、`05-live-feed/05-01-PLAN.md`、`09-clean-up-vu/` | 02/05/09 是活引用；01/04 是已完成 phase 的 GDLTDD 记录（SUMMARY 证明门禁链），保留在 planning 树内、不散到 docs |
| `docs/HANDOFF.md` / `docs/STATE.md` / `docs/PENDING_DECISIONS.md` / `docs/ISSUE-2026-11-26-gui-rewrite.md` | 交接 / 状态 / 决策队列 / owner 裁定来源 |
| `docs/MODEL-STRUCTURE-ANALYSIS-2026-11-27.md` | 记录"哪些与 glib 不同是有道理的、不得仿照纠正"——防复发判据，后续 model 开发要查 |
| `docs/VU-DOC-CLEANUP-REPORT-2026-11-27.md` | 一次性清理报告，用户明确要求"写清理报告逐条对照"的产物，保留原处 |

### 3.2 归档到 `deprecated/2026-11-27-doc-review/`（历史，结论已入他处）

| 文件 | 理由 |
|---|---|
| `docs/sourcebar_gate_placement_study.md` | owner 三问逐字已入 `RULINGS.md:7059`，落地更正已入 R74；文中行号全部漂移（如 `timeframe.gleam:181/192` 现为不同行）、含已删模块（`runtime.gleam`）；对后续 model 开发无行动价值 |
| `docs/timeframe-layer-audit.md` | owner 审计逐字已入 `RULINGS.md:7188`；UC-60 缺口已记 `RULINGS.md:1665`；含已删 `app/*` 引用；结论是当时快照 |
| `deprecated/2026-11-27-doc-review/docs/VU-DOC-REVIEW-2026-11-27.md` | 一次性复查清单，21 条 A 类已逐条落实（见 CLEANUP-REPORT），后续不再查 |
| `deprecated/2026-11-27-doc-review/docs/MVU-CLEANUP-ANALYSIS-2026-11-27.md` | 一次性对照分析，结论（glib/try_plushie 对错）已并入 ISSUE + VU-DOC-CLEANUP-REPORT；描述的是已删 VU |

注意：`RULINGS.md` 对 sourcebar_gate_placement_study / timeframe-layer-audit 的路径引用（:7059 附近、:7188 附近）按 R83 保持逐字不动，归档后这两处是历史路径引用（同 VU 清理时 phase 路径的处理），在报告中记录。

### 3.3 删除（纯垃圾，untracked）

| 文件 | 理由 |
|---|---|
| `erl_crash.dump`（1.8 MB） | Erlang 崩溃转储，无内容价值，已被 `.gitignore` 忽略 |
| `binance_http.beam` | 编译产物，根目录游离，已被 `*.beam` 忽略 |
| `.DS_Store`（根）、`.planning/.DS_Store` | macOS 目录显示元数据，无价值，已被忽略 |

### 3.4 待处理：`.planning-archived-2026-11-20/`（45 文件，416K，git 跟踪）

这是 2026-11-20 归档的旧 planning 树（design/phases 01–06）。当前 `README.md:196` 和 HANDOFF 资料地图把它当历史保留。判定：**保留原处**——它是 doc-tdd 之前的历史 plan 树，01-01-PLAN（`Repoint dangling plan references`）的 SUMMARY 明确说"24 个 `////` 从该树改指新树"，即它是历史证据链的一环；无活引用但体积不大（416K），移入 deprecated 收益低、且会改动多处引用。在报告中记录"保留理由"。

## 4. 实施顺序

1. 归档 3.2 的 4 份到 `deprecated/2026-11-27-doc-review/docs/`（`git mv`，保留历史）。
2. 删除 3.3 的 4 个垃圾文件（`rm`，untracked）。
3. 修 HANDOFF 资料地图对两份研究文档的引用路径 → 指向 deprecated。
4. 复查：活引用全解析、六门禁、硬链接 inode 未变、只改 glibe、分支不变。
5. 提交。
