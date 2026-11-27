# VU 文档复查清单（2026-11-27，clean-up-vu）

## 判定标准（先立标准，再分类）

清理目标（owner 2026-11-27）：S1 删除所有 VU 测试；S2 记录 glib/try_plushie 的 MVU 划分；S3 删除 glibe 混入 model 的 VU 代码；S4 仅保留干净 model；S5 按计划实施；S6 写报告。追加指令：历史文档如果对后续开发没有意义的，存放到 `deprecated/`。

据此把文档陈述分为三类：

- **错误陈述（A）**：把**已删除的 VU** 描述为"当前代码 / 当前依赖 / 下一步计划 / 模块归属 / 可运行证据"的活动文档文字。这类必须改写或随历史文档归档，否则新会话会按不存在的模块行动。
- **合法历史（B）**：带明确日期节标题的历史记录、owner 逐字裁定（`docs/RULINGS.md`）、审计/issue/清理分析报告。按 R83，被否概念仅允许在 RULINGS 的 owner 逐字引用中出现；历史文档不参与当前行动，但应保持"历史"标记。
- **硬链接（C）**：`docs/externals.md`（inode 339942506）、`docs/AI-GLEAM-BEAM-WORKFLOW.md`（344050065）、`docs/gleam-thinking-core-to-memory.md`（337552766）与 `gl-center` 共享 inode，**不得改动**（owner：只做单文件硬链，禁改源）。

## A 类：错误陈述清单（活动文档）

| # | 文件 | 位置 | 错误陈述要点 | 处置 |
|---|---|---|---|---|
| A1 | `README.md` | :3-4, :88-92 | "branch is `doc-tdd`"、"Most function bodies are still `todo`（19 个）" — `doc-tdd` 分支已切换 `clean-up-vu`，领域 todo 已清零 | 改为当前分支与已填状态 |
| A2 | `README.md` | :96 | "`src/` is 19 `.gleam` files" — 实为 23（VU 删除后） | 改数字为 23 或改成不写死数字 |
| A3 | `README.md` | :133-137 | "The view is the plushie **Dashboard**" — VU 已全删，无 view | 改写为无 VU 的正面陈述 |
| A4 | `README.md` | :156-162 | "only publish point is `working_databar_archived` … pushed … through `dashboard.push_one` → `bar_stream_chart.push` … `src/glibe/app/runtime.gleam`" — 三处均指已删模块 | 改写为 `desk_ingest` 的实际领域链 |
| A5 | `README.md` | :180-185 | "`bar_stream_chart` … `dashboard.push_one` pins that shape in a passing test" — 测试与模块已删 | 改写为领域层事实 |
| A6 | `.planning/BRIEF.md` | :3 | "with a Dashboard view driven by `working_databar_archived`" | 去掉 Dashboard/VU |
| A7 | `.planning/BRIEF.md` | :31-36, :42 | 依赖列 `plushie_gleam` / `bar_stream_chart`、`dashboard.data_bar_to_chart_bar`、`app MVU skeleton`、`view publishes only on working_databar_archived` | 按当前 `gleam.toml` 与 23 模块改写 |
| A8 | `.planning/ROADMAP.md` | :9-19 | v1.0/v1.1 milestone 写 "app MVU + view publish path"、交互恢复 | 降级为历史，标注已删 |
| A9 | `.planning/ROADMAP.md` | :40-74 | Phase 03/05/06 "DONE" 描述 `runtime.update`/dashboard/`plushie.start`/wire/crosshair | 标注历史；05 保留活 plan 引用 |
| A10 | `.planning/ROADMAP.md` | :76-106, :119-124 | Phase 07 stash 仍写 `stash@{0}` / `f2340cf…` 存在；Phase 08 "GUI rewrite" 计划 0/4 待执行 | stash 已删；Phase 08 已被 VU 清理取代，标注作废 |
| A11 | `.planning/GDLTDD.md` | :8, :13-19 | "P = Phase 08 plans"；"开工前核对 stash@{0}" | 改为 Phase 09；删除 stash 段（stash 已删） |
| A12 | `.planning/GDLTDD.md` | :51-59 | 本阶段专属真跑验收全是 VU（`get_tree`/crosshair/`dashboard#` scope） | 标注 Phase 08 历史，不作当前验收 |
| A13 | `docs/HANDOFF.md` | :1-13, :66-76 | 基线 HEAD `0ae9a77`、"stash 只有一条 `f2340cf…`" | 更新 HEAD / 删除 stash 存在陈述 |
| A14 | `docs/HANDOFF.md` | :80-126 | §1 当前真状态：六门禁 149 passed、`plushie.start`、wire、`ChartPushRequest`、`get_tree`、SVG、交互 | 重写为当前领域状态（109 passed、23 模块） |
| A15 | `docs/HANDOFF.md` | :130-186 | §2 不变量 1-13 与 §3 模块归属图全是 VU（单一 App、`chart_push` target、shape 归 push、app/* 模块） | 保留领域不变量（R20/R33/R50/R80-83 等），删除 VU 专属条目 |
| A16 | `docs/HANDOFF.md` | :209-329 | §5 Phase 07 历史计划（已标历史，但含大量 VU 路径） | 归档到 deprecated（下 B 类）或在原处标历史 |
| A17 | `docs/HANDOFF.md` | :331-357 | 常用命令含 `gleam run -m export_tree_svg`、"按本文件做完 Phase 07" | 删除 VU 命令，改成当前命令 |
| A18 | `docs/STATE.md` | :7-14 | 最新节标 "2026-11-25 … Phase 06"，内容全是已删 VU | 在其上新增 2026-11-27 VU 清理节作为最新状态；旧节保留历史 |
| A19 | `docs/PENDING_DECISIONS.md` | :332 | "WAE 21 Todo 现全部在 app 层" — app 层已删，todo 清零 | 加 2026-11-27 更正注记 |
| A20 | `DEVELOPER_GUIDE.md` | :272-286 | §6.4 以 R20 `dashboard = VIEW` 作为"它在 glibe 的裁定里已经有名字" | 保留 R20 裁定引用（owner 逐字属 B），但去掉以已删 dashboard 为现行实现的暗示 |
| A21 | `.workbuddy/memory/MEMORY.md` | :8, :14, :30 | 项目索引仍写 "Visual: bar_stream_chart + plushie"、"App=gdltdd; view=Dashboard"、Phase 08 stash `f2340cf…` 禁止采用 | 更新为 VU 清理后的当前状态（项目 memory，非 git 跟踪，单独处理） |

## B 类：历史文档 → `deprecated/2026-11-27-vu-cleanup/`

判定：只对"当时如何搭/如何调 VU"有意义，对后续纯 model 开发无行动价值。保留原文（历史证据），移入 `deprecated/` 并保留目录层级。owner 追加指令明确要求此类归档。

| 路径 | 理由 |
|---|---|
| `.planning/phases/03-app-view/`（8 文件） | 全部描述已删的 app view/runtime/dashboard/widget |
| `.planning/phases/05-live-feed/05-01-SUMMARY.md` | 描述 `plushie.start`/App/`live_feed.run` |
| `.planning/phases/06-app-interaction/`（6 文件） | 全部是已删 VU 交互（zoom/pan/crosshair/event routing） |
| `.planning/phases/07-native-stream/`（3 文件） | 已标 SUPERSEDED，纯 VU 机制推演 |
| `.planning/phases/08-gui-rewrite/`（8 文件） | 已被 VU 清理取代，计划未执行完成即废弃 |
| `docs/AUDIT-2026-11-25.md` | 审计对象是已删 VU（空窗口/widget/scoped routing） |
| `docs/AUDIT-2026-11-26.md` | 对比对象含已删 glibe GUI 层 |
| `docs/threading-model-comparison.md` | "glibe（当前）"列全是已删 VU 运行时；结论 R60 已入 RULINGS |
| `docs/how-hy4-flash-poluted-glibe.md` | 记录 VU 机制污染史（wire/APP 层），价值在教训而非当前开发 |

**保留在原处的历史文档（有后续价值）**：

- `docs/ISSUE-2026-11-26-gui-rewrite.md` — owner 裁定来源 + stash 隔离记录（ISSUE §6），后续判断 VU 边界的权威。
- `docs/MVU-CLEANUP-ANALYSIS-2026-11-27.md` / `docs/MVU-CLEANUP-REPORT-2026-11-27.md` — 本次清理的分析与逐条落实报告。
- `docs/RULINGS.md` — owner 逐字裁定（R83 唯一合法引用处）；仅更正"stash 存在"一类**事实**陈述，不改逐字。
- `docs/STATE.md` 旧节 — 带日期的历史测量，顶部新增最新节即可。
- `.planning/phases/05-live-feed/05-01-PLAN.md` — **活引用例外**：`src/glibe/binance/rest.gleam:2` 与 `test/binance_rest_test.gleam:2` 的 `////` 指向它（R19 契约）。只删除/标注其中 VU 专属的 Task 3（`plushie.start`/App），保留 REST 领域规格，不归档。

## 复核口径（实施后）

1. 活动文档中 VU 作为当前态的错误陈述 = 0（A 类逐条改写或随历史归档）。
2. `git stash list` = 空，且活动文档不再称 stash 存在。
3. `src/`、`test/`、`README.md`、`BRIEF.md`、`ROADMAP.md`、`GDLTDD.md`、`HANDOFF.md`、`STATE.md` 最新节：零 VU 词汇作为现行陈述。
4. 被归档文档在 `deprecated/2026-11-27-vu-cleanup/` 下可检索，原处无重名残留。
5. 六门禁全 0（活 `////` plan 路径全部解析）。
6. 硬链接三个文件 inode 不变，内容未改。
