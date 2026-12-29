# 22-05 SUMMARY — TIMEFRAME / settings 切片 / KDJ / `desk_ingest` 契约与 S12 实验

日期：2026-12-30。总纲任务 22-05 完成，**停在 Checkpoint B 交 owner 审骨架**（owner 2026-11-30 规矩：*"设计思路出来后，计划和代码中的文档写好之后，停止，让我看"*；总纲 §8 防线：未过 Checkpoint B 不写任何新 body）。

## 1. 产出清单

- 契约稿：`.planning/phases/22-top-down-rebuild/22-05-TIMEFRAME-CONTRACT.md`（含目标 `////` 要点、精确签名表、被取代旧函数/类型/旧测试逐批清单、D1 缺陷证据、Checkpoint B 确认项 B-1～B-7）。
- S12 探针归档：`.planning/phases/22-top-down-rebuild/s12-probe/`（`gleam.toml`、`PROBE-NOTE.md`、9 个 `.gleam` 骨架文件，位于 `src/` 之外，主仓不编译；`PROBE-NOTE.md` 给出复制到 `/tmp` 复现命令）。
- `src/` 改动**严格只有 3 个模块的 `////` 文档**（≤4 上限）：`src/glibe/timeframe.gleam`、`src/glibe/config.gleam`、`src/glibe/desk_ingest.gleam`。零 type/字段/函数签名/函数体改动；owner 7 处 `<**human:>` 批注**逐字保留**（`grep` 计数保持 7 行，说明文字里刻意不重复写该标记以免虚增 grep 数）。

## 2. S12 实验结论（真实编译器，非散文拍板）

| 抉择 | 候选 | 编译器结果 | 裁定与依据 |
|---|---|---|---|
| `desk_ingest` 归属 | 甲：并入 `desk` 模块 | 编译通过（证明「编译器绿 ≠ 归属对」） | **否决**：R50 owner 逐字 *"you ask a desk to do the things that should be done by the instrument? are you mad?"*，本层模块只读写本层 Dict |
| 同上 | 乙：独立薄路由模块（只做 gate → owning `Timeframe` 外管 → 各层自身 pair 写回） | 编译通过，0 R107 候选 | **采纳**：甲违反 R50；乙把跨三层写回收成一个薄职责，去掉 tuple 返回、重复 `interval` 参数、`broker_at` `todo`、旧 `archived_databar` 冒充新根（D1） |
| SMA 7 参表 | 甲：3 个函数闭包收进 `SmaRule` record | 编译通过 | **否决**：把跨模块 getter/setter 闭包藏进 record，仍是包装游戏 |
| 同上 | 乙：`sma_mean(SmaMeanInput) -> Float`（1 参纯数学、0 函数参）+ 各模块自写 `sma_*`/`m` 字段 | 编译通过，0 R107 候选 | **采纳**：R107 + owner 反抽象绕弯原话；递推公式逐行沿用现 `sma` body 不改 |
| KDJ 极值 | `KdjHelper`（初稿写 `KdjExtrema`，2026-12-30 经 **R114 自裁**按 R103 明文 `Kdj ⇒ KdjHelper` 改定 `KdjHelper`；4 字段原名）+ `KdjWindow(databar_dict, start_idx, end_idx)` | 编译通过；`fold_window`/`fold_extrema`/`batch_window` 目标签名均 ≤2 参且无 tuple | **采纳**：22-07 RED→GREEN 用 `KdjHelper` 替换，可删 3 行 allowlist 并用变异测试验机制红 |

## 3. 关键发现（全部落进契约与后续 RED，没在骨架期藏掉）

1. **D1 真缺陷**：`desk_ingest.feed` 在 bar 被 `bar_admitted` 拒掉（`working_databar` 置 `None`）时，`working_databar_archived` 不动，`archived_databar` 还是上一根，而 `feed` 照读该字段并返回 `Ok(#(updated_desk, 旧bar))` ⇒ 把旧 bar 冒充新归档根返回。22-08 RED 钉 `Error(IngestErrorBarNotAdmitted)` 且 Desk 不变。
2. **`broker_at` 可根除**：实测 `desk.broker_at` 在 `test/` 0 调用、生产唯一调用方是 `desk_ingest.gleam` 的 `feed`。`ingest_sourcebar` 改用 `desk.get_broker` + 请求里的 `missing_broker` 后，`broker_at` 全仓 0 读者连同 miss `todo` 一起删 ⇒ **基线 WAE 从 9 降为 8**（届时同步 `.planning/GDLTDD.md` 与总纲 §2）。
3. **`kdj_d_period` 是死 config 字段**：`src/` 无任何计算读取（D 与 K 共用同一 alpha，`kdj.gleam:110` 注释记录 idib 规则）。已从 `KdjSettings` 排除；是否从 `IndicatorSettings` 全删请 owner 在 Checkpoint B-5 确认。
4. **`interval.all()` 的根因**：它的 4 处 `src/` 调用全部在服务 `Dict(Interval, …)` 表的构造与「表可能缺 key」的运行时校验（`covers_all`/`at_interval`）。而 config 是 Gleam 源码字面值（无外部解析），闭集穷尽 `case` 函数能让「漏一个周期」在**编译期**报错，使 Dict 表 + `all()` 生产读者 + `SettingsError` 校验机制整体失去必要 —— 作为推荐方案 B-1 乙呈 owner（B-1 甲保守保留 Dict 表仅拆 tuple 也备好）。无论甲乙，`per_interval` 的 `#(SmaSeries, Int)` tuple 必删。

## 4. 切片与签名定案摘要（细节以契约稿 §2/§3/§5 与代码 `////` 为准）

- 新增 4 个切片 record（放 `config.gleam`）：`SmaWindowSettings(series, window_size)`、`BollingerSettings(sma_for_bbm, window_size, bb_multiplier)`、`KdjSettings(kdj_window_size, kdj_k_period, kdj_m_period)`、`BranchSettings(branch_exit_leaf_size)`。
- `IntervalSettings` 改为装这 8 份切片，`config.settings_for(interval) -> IntervalSettings` 签名不变（仍 total）；`IndicatorNumbers` 在 22-08 迁移后删除。
- 内管 `databar_processing` 拉直成**一条直管**（删 `indicator` 中间包装函数，贴 R95 伪代码）：5×`calc_sma_series(SmaWindowSettings)` → `calc_bb(BollingerSettings)` → `calc_kdj(KdjSettings)` → `bar_admitted` → `leaves(BranchSettings)` → `branches(BranchSettings)` → `apply_manual_strategy`。
- 为**防半截编译撕裂**对总纲任务边界做的一处明确调整（已在契约 §7 标注）：SMA `sma_mean`/`sma_series` 与 BB `BollingerSettings` 的切片参数替换统一放在 **22-08** 一次做；**22-07 专注 KDJ `KdjHelper` record 化**（手算期望不改；名由 R114 定），避免 22-07 与 22-08 同时改 `IndicatorNumbers` 类型引用导致中间态编译困难。
- `SPLIT-TYPE-ALLOWED.txt` 预计净减：确定删 **7 行**（`per_interval`、`calc_sma_series`、`sma`、`fold_window`、`fold_extrema`、`batch_window`、`desk_ingest:feed`）；若 B-1 选乙再删 `at_interval`/`covers_all` **2 行**（29 → 22 或 20）。`branch.next_*` 两行在 22-08 另行审查，不虚报预减数。

## 5. 门禁与机制实测（22-05 代码 `////` 修订后）

- `gleam format --check src test` = 0；`gleam check` = 0 error；`gleam docs build` = 0；`gleam export package-interface --out /tmp/glibe-iface.json` = 0。
- `package-interface.json` 经 `jq` 验证三个修改模块的 `documentation` 中都能查到 `22-05-TIMEFRAME-CONTRACT.md`（计数 = 3）。
- `gleam test` = **180 passed, no failures**（无测试改动，手算期望零变化）。
- WAE = **18**（与 22-04 结束一致：基线 9 + 22-04 已登记骨架 9；22-05 未新增任何 warning）。
- 四个机制全绿：R107（29 登记）、G2（33 登记）、DELETED-SYMBOLS（0 残留）、PROVIDER-BOUNDARY（0 违规）。

## 6. 当前停点

**Checkpoint B**（22-04～22-05 已完成，2026-12-30 更新）。原 §8 各技术选型与命名已由 R114 按 owner「正确、清洁、严密、高效」四原则自裁定案（结论见 `docs/RULINGS.md` R114 自裁表；仅 2 个确实不知的领域未知项留在 `PENDING_DECISIONS.md`）。当前仍按总纲停在 Checkpoint B 等 owner 审骨架；过审后按 22-06（RED 测试 commit → GREEN `src` commit）→ 22-07 → 22-08 → 22-09 → 22-10 顺序推进，22-06 起的命名/选型直接照 R114 自裁表执行。
