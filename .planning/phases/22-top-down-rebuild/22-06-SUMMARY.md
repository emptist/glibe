# 22-06 SUMMARY — `Action` codec、`DataBar.action` 与 `apply_manual_strategy` 落地

完成时间：2027-01-01。总纲任务 22-06 + 契约 `22-05-TIMEFRAME-CONTRACT.md` §3.3 + R112 / R112 补正 / R114 / R110。
Checkpoint B 由 owner 2027-01-01 指令「有680.77积分，你可以按计划继续」放行。

## 1. Commit 链（全部已 FF push 到 `origin/some-list-to-dict`）

| 步骤 | Commit | 范围与证据 |
|---|---|---|
| 外部评审存档 | `f75f6ee` | `docs/REVIEW-2026-12-30.md` 原样入库（恢复干净工作树） |
| Step A PLAN | `a5f90f5` | `22-06-PLAN.md`（目标签名、R112 补正矩阵、被取代旧测试清单） |
| Step B Types/Skeleton | `5daa824` | `src/` `DataBar.action: Action`、`to_databar` 出生 `action.Watch`、`apply_manual_strategy` `todo` 签名接进内管；删旧 `strategy`/`manual_signal`/`trading/signal.gleam`；`test/` 纯机械字段标签迁移；临时 G2 行 `recognised_this_bar` |
| Step C RED（纯 `test/`） | `58bdd5c` | 新增 `action_codec_test` 与 12 个 `apply_manual_strategy` 矩阵/优先级/不查 dict/管道链测试；对 Step B `src` 跑出 **171 passed, 20 failures**（20 个全部是 `todo` 崩溃） |
| RED 夹具修正（纯 `test/`） | `a2ff790` | 管道链测试第二根初版为上升 OHLC（11.0），实测触发真实 YangBranch 识别得 `Buy`；改平盘 OHLC 以专测 `Watch→Watch` 链。先在未填体 `src` 上复验 **171 passed, 20 failures** 再提交，确保测试 commit 严格在 GREEN 前且不混实现 |
| Step D GREEN（纯 `src/` + 同步非测试） | `cd1e52e` | 填 `action.to_string`、`action.from_string`、`timeframe.apply_manual_strategy`（`archived_databar.action` O(1) 直读）；清理 `leaf`/`branch` 注释旧 `strategy(..)` 引用；移除 Step B 临时 G2 行（allowlist 净增 **0**） |

## 2. 实测验收

- **RED → GREEN 数字**：RED（`a2ff790` 独立复验）`171 passed, 20 failures` → 先填 `action` codec 后实测 `172 passed, 19 failures`（单 body 推进证据）→ GREEN（`cd1e52e`）**`191 passed, no failures`**（净增 11 个测试，删除 1 个旧三态 codec 测试与 2 处旧前提断言）。
- **六门禁**：`format --check` = 0；`check` = 0 error；`test` = 191 passed；`docs build` = 0；`export package-interface` = 0；`build --warnings-as-errors` = **14 条 warning**（exit 1 符合当前非零基线跟踪口径）。
- **WAE = 14 精确分布**：基线 9（`ib/sourcebar.gleam` 8 条 + `desk.gleam` `broker_at` 1 条）+ `price_filter.gleam` 骨架 2 条（22-10 清）+ `trading_management.gleam` 骨架 3 条（按 R115.1 由 22-13 裁定，不编假 body）。**22-04 `action.gleam` 的 4 条 WAE 已全部清零，Step B 临时 2 条清零**。
- **四机制脚本**：`check-dead-code.sh` / `check-dead-symbols.sh` / `check-provider-boundary.sh` / `check-split-types.sh` 全部 exit 0；`SPLIT-TYPE-ALLOWED.txt` 未新增，`DEAD-CODE-ALLOWED.txt` 与 Step B 前完全一致。
- **owner `src/` 批注**：**7 处原字保留**（未触碰）。
- **R48 / R13 / R107**：零 `_` 参数静音；`previous_bar.action` 的 `case` 用 `Buy | Hold` 与 `Sell | Watch` 穷尽四构造子无 `_`（仅 `from_string` 对 `String` 开集用 `_ -> Error(Nil)`）；`apply_manual_strategy` 1 参、内部内联不拆字段设 helper。

## 3. 偏差记录（按 PDCA 如实归类，不隐藏）

1. **Step B 含机械 `test/` 标签迁移（已先在 `22-06-PLAN.md` §2 写明）**：实测 Gleam 1.19.2 的 `gleam check` 和 `gleam build` 都连 `test/` 一起编译，单改 `src/` 字段名会让 commit 编译报错。故 Step B 含 `test/` 纯机械字段名迁移（无新行为断言），行为 RED 测试仍单独在 `test/` commit 且在 GREEN 之前；GREEN commit 实测不含任何 `test/` 文件。
2. **首个管道链测试初版第二根误用上升 OHLC**：GREEN 首轮出现 `190 passed, 1 failures`（`archived1.action` 实际 `Buy`）——经查是 bar1 在 `leaves`/`branches` 中真实识别出 YangBranch，策略按规则给出 `Buy`，证明生产链路识别分支确实生效。将测试改平盘 OHLC 后**先将测试修正独立提交并在未填体代码上复验 RED（`a2ff790`）**，再套回 GREEN 得到 `191 passed, 0 failures`，保持测试/实现提交边界干净。

## 4. 下一批直接衔接

- 下一批 **22-07**：KDJ `#(Float, Int, Float, Int)` 四元 tuple → **`KdjHelper`** record（R114 按 R103 定名，字段 `kdj_h`/`kdj_h_idx`/`kdj_l`/`kdj_l_idx`），手算 KDJ 期望一个数字不改；删除不再违规的 `SPLIT-TYPE-ALLOWED.txt` 条目并做变异测试证明 split 机制会红（按 GDLTDD 当前禁 `rm -rf build` 用 `gleam clean` 或增量可靠验证？——注意 MEMORY 铁律是「永不 `rm -rf build`」，变异测试可用改源注入缺陷 → `gleam test` 红 → 还原，不需要 `rm -rf build`，因改动的是源文件内容而非缓存清理）。
