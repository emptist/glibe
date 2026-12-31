# 22-09 SUMMARY — lower_case_type_name 整名修正与 leaf/branch 读者核查

## 1. 提交链（均已 push）

- PLAN：`b5467df`（`22-09-PLAN.md`；ROADMAP 小笔误 `desk.b` 改为 `desk.broker_at`；`leaf_depth` 数值形态按总纲 §5.2 登记到专属文档，R113 不在对话提及）。
- Step ① Doc（纯注释，零代码行改动）：`84f4f13`。更新 `src/glibe/leaf.gleam` 与 `src/glibe/branch.gleam` 的模块与函数文档，删去「`timeframe.branches(..)` 调 `leaf_depth(..)`」这一不成立的陈述。
- 纯测试 RED：`de236ea`。`test/glibe_test.gleam` 的 `branch_readers_and_lower_case_type_name_test` 改断言 `"yang_branch"` / `"yin_branch"`，`test/domain_steps_test.gleam` 新增 2 个窗口区分测试。实测 `207 passed, 1 failures`，唯一失败为 `test/glibe_test.gleam:891`：`left: "yang"`，`right: "yang_branch"`。新增 2 个窗口测试因对应 body 原本已正确，在 RED 阶段即通过，改由 GREEN 变异测试证明其有效性。
- GREEN：`d503f69`。`src/glibe/branch.gleam` 的 `lower_case_type_name` 两臂返回 `"yin_branch"` 与 `"yang_branch"`；`docs/DEAD-CODE-ALLOWED.txt` 删去陈旧条目 `get_broker` 与 `to_string`（二者在 `src/` 均已有真实调用方），非注释条目从 37 降到 35（净减 2）。

## 2. 门禁、机制与 WAE

- `gleam format --check src test`、`gleam check`、`gleam docs build`、`gleam export package-interface` 全部通过。
- `gleam test`：`208 passed, no failures`（比基线 206 多 2 个测试）。
- 四机制脚本全部通过：`check-split-types.sh`（20 条登记）、`check-dead-code.sh`（33 个候选均在 35 条允许清单内）、`check-dead-symbols.sh`、`check-provider-boundary`（脚本名 `scripts/check-provider-boundary.sh`）。
- WAE = **13**，与 GREEN 前一致：IB 基线 8（`src/glibe/ib/sourcebar.gleam`）+ `price_filter.check` 2（22-10 消除）+ `account_entry_applied` 3（R115.1 留待 22-13）。未新增 `_` 参数。
- owner `<**human:` 批注全 `src/` 共 7 处，原字未动。

## 3. 变异测试（跨秒 `sleep` 加 `touch` 恢复，未删 build）

在 `src/glibe/branch.gleam` 依次注入 3 个变异：

1. `YangBranch` 分支返回 `"yang"`：`207 passed, 1 failures`，由 `branch_readers_and_lower_case_type_name_test` 抓红。
2. `start_end_move` 终点改用 `exit_bar`：`206 passed, 2 failures`，由 `domain_steps_test.gleam:143` 与 `:162` 两处断言抓红。
3. `enter_exit_move` 起点改用 `start_bar`：`206 passed, 2 failures`，由 `domain_steps_test.gleam:180` 与 `glibe_test.gleam:877` 抓红。

恢复后 `diff` 字节一致，复跑 `208 passed, no failures`。

## 4. PDCA 实测修正（为什么不伪造 src 调用点）

1. **`leaf_depth` 在 frozen glib 的 `src/` 里也没有生产调用方**。全仓检索只有 `glib/src/glib/leaf.gleam:63` 的定义、`glib/src/glib/census.gleam:15` 的注释提及和测试调用；该注释对应的叶统计报告早在 2026-10-03 就被移除（见 `census.gleam` 模块头自述）。
   - 把 `leaf_depth` 塞进 `leaves` / `branches` / `apply_manual_strategy` 违反 R6（关闭只看长度）并把未裁定的份额形态混入引擎。
   - 新建一个 `pub fn` 汇总包装去调它，只会把孤儿后移一层并增加 G2 允许清单条目。
   - 故按 R105 保留函数（owner 2026-12-16 §8.8 允许为 function）与欠账登记，`leaf_depth` 数值形态已按总纲 §5.2 登记到专属文档。
2. **`start_end_move` / `enter_exit_move` 在 glib 的真实读者属于被延期的边界层**：`glib/src/glib/web/branch_view.gleam:91-126`（`branch_json` 的 `start_end` 与 `enter_exit`）和 `glib/src/glib/census.gleam:453`（`summarise_branches` 分支统计）。总纲 §5.4（`22-00-MASTER-PLAN.md` 第 203 行）规定本阶段不建 View 投影类型，故不新建 JSON 或 View-model 壳凑调用，保留二者 R105 欠账登记并强化断言。

## 5. 命名与 R107 自裁结论（R114）

- `lower_case_type_name` 留在 `src/glibe/branch.gleam`：owner 在 2026-10-21 逐字要求跨模块共用这个函数名，NAMING 1.25 要求写完整类型名（`"yin_branch"` / `"yang_branch"`，与 frozen glib `branch.gleam:77` 一致）。它不是可删的临时 UI 字符串包装；在其报告/投影读者建成前继续保留在 `DEAD-CODE-ALLOWED.txt`。测试中禁词 `polarity` 已随断言更新移除。
- `branch.next_yang_branch` / `next_yin_branch` 不改签名：参数来自 `Timeframe` 的不同字段与 `BranchSettings`，并非拆开同一个 record 的两个字段；收 `Timeframe` 会造成 `branch` 反向 import `timeframe` 循环，故保留在 `SPLIT-TYPE-ALLOWED.txt`（20 条不变）。
- `leaf.leaf_cma` 两个参数是两根不同的 bar，返回 `Float` 非 tuple，同样留清单。

## 6. 下一步

22-10：只对 `price_filter.check` 写行为 RED → GREEN（消除 `price_filter` 2 条 WAE，预期总 WAE 13 → 11）。`check` 在 `DEAD-CODE-ALLOWED.txt` 的条目必须保留（填掉 `todo` 字符串后它会变成真实 G2 候选）。完成后到 Checkpoint C 停下汇报。
