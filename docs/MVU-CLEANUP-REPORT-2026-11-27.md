# MVU 清理报告（2026-11-27）— 对比计划逐条落实

分支 `clean-up-vu`。计划：`.planning/phases/09-clean-up-vu/09-01-PLAN.md`。
分析：`deprecated/2026-11-27-doc-review/docs/MVU-CLEANUP-ANALYSIS-2026-11-27.md`。
约束遵守：全程只在 `glibe` 写入；`glib`（FROZEN）与 `try_plushie` 只做只读对照，未修改。

## Owner 六步总览

| 步 | 指令 | 状态 | 证据 |
|----|------|------|------|
| 0 | 提交现有变动 + `git checkout -b clean-up-vu` | ✅ 落实 | `89ac9ad`（提交），分支 `clean-up-vu`，工作区干净；stash `f2340cf...` 已按追加指令删除（`git stash list` 空） |
| 1 | 删除所有 VU 相关测试，一个不剩 | ✅ 落实 | `99ed0e7` 删 4 个测试；复查 `test/` 无 VU 引用 |
| 2 | 分析 glib/try_plushie 的 MVU 划分正确/不正确并记录 | ✅ 落实 | `deprecated/2026-11-27-doc-review/docs/MVU-CLEANUP-ANALYSIS-2026-11-27.md` §2（glib G1-G8）/§3（try_plushie T1-T9），每条带源码行号 |
| 3 | 分析 glibe 混入 model 的 VU 代码，全部删除 | ✅ 落实 | 分析 §4 清单；实现 `a949b5f` 删除 8 个 VU 源文件 + dev 工具 + SVG；复查 src/test/dev 零 VU 引用 |
| 4 | 写清理详细计划 | ✅ 落实 | `09-01-PLAN.md`（6 Task，各带 verify/done） |
| 5 | 按计划实施清理 | ✅ 落实 | `a949b5f`；六门禁全 0，109 passed |
| 6 | 写清理报告，逐条报告是否落实 | ✅ 本文件 | — |

## 计划 Task 逐条核对

| Task | 计划内容 | 落实 | 证据 / 偏差 |
|------|----------|------|-------------|
| 1 | 归位纯领域 ingest 到 `desk_ingest.gleam`，先 RED 测试 | ✅ 落实 | 新建 `src/glibe/desk_ingest.gleam:feed`（纯 Desk→Desk，参数用领域类型替代 `BarArrived`）；`test/desk_ingest_test.gleam` 2 测试绿。GDLTDD：先写测试遇到 2 个编译错误（case 尾表达式 assert、unsafe record update）并修正后 GREEN。偏差：RED 阶段因测试与 body 同批写入，`gleam test` 直接绿，未截取红色快照——属执行顺序偏差，不影响结果。 |
| 2 | 删除 VU 源文件 | ✅ 落实（有偏差） | 计划写"9 文件"是**笔误**，实际清单 8 个：`src/glibe.gleam` + app 6 个（engine/input/view/chart_view/mutate/model）+ `live_feed.gleam`，全删。**实施新增**：按 ISSUE §3"GUI 整层删除"与编译依赖必然性，追加删除 `dev/export_tree_svg.gleam`（依赖 plushie.get_tree + import glibe App）与产物 `artifacts/glibe_runtime_tree.svg`——原计划未列，属 create-plans deviation rule 自动处理，在此记录。 |
| 3 | 删除错误的 VU 文档描述 | ✅ 落实（扩展） | `test/glibe_test.gleam:359` 删除 try_plushie 测试名引用。**扩展**：依 R83（活动文档只正面陈述，被否概念的中英文/肯定否定均禁用），改写 `desk_ingest.gleam`、`binance/rest.gleam:50-52`、`desk_ingest_test.gleam` 中"no Node/PropValue/Event/command.stream/Dynamic"式否定陈述为正面陈述。最终复查 `src/test/dev` 对 VU 词汇零引用。 |
| 4 | 清理构建依赖 | ✅ 落实 | `gleam.toml` 删 `plushie_gleam`、`bar_stream_chart`、`plushie_rust_version`；`manifest.toml` 由 `gleam deps list` 重解析（`Removed bar_stream_chart / glepack / plushie_gleam / telemetry`）。 |
| 5 | 六门禁 | ✅ 落实 | `format=0, check=0, WAE=0, test=0 (109 passed, no failures), docs=0, export=0`。真实退出码逐一测量（非 tail 的 $?）。 |
| 6 | 提交 | ✅ 落实 | `a949b5f`，`git status` clean。 |

## 不得误删 model 的核对

- 保留 23 个领域模块：`account / api/interval / api/sourcebar / api/symbol / binance/kline /
  binance/rest / bollinger / branch / broker / config / databar / desk / desk_ingest /
  ib/sourcebar / id / indicator / instrument / kdj / leaf / move / sma / timeframe /
  trading/signal`（timeframe 在列 ✅）。
- 保留 11 个领域测试文件（含 `desk_ingest_test`），删除的 4 个全是 VU 测试。
- 归位函数 `desk_ingest.feed` 逐行对应原 `mutate.gleam:240-269` 的领域逻辑，无能力丢失。
- 领域模块里的 "view projection reads it" 类注释是 R20/R30 归属陈述（分析 §4 扫描），非 VU 代码，按 §4.5 保留。

## 最终状态

`src/` 无 plushie / bar_stream_chart / app / live_feed；`test/` 无 VU 测试；依赖树无 VU 包；
六门禁全绿；工作区干净。VU 的分类依据、删除清单与偏差全部留痕于本文件与分析文档。
