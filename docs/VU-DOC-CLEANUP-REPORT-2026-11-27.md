# VU 文档清理报告（2026-11-27，Phase 09 Plan 02）

## 对照 `.planning/phases/09-clean-up-vu/09-02-PLAN.md` 六 Task 逐条落实

| Task | 要求 | 落实 | 证据 |
|---|---|---|---|
| 1 | 改写活动文档 VU 当前态错误陈述（A1–A20） | ✅ | `README.md` 5 处（分支/doc-tdd、19 files、Dashboard view、`dashboard.push_one`、`bar_stream_chart` 测试）；`BRIEF.md` one-liner + Current state + Success criteria；`ROADMAP.md` Milestones + Phase 03/05/06/07/08 全段 + Progress 表；`GDLTDD.md` P 指针 + stash 段 + Phase 08 验收；`HANDOFF.md` 头基线 + §0.2 + §1 全文重写 + §2 不变量去重去 VU + §3 归属图重写 + §4 失败模式 + §5 归档指针 + §6 命令；`STATE.md` 顶部新增 11-27 最新节；`PENDING_DECISIONS.md` 11-27 更正；`DEVELOPER_GUIDE.md` §6.4 更正；断链修复（HANDOFF §0 必读顺序/资料地图、ISSUE 下一步 + §6 注记） |
| 2 | 无价值历史文档归档（B 类） | ✅ | `deprecated/2026-11-27-vu-cleanup/{docs,planning/phases}/` 共 **29** 文件（计划写 28，偏差见下）：03-app-view 8、05-01-SUMMARY 1、06-app-interaction 6、07-native-stream 3、08-gui-rewrite 7、docs 4（AUDIT×2 + threading-model-comparison + how-hy4-flash-poluted-glibe）。全部 `git mv`，历史原样保留 |
| 3 | 断链修复 + 活 plan 例外 | ✅ | `05-01-PLAN.md` 保留原路径（活 `////`：`src/glibe/binance/rest.gleam:2`、`test/binance_rest_test.gleam:2`）；Task 3 VU 段改为历史注释，verification/success_criteria 改为领域版。`RULINGS.md` 检查无 stash 当前态陈述（owner 逐字一字未改）。HANDOFF/ISSUE 对归档路径的引用已更新 |
| 4 | 项目 memory 更新（A21，非 git） | ✅ | `.workbuddy/memory/MEMORY.md` Direction 与 State 改为纯 model 现状（23 模块/109 passed/stash 空/VU 归档）；`2026-11-27.md` 追加本次复查与归档日志 |
| 5 | 全仓复查 + 六门禁 | ✅ | 六条复核口径见下；六门禁 format/check/docs/export/WAE 全 0，`test` **109 passed** |
| 6 | 报告 + 提交 | ✅ | 本报告 + `09-02-SUMMARY.md`；分组提交见下 |

## 对照 `deprecated/2026-11-27-doc-review/docs/VU-DOC-REVIEW-2026-11-27.md` A 类逐条（21 条）

| 条目 | 处置 |
|---|---|
| A1 README 分支/doc-tdd/todo | ✅ 改为 clean-up-vu + 已填状态 |
| A2 README 19 files | ✅ 去掉写死数字 |
| A3 README plushie Dashboard view | ✅ 改为"纯领域 model 无前端" |
| A4 README dashboard.push_one 链 | ✅ 改为 `desk_ingest.ingest` 领域链 |
| A5 README bar_stream_chart 测试 | ✅ 改为 `desk_ingest_test.gleam` |
| A6 BRIEF one-liner | ✅ 去 Dashboard |
| A7 BRIEF Current state/Success | ✅ 按 23 模块/109 passed/无 VU 依赖重写 |
| A8 ROADMAP milestones | ✅ 降级历史 |
| A9 ROADMAP Phase 03/05/06 | ✅ 标 HISTORICAL/DISCARDED |
| A10 ROADMAP Phase 07/08 stash | ✅ stash 已删；Phase 08 标作废 |
| A11 GDLTDD P 指针/stash | ✅ 改 Phase 09 + 删 stash 段 |
| A12 GDLTDD Phase 08 真跑验收 | ✅ 标历史教训 |
| A13 HANDOFF 头基线/stash | ✅ 更新 clean-up-vu + stash 已删 |
| A14 HANDOFF §1 当前状态 | ✅ 全节重写为领域现状 |
| A15 HANDOFF §2/§3 | ✅ 不变量去重去 VU；归属图重写 |
| A16 HANDOFF §5 Phase 07 计划 | ✅ 整节替换为归档指针 |
| A17 HANDOFF §6 命令 | ✅ 删 VU 命令 + Phase 07 收口句 |
| A18 STATE 最新节 | ✅ 顶部新增 11-27 节，旧节标题去"最新" |
| A19 PENDING 21 Todo 陈述 | ✅ 加 11-27 更正注记 |
| A20 DEVELOPER_GUIDE §6.4 | ✅ R20 改为领域表述 + VU 裁定标历史 |
| A21 memory MEMORY.md | ✅ Direction/State 更新 |

B 类 28 份已归档（实际 29，偏差见下）；C 类硬链接 3 文件 inode 未变。

## 六条复核口径实测

1. **活动文档 VU 当前态 = 0**：`grep -rnE 'view is the plushie|dashboard\.push_one|plushie\.start|app/runtime\.gleam|stash@\{0\}|f2340cf|command\.stream|dashboard#'` 在活动文档的命中全部位于带历史标记节（GDLTDD 历史验收节、HANDOFF §0.1 try_plushie 资料地图/§5 归档指针、STATE 带日期历史节、ISSUE owner 裁定全文 + §6 注记）。无一条把 VU 描述为当前代码/依赖/计划/模块归属。✅
2. **stash 空 + 文档一致**：`git stash list` 空；HANDOFF/GDLTDD/ROADMAP/STATE/ISSUE 全部标注"已删除"。✅
3. **活动文档零 VU 现行陈述**：同 1。✅
4. **归档可检索**：`find deprecated/2026-11-27-vu-cleanup -type f` = 29；原处无重名残留。✅
5. **六门禁**：format 0 · check 0 · test 109 passed · docs 0 · export 0 · WAE 0。✅
6. **硬链接 inode 未变**：`AI-GLEAM-BEAM-WORKFLOW.md` 344050065、`externals.md` 339942506、`gleam-thinking-core-to-memory.md` 337552766，与归档前一致；内容未改。✅

## 偏差记录（如实）

- **归档计数 29 vs 计划 28**：计划 B 表写 28，实际 `git mv` 29 文件。分解（实测）：03-app-view 8 + 05-01-SUMMARY 1 + 06-app-interaction 6 + 07-native-stream 3 + 08-gui-rewrite 7 + docs 4 = 29。差额原因：计划把 08-gui-rewrite 记为"8 文件"，实际该目录只有 7 个（08-01/02/03 各 PLAN+SUMMARY = 6，加 08-04-PLAN = 7，无 08-04-SUMMARY）；同时计划 B 表漏计了 05-01-SUMMARY 的 1 个，两者相抵后为 29。以 `find` 实测 29 为准。
- **RULINGS 未改**：owner 逐字裁定全文按 R83 保持原样；其中引用的历史 phase 路径（`03-app-view/...`、`threading-model-comparison.md` 等）现指向 `deprecated/` 下原文件，属历史引用，不修正路径以免篡改裁定原文。
- **STATE 历史节保留**：STATE 带日期的历史节（2026-11-25 及以前）仍描述 VU 当时的运行证据；文件头声明"最新节是 state，旧节是历史"，顶部已新增 11-27 节，符合历史可读、当前不误导的要求，故不逐节改写。
- **memory 非 git 跟踪**：`.workbuddy/memory/` 按项目规则是 workspace memory，不入 git；已在本地更新并在报告中注明。
- **只改 glibe**：全程写入仅在 `/Users/jk/gits/hub/tools_ib/glibe/`；glib（FROZEN）、try_plushie、bar_stream_chart 只做只读对照，HEAD 未变。
- **会话中出现的 VU 占位垃圾**：最终复查时发现 `src/glibe.gleam`（61 字节占位注释）、`src/plushie_update/README.md`、`src/plushie_view/README.md`（0 字节），时间戳为本次会话期间（09:12–09:14），非本任务创建、无跟踪、无内容。按 VU 零残留删除后 `src/` 恢复 23 模块，六门禁重跑仍全 0、109 passed。记录在此以防再现时误认为项目代码。

## 提交链（Phase 09 Plan 02）

- `0e7a13a` — 复查清单 + 09-02-PLAN（先落盘计划）
- 后续提交：`docs+VU 归档与改写` 分组提交（见 git log）
