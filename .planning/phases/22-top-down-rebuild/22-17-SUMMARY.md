# 22-17 SUMMARY — Timeframe 层定位 + `working_databar_archived` 内 emit event（DONE）

日期：2027-01-01。尺寸：S。结果：**GREEN 已落地并闭环**，R119（owner 19:38 两段 law）已完整实施。

## 1. Owner law 与纠偏要点（R119）
1. **单根 bar 处理定位在 `Timeframe` 层，不每次惊动 `Desk`**：主入口为 `timeframe.sourcebar_gate(sourcebar)` → `timeframe.sourcebar_ingested(timeframe, qualified, emit)`（`Timeframe` 进、`Timeframe` 出）。对 `Instrument` 而言只是 `Instrument.timeframes`（owner 口语 `timeframe_dict`）对应 `interval` 槽位一项变动（R50/R59），各 `Timeframe` 可按自己的节奏并发推进。
2. **control 触发内聚进 `working_databar_archived` 内部 emit event**（owner 逐字许可）：`Some` 分支先构造新 `archived_timeframe`（`working_databar: None`、新 `archived_databar`、已更新 `databar_dict`），随即调 `emit(archived_timeframe)` 一次再返回；`None` 分支原样返回、**绝不 emit**。无归档 = 不更新 view 由构造保证。
3. **诚实区分 AI 设想与 owner 原话**：
   - `desk_ingest.ingest_sourcebar`（22-05 AI 方案乙，非 owner 逐字命名）按 R116.3 不删，透传 `emit`，定位降为可选跨三层槽位写回工具；view 触发不再依赖它返回 `Ok(Desk)`（即使走它也在归档步内 emit 一次，不漏不重）。
   - R118 §3「纯签名不动、由 L6 在 `ingest_sourcebar` 返回 `Ok` 后读字段外部触发」的 AI 自裁细则作废（RULINGS R118 顶部与 R119 §1 均已注明）；R118 §1/§2 的静止态判据保留并内聚进 emit 回调入参。
   - `databar_processing(timeframe)` 内管保持单参数纯 `Timeframe -> Timeframe`（守 R95）；`emit: fn(Timeframe) -> Nil` 通道由接线处闭包捕获（守 R40-A / R58 / R60，模型层不 import UI、不持有通道字段）。

## 2. 提交链（均已普通 `git push` 到 `origin/some-list-to-dict`，无 `--amend`）
| 步骤 | Commit | 范围 | 实测验证 |
|---|---|---|---|
| PLAN + R119 | `c2ae526` | `docs/RULINGS.md`（R119 新增、R118 修订注记）、`22-17-PLAN.md` | 纯文档 |
| Step B 骨架 | `f5f0ec8` | `src/` 三函数签名与透传（`working_databar_archived` 暂不调 `emit`）+ `test/` 机械参数适配 | `gleam test` **`229 passed, no failures`**；WAE 恰为预算 **12**（基线 11 + `timeframe.gleam:786:3` `Unused function argument emit`） |
| 纯 `test/` RED | `19405bf` | 仅新增 `test/glibe/archive_emit_test.gleam`（6 个新测试） | `gleam test` **`231 passed, 4 failures`**（exit 1）；4 个失败全是 `let assert Ok(emitted) = process.receive(from: subject, within: 10)` 收不到消息 `Error(Nil)` 的**真断言红**（非 `todo` 崩溃、非编译错）；2 个零触发守护测试绿 |
| 纯 `src/` GREEN | `729d456` | `src/glibe/timeframe.gleam`、`src/glibe/desk_ingest.gleam`、`docs/SPLIT-TYPE-ALLOWED.txt` | `gleam test` **`235 passed, no failures`**；WAE 回基线 **11**；R107 **23**；G2 **32** / allowlist **33**；DELETED-SYMBOLS 0；provider 边界 32 文件 0 违规 |

## 3. 过程实测发现（如实记录）
1. **Gleam 1.19 `gleam build` 同时编译 `test/`**：首版 Step B 只改 `src/` 签名不改 `test/`，`gleam build` 因 `test/` 旧 arity 报 `Incorrect arity` 失败。调整 Step B 含旧测试的**机械参数/类型标注适配**（传 noop 闭包、不加新断言），使 Step B 测试全绿且骨架行为不变，RED 再纯加新测试得到干净的真断言红（避免 Red 阶段只能靠 `todo` 崩）。PLAN 已同步此说明。
2. **正则在嵌套括号调用点上的误配**：`archived_databar_test.gleam` 中 `working_databar_archived(with_working(first, []))` 被朴素 `[^)]+` 正则把 `ignore_emit` 插进内层 `with_working`，编译器当场报 arity 错，已用 Edit 精确修正并复核全部 6 个测试文件的 diff（遵守 F11/F6：批量改后逐个复核，不按行号盲改）。
3. **零触发与快照性质**：
   - `process.new_subject()` + `process.send` + `process.receive(from:, within: 10)` 在纯内存测试中确定性验证「恰好一次」与「零次」（10ms 超时窗口内消息同步 send 已入邮箱，无 sleep）。
   - 测试 `sourcebar_ingested_emit_sees_snapshot_before_next_bar_arrives_test` 连续 ingest 两根后按序收到两条快照：第一条 `databar_dict` size 仍为 1（`idx=0`），第二条为 2（`idx=1`）——实证 emit 发生在归档当时，下一根资料尚未送达（R118 §2 条件 3）。

## 4. 变异补证（3 个隔离临时 worktree 并行全新编译，跑完 `git worktree remove --force`，主仓 `src/` 与 `build/` 零触碰）
| 变异 | 注入改动 | 实测结果 | 失败测试 |
|---|---|---|---|
| M1 去掉 emit | 删 `Some` 分支的 `emit(archived_timeframe)` | exit 1，`231 passed, 4 failures` | 4 个正例 emit 测试全部精确红（2 个零触发守护仍绿） |
| M2 空工作位也 emit | `None` 分支加 `emit(timeframe)` | exit 1，`234 passed, 1 failures` | **精确只红** `working_databar_archived_empty_working_never_emits_test` |
| M3 回调传旧 record | `emit(archived_timeframe)` 改 `emit(timeframe)` | exit 1，`231 passed, 4 failures` | 4 个正例的静止态断言（`working_databar == None` / `emitted == returned` / 快照 `idx`）全部抓住 |

结论：emit 的存在、`None` 分支不 emit、以及「必须传更新后的静止态 record 而非归档前旧 record」三条核心不变量均被测试独立钉死。

## 5. 门禁与机制终态（Step E 提交前主工作区复核）
- 裸 `gleam test`：**235 passed, no failures**（不起 renderer，无需清环境变量）。
- 六门禁：format `--check src test` / `check` / `docs build` / `export package-interface` 全过；WAE = **11**（基线：IB 8 + R115.1 挂账 3），22-17 临时 1 条 WAE 已清零，无 `_` 参数静音。
- 四机制（一律 `bash scripts/check-*.sh`）：R107 = **23**（新增 `sourcebar_ingested`、`ingest_sourcebar` 两条 3 参数透传闭包候选，已登记 `SPLIT-TYPE-ALLOWED.txt`）；G2 = **32** / `DEAD-CODE-ALLOWED` 非注释 = **33**（无变化）；DELETED-SYMBOLS 0；provider 边界 32 文件 0 违规。
- `docs/UNUSED-SYMBOLS.md` 与 `docs/DEBT-REGISTER.md` 中 `desk_ingest` 行号（`ingest_sourcebar:65`、`IngestRequest:36`、`IngestError:50`）与 R119 定位描述已同步；`ingest_sourcebar` 仍为未接线的入口类（行数与总数不变：§1 33 项、§1.1 备查 5 项、DEBT §1 5 入口）。

## 6. 留给后续 L6 整体接线的边界（不在本批深入细节）
- 接线处给目标 `Timeframe` 构造的 `emit` 闭包示例形态（文档说明，不在 `timeframe.gleam` 内写）：从 `emitted_timeframe.archived_databar` 取 `Some(bar)` 调 `plushie.dispatch_event(instance, chart_app.databar_feed_event(bar))`。
- 并发拓扑中 `Timeframe` 值在各 BEAM 进程/槽位的持有与 `Instrument.timeframes[interval]` 回写节奏，按 R119（Timeframe 层定位、各层按自己节奏更新）与 R33（`Desk` 顶层唯一 Value 边界）在 L6 组合根设计中统筹；不预造 actor 框架、不提前深入 canvas/L1/L4 细节（R116.7）。
