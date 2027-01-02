# 22-18 SUMMARY — 根 `Desk` 在 `main` 合并、SourceBar 入口归 Timeframe 层、退役 `desk_ingest`

日期：2027-01-02 · 分支：`some-list-to-dict` · target：`erlang`

## 1. Owner 原话与裁定依据
- R119（2027-01-01 19:38）：SourceBar 函数定位在 `Timeframe` 层（不惊动 `Desk`）；update/view 触发放在 `working_databar_archived()` 里 emit event。
- R120（2027-01-01 19:49）：牵一发而动全身，最终肯定用 Gleam 经典 type value 更新模式更新到 `Desk`；关注点 ①什么时候变整体 `Desk` ②函数放在什么层次（`sourcebar` 为什么直接放到 `Desk` 里面，直觉怀疑 AI 选择是否恰当，授权 AI 据实判断）。owner 提示积分不多，先落 R120 与任务单。
- R120.1（2027-01-01 19:52）：逐字「**desk 可以放在整个项目的main函数里面**」。据此把唯一根 `Desk` 定为 `src/glibe.gleam` `main` 的局部循环状态，`main` 所在 BEAM 进程的 `receive` 循环是唯一根合并者；worker 只持 `Timeframe` 不持 `Desk` 副本（消除 DESIGN §3 旧「二选一」悬案）；view 的 `emit` 在归档内立即触发、不等根合并。
- 22-18 Step 0 定案写入 **R120.2**（AI 依 R114 自裁，已明确标非 owner 逐字）。

## 2. 提交链（全部真跑门禁并普通 `git push origin some-list-to-dict`，无 `--amend`）
| 步骤 | Commit | 内容与实测结果 |
|---|---|---|
| R120 立项 | `ec92de5` | 仅文档（R120 + `22-18-PLAN.md` + ROADMAP/STATE/memory），代码零改动 |
| R120.1 落盘 | `9acd2f2` | 仅文档（R120.1 根 `Desk` 在 `main` 持有、DESIGN §3 同步） |
| Step 0 定稿 | `5e0f20e` | R120.2 接口与 `desk_ingest` 退役定案 + PLAN 定稿段 |
| Step B（纯 src 骨架） | `0aa040d` | 仅 `src/glibe.gleam`：新增 `TimeframeSlotUpdate`、`MergeError`、`merge_timeframe` 骨架（`Ok(desk)`）、`desk_loop` 与 `main`。`gleam test` = **`235 passed, no failures`**；WAE 实测 **12**（基线 11 + 骨架 `merge_timeframe` 未用 `update` 参数 1 条） |
| 纯 `test/` RED | `dfc918c` | 只含 `test/`：删被取代的 `test/desk_ingest_test.gleam`（10 个旧路由测试）与 `archive_emit_test.gleam` 中 `desk_ingest_route_also_emits_at_archive_point_once_test`（1 个），新增 `test/glibe/desk_commit_test.gleam`（5 个新契约测试）。真跑 **`225 passed, 4 failures`**（exit 1），4 个失败全部是 `merge_timeframe` 骨架返回未更新 `desk` 的**真断言红**（非 `todo` 崩、非编译错） |
| 测试 import 清理 | `c409498` | 纯 `test/`：删 `archive_emit_test.gleam` 残留未用的 `import glibe/api/interval`（RED 阶段 `gleam test` 只打印 warning 未卡，GREEN WAE 预跑抓到，先单独清掉再跑 GREEN） |
| 纯 `src/` GREEN | `19b2b5f` | 实现 `merge_timeframe` spine 写回；删除 `src/glibe/desk_ingest.gleam`；清理 `desk.gleam`、`ib/sourcebar.gleam` 注释旧引用；同步 `SPLIT-TYPE-ALLOWED.txt`（删 `ingest_sourcebar` 一行）、`DELETED-SYMBOLS.txt`（增 `ingest_sourcebar` 防复活）、`DEAD-CODE-ALLOWED.txt`（删 `ingest_sourcebar`、增 3 个新孤儿入口/helper） |
| Step E | 本文件同批 commit | SUMMARY + 索引/设计/ROADMAP/STATE/README/memory 同步，数字全部实测核对 |

## 3. 落地接口与层次归属（对照 R120 三个问题）
1. **SourceBar 为什么不再放 Desk 层**：AI 方案乙 `desk_ingest` 整体退役。SourceBar 过门与推进在 `Timeframe` 层：`timeframe.sourcebar_gate(sourcebar)`（R95，核实 RULINGS:6840/6864 明确留在 `timeframe.gleam`）→ `timeframe.sourcebar_ingested(tf, qualified, emit)`（R119）。`sourcebar_list` 记录与 `bar_admitted` 拒收判据全留在 `timeframe.gleam`，外部不再用 `expected_idx` 查 `databar_dict` 猜归档。
2. **什么时候变整体 `Desk` / 谁持有根 `Desk`**：
   - 根 `Desk` 在 `src/glibe.gleam` 的 `main` 内构造（`Desk(brokers: dict.new())`），作为局部状态传给 `desk_loop(desk, updates)`，由 `process.receive_forever(from: updates)` 驱动尾递归逐条更新（Gleam 不可变值，无全局 `var`、无 `Desk` 上层包装，守 R42/R50）。
   - 每次合并用纯函数 `merge_timeframe(desk, update) -> Result(Desk, MergeError)`：只沿 `instrument.put_timeframe` → `broker.put_instrument` → `desk.put_broker` 做不可变 spine 写回，未变兄弟分支结构共享；缺失 `broker_id` 返回 `Error(MergeErrorBrokerMissing(broker_id))`（`Broker` 出生留给 `main` 启动接线，不混入消息或 bar 请求）。
   - worker 并发结果经 `main` 邮箱串行到达，每条都基于 `main` 手上**最新 `desk`** 合并，天然无锁且无 lost update。
3. **view 更新不等根 `Desk`**：R119 的 `working_databar_archived(tf, emit)` 内部 `emit(archived_timeframe)` 完全未改；`emit` 闭包由接线处构造捕获目标窗口 `Instance`，在归档静止瞬间立即发 `databar_feed_event`（22-16 接缝），与 `main` 的 `receive` 合并互不阻塞。

## 4. 门禁与机制实测（GREEN `19b2b5f`）
- `gleam format --check src test` / `gleam check` / `gleam docs build` / `gleam export package-interface` 全过。
- `gleam test` = **`229 passed, no failures`**（235 − 10 − 1 + 5 = 229，与预算一致）。
- WAE（`gleam build --warnings-as-errors`）= **11**（恰为基线 11，Step B 临时 1 条已清零）。
- 四机制均以 **`bash scripts/...`** 执行：
  - `check-split-types.sh`：**22** 个已登记，无新增候选（`merge_timeframe` 2 参数非 tuple 返回不入候选；删 `ingest_sourcebar` 减少 1 条）。
  - `check-dead-symbols.sh`：**无残留**（`ingest_sourcebar` 入 `DELETED-SYMBOLS.txt` 后 `src/`/`test/` 0 提及）。
  - `check-provider-boundary.sh`：扫描 **31** 个源文件（由 32 减 1，因 `desk_ingest.gleam` 删除），内层 0 provider import。
  - `check-dead-code.sh`（G2）：**无新的无读者候选（34 个已登记）**；`DEAD-CODE-ALLOWED.txt` 非注释 **35** 行（= G2 34 + `account_entry_applied`）。

### G2 预期偏差如实记录（不掩盖、不伪造自调）
R120.2 立项时预估删 `desk_ingest` 后 G2 由 32 变 31。实际 GREEN 首次跑 G2 时红了 3 个新候选：`sourcebar_gate`、`sourcebar_ingested`、`timeframe_at`——原因是 **`desk_ingest` 原来是这三个函数在 `src/` 的唯一调用方**（此前它们不算 G2 全靠 `desk_ingest` 调用）。我们**没有**为了消红去写假调用，而是按 R116.3 与入口规则把这三者如实登记进 allowlist、`UNUSED-SYMBOLS.md` §1 和 `DEBT-REGISTER.md` §5，说明其未来调用方是 L6 Timeframe worker 泵接线；并在 R120.2 §4 加更正注记。`merge_timeframe` 因被同文件 `desk_loop` 真实调用，未进 G2。L6 worker 泵在 `src/` 拉起后，这三个函数会自然退出 G2/allowlist。

## 5. 变异验证（3 个隔离临时 worktree 并行 `gleam test`，跑完已 `git worktree remove --force`）
| 变异 | 改动（`src/glibe.gleam`） | 实测结果 | 抓红的测试 |
|---|---|---|---|
| M1 | `merge_timeframe` 写回后返回 `Ok(desk)`（丢写回） | exit 1，`226 passed, 3 failures` | `merge_timeframe_writes_target_slot_and_keeps_sibling_interval_test`、`merge_timeframe_serial_merge_keeps_parallel_workers_slots_test`、`timeframe_entry_and_desk_merge_share_exact_archive_snapshot_test` |
| M2 | `updated_instrument` 用 `instrument.Instrument(dict.new())` 起步再插槽（抹掉兄弟 interval/instrument 槽） | exit 1，`228 passed, 1 failures` | `merge_timeframe_writes_target_slot_and_keeps_sibling_interval_test`（精确红兄弟槽位守护） |
| M3 | `Error(Nil)` 分支改为 `Ok(desk)`（静默吞掉未注册 broker） | exit 1，`228 passed, 1 failures` | `merge_timeframe_unregistered_broker_errors_without_changing_desk_test`（精确红 typed error 契约） |

三个临时 worktree 均已正规移除，`git worktree list` 只剩主工作区；主仓 `build/` 从未删除或改时间戳。

## 6. 未做边界与后续说明
- 未改 `Timeframe` 字段、未改 `working_databar_archived`/`sourcebar_ingested` 签名与 emit 语义（R119），`databar_processing` 仍单参数纯函数（R95）。
- `src/glibe.gleam` 当前是 R120.1 根 `Desk` 合并循环骨架（`main` 持有初始 `Desk` 并阻塞于自身 `Subject`），尚未 spawn L1 provider 泵、Timeframe worker 进程或 Plushie `Instance`（worker 泵与 Plushie 多实例挂载属下一步 L6 接线；L1 细节留 22-11a/b/c，L4 交易 types 留 22-13 且需 owner 启动令，守 R115.1/R116.7）。
- 工作区原有的 `.gitignore` 未提交改动（新增 `.crush/`，非本会话产生）始终保持未暂存、未修改、未提交。
