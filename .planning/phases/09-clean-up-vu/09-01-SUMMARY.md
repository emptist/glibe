# 09-01 SUMMARY — 清理 V/U 层，仅保留干净 model

**状态**：完成。分支 `clean-up-vu`。计划 `09-01-PLAN.md`。报告 `docs/MVU-CLEANUP-REPORT-2026-11-27.md`。
分析 `deprecated/2026-11-27-doc-review/docs/MVU-CLEANUP-ANALYSIS-2026-11-27.md`。

## 落实
- Task 1 归位 ingest：`src/glibe/desk_ingest.gleam` + `test/desk_ingest_test.gleam`（2 测试）。
- Task 2 删除 VU：8 个源文件（计划笔误写 9）+ 实施追加 `dev/export_tree_svg.gleam`、SVG 产物。
- Task 3 文档：删 `glibe_test:359` 的 try_plushie 引用；按 R83 改写活动注释的被否概念。
- Task 4 依赖：`gleam.toml` 删 plushie_gleam / bar_stream_chart / plushie_rust_version；manifest 重解析。
- Task 5 六门禁：format/check/WAE/test/docs/export 全 0；test = **109 passed, no failures**。
- Task 6 提交：`a949b5f`（实施）+ `e467b15`（报告）。

## 范围
只在 glibe 写入。glib（FROZEN）与 try_plushie 仅只读对照，HEAD 未变（05da0d0 / ada0666）。
stash `f2340cf...` 已按 owner 追加指令删除，`git stash list` 空。

## 最终状态
`src/` 23 个纯领域模块（含 timeframe、desk_ingest），`test/` 11 个领域测试文件；
`grep -rnE 'plushie|bar_stream_chart|glibe/app|live_feed|command.stream|ui.window|PropValue|Node|Event|Dynamic' src/ test/ dev/` = NONE；
依赖树无 VU；工作区 clean。

## 偏差（全部已记录于报告）
1. 计划 Task 2 写"9 文件"，实际 8 个。
2. 实施追加删除 dev 诊断工具与 SVG（编译依赖必然 + ISSUE §3 GUI 整层删除）。
3. Task 1 的 RED 未截红色快照（测试与 body 同批写入）；不影响 GREEN 结果。
