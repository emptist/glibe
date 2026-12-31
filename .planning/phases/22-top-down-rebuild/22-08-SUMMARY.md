# 22-08 SUMMARY — 内管直管 + settings 切片 + `sma_mean` + `MovingAverage` + 薄路由 `ingest_sourcebar`

> 计划：`22-08-PLAN.md`；契约：`22-05-TIMEFRAME-CONTRACT.md` §2/§3/§4/§5.2/§5.3/§6/§7。
> 完成时间：2027-01-01。分支 `some-list-to-dict`（已推送 `origin`）。

## 1. Commit 链（GDLTDD 六步分离）

| 步 | Commit | 范围 | 实测结果 |
|---|---|---|---|
| Step B Types/Skeleton | `3c539b8` | `config`/`interval`/`sma`/`bollinger`/`kdj`/`timeframe`/`desk_ingest` 切片与签名落位 + 4 个 `todo` + 测试机械迁移 | `check` 0 error、四机制绿；WAE = **23**（基线 9 + 原非基线 5 + 新增 9）；`gleam test` 159 passed, 30 todo failures |
| Step C 行为 RED | `b191492` | **仅 3 个 `test/` 文件**（重写 `desk_ingest_test` 为 `ingest_sourcebar` 行为测试，`config_test` 加 3 测试，`sma_step_test` 加 `sma_mean` 4 纯数学测试 + 类型形状） | **`161 passed, 38 failures`**，38 个失败逐条核日志全部是 22-08 的 `todo` 崩溃：`sma.gleam:93` 26 处、`config.gleam:119` 7 处、`config.gleam:126` 1 处、`desk_ingest.gleam:76` 4 处；零断言数值不符、零编译错误；四机制绿 |
| Step D GREEN | `50c7bcf` | **纯 `src/` + `docs/SPLIT-TYPE-ALLOWED.txt`**（9 文件） | **`199 passed, no failures`**；六门禁其余全 0；四机制全绿；WAE = **13**（IB 新基线 **8** + `price_filter` 2 + R115.1 暂停的 `trading_management` 3） |
| Step E 文档收尾 | 本批 docs commit | 本 SUMMARY + `.planning/GDLTDD.md` 基线 9→8 + 总纲基线表述 + ROADMAP/STATE/DEBT/memory | docs-only |

注：`default_branch_exit_leaf_size` 在 RED 阶段直接测试撞 1 次 `todo`；经 `settings_for` 调用的分支因 Gleam 从左到右先算 `let centre = default_sma_for_bbm(interval)` 而先在 :119 崩溃（7 处）——GREEN 后 `settings_for_assembles_resolved_slices_test` 对 `branch == BranchSettings(40/8/2)` 做了完整字段断言并已全绿。

## 2. 落地内容核对

- **`config.gleam`**：`SmaSeries` → `MovingAverage`（5 个带全名前缀构造子，R21/R114）；`IndicatorSettings` 9 常量字段（删 `sma_for_bbm` Dict 与死字段 `kdj_d_period`）；四个每步切片 `SmaWindowSettings`/`BollingerSettings`/`KdjSettings`/`BranchSettings` + `IntervalSettings` 只在内管头部拆用；`default_sma_for_bbm`（Medium×7、1wk Small、1mo Tiny）与 `default_branch_exit_leaf_size`（40×7、1wk 8、1mo 2）均为 9 臂穷尽 `case` 总函数（方案乙，取代 Dict 表与运行时 `validate`）。旧 `SmaSeries`/`IndicatorNumbers`/`StructureSettings`/`Settings`/`SettingsError`/`per_interval`/`for_interval`/`for_interval_default`/`at_interval`/`present`/`validate`/`covers_all`/`describe_error` 全部删除。
- **`interval.gleam`**：删 `pub fn all()`，owner 批注原文已逐字移存模块头 `////`（`interval.gleam:54`），代码里 `interval.all(` 调用为 0。
- **`sma.gleam`**：新增 `SmaMeanInput(window_size, held, previous_mean, arriving, leaving)`；`sma_mean(input) -> Float` 逐行搬旧 `sma` 三分支算术（含 `leaving = None` fallback 到 `previous`，符号一个不改）；`sma_series` 4 参 `(working_databar, archived_databar, databar_dict, SmaWindowSettings)` 直接 `case settings.series` 五臂写 `sma_*` 字段，无 getter/setter 闭包；删 7 参 `sma`。
- **`bollinger.gleam`**：`band` 第 4 参 `BollingerSettings`，直读 `settings.window_size`（删二次查窗分支），`bb_m` 用 `MovingAverage*` 构造子；BB 手算测试原值全绿。
- **`kdj.gleam`**：`kdj_stream` 第 4 参 `KdjSettings`；M 由 KDJ 自己组装 `SmaMeanInput` 调 `sma.sma_mean` 后直接写本步 `DataBar.m`（不跨模块传闭包）。
- **`timeframe.gleam`**：删 `indicator` 包装层；`databar_processing` 为一条直管 `5×calc_sma_series(settings.sma_*) |> calc_bb(settings.bollinger) |> calc_kdj(settings.kdj) |> bar_admitted |> leaves(settings.branch) |> branches(settings.branch) |> apply_manual_strategy`；`calc_sma_series` 公开 2 参；`leaves`/`branches` 收 `BranchSettings`。`Timeframe` 零 settings 字段（R46）。
- **`desk_ingest.gleam` 薄路由与 D1 修复**：`ingest_sourcebar(desk, IngestRequest(broker_id, symbol, missing_broker, sourcebar)) -> Result(Desk, IngestError)`：①先 `sourcebar_gate`（拒绝 ⇒ `IngestErrorGateRejected(r)`，`Desk` 完全未触碰，先门后诞生）；②`interval` 取 `sourcebar.interval(of: qualified)`，`desk.get_broker` 命中用原 broker、miss 才用 `request.missing_broker`（不覆盖已有 `accounts`/`instruments`）；③`expected_idx` = 旧 `archived_databar.idx + 1`（`None` 为 `0`），跑 `sourcebar_ingested`；④`dict.get(processed_timeframe.databar_dict, expected_idx)` O(1) 确认落档，未落档 ⇒ `Error(IngestErrorBarNotAdmitted)` 不写回（修 D1：旧 `feed` 会把残留的旧 `archived_databar` 当新根返回，且旧 `feed` 在 `bar_admitted` 拒根后依然返回 `Ok`）；⑤三层各自 `put_*` 写回返回 `Ok(Desk)`（无 tuple）。旧 `feed` 与 `desk.broker_at`（含唯一 miss `todo`）整函数删除。

## 3. WAE 与 allowlist 清零核对

- **PLAN §3 登记的 9 条临时骨架 WAE（`file:line` gap list）全部清零**：4 个 `todo` 全部填体（消 4 Todo + 5 Unused），参数名 `interval`/`input`/`desk`/`request` 均在 body 中真实使用（未加 `_`）。
- **基线 9 → 8**：`desk.broker_at` 删除 ⇒ IB 基线外最后一条基线 Todo 消失。新 IB 基线 = **8**（3 Todo + 5 Unused，全在 `src/glibe/ib/sourcebar.gleam`）。已同步 `.planning/GDLTDD.md` 与总纲 §2/§5.3/§7/22-11c。
- **当前总 WAE = 13**（编译器汇总行 `error: 13 warnings generated.`）：
  - `src/glibe/ib/sourcebar.gleam` **8**（IB 基线，归 22-11c）
  - `src/glibe/trading/price_filter.gleam` **2**（`check` 骨架，归 22-10）
  - `src/glibe/trading/trading_management.gleam` **3**（`account_entry_applied` 骨架，按 R115.1 暂停至 22-13 裁定后处置）
- **`docs/SPLIT-TYPE-ALLOWED.txt`**：删 `config.gleam:at_interval`/`covers_all`/`per_interval`、`desk_ingest.gleam:feed`、`sma.gleam:sma`、`timeframe.gleam:calc_sma_series` 共 **6 行** ⇒ 29 → **23 行**（26 → **20 条登记**）。`sma_series`（4 参跨来源）与 `bollinger.band`（4 参）按 PLAN §1.3/§1.4 保留登记。
- **`docs/DEAD-CODE-ALLOWED.txt`**：`ingest_sourcebar` 作为薄路由入口继续登记（`DEBT-REGISTER.md` §5 入口类，待 22-11b/c provider 接线后有 `src` 读者再复核）。
- **owner `<**human:` 批注**：全仓 **7 处**与 HEAD 逐字比对一致（含 `sourcebar_gate` 的 `this function isnot fixed yet` 留待 22-14 闭环）。

## 4. 变异测试证据（全部先红后恢复）

1. **机制变异**：把 `sma_mean` 签名临时改为 `(input: SmaMeanInput, extra: Int) -> #(Float, Int)` ⇒ `bash scripts/check-split-types.sh` **exit 1**，输出点名 `src/glibe/sma.gleam:sma_mean` ⇒ 恢复。
2. **行为变异 A**：把 `default_sma_for_bbm` 的 `IntervalOneWeek` 臂改错为 `MovingAverageMedium` ⇒ `gleam test` exit 1，**196 passed, 3 failures**：精确打红 `config_test.default_sma_for_bbm_all_nine_intervals_test`、`config_test.settings_for_assembles_resolved_slices_test`、`settings_ownership_test.settings_for_interval_is_total_test` ⇒ 恢复。
3. **行为变异 B**：把 `ingest_sourcebar` 的 broker 选择改为 `let found_broker = request.missing_broker`（总是覆盖已有 broker）⇒ `gleam test` exit 1，**197 passed, 2 failures**：打红 `ingest_sourcebar_does_not_overwrite_existing_broker_accounts_test` 与 `ingest_sourcebar_three_consecutive_bars_advance_idx_test`（后者因覆盖清空 `instruments` 导致 `databar_dict` size 停在 1）⇒ 恢复。
- 每次变异恢复均先 `sleep 1.2` 再 `touch` 跨秒刷新 mtime（规避 22-07 记录的 Gleam 秒级 mtime+size 增量缓存假绿坑），恢复后完整重跑六门禁确认 199 全绿、WAE 13、四机制绿。

## 5. 诚实记录与偏差/遗留说明

- **D1 防御分支未伪造端到端触发 fixture**：`IngestErrorBarNotAdmitted` 由内管 `bar_admitted`（`indicator.single_bar_test`）拒根后 `databar_dict` 缺 `expected_idx` 触发；由于 `bollinger.band` 用凸组合写七带且 `single_bar_test` 有 `1e-9` 相对容差，公共 `ingest_sourcebar` 正常非负价格流无法自然触发该拒根。按 PLAN §1.7 与 §4.4 约定，测试中以 `IngestError` 两构造子的穷尽 `case` 类型测试覆盖 `IngestErrorBarNotAdmitted` 构造子（`ingest_error_closed_set_exhaustive_case_test`），其余真实路由行为（gate 先拒后诞生、空 Desk 三层诞生、连续 3 根 idx 0/1/2、`missing_broker` 不覆盖 `accounts`、原 Desk 不可变）均做行为 RED→GREEN。D1 本身的代码守卫逻辑（`dict.get(..., expected_idx)` miss ⇒ `Error(IngestErrorBarNotAdmitted)`）在 `src/glibe/desk_ingest.gleam` 内已落地。
- **类型绑定测试不单独产生 RED**：`ingest_sourcebar_type_shape_test`、`ingest_error_closed_set_exhaustive_case_test`、`sma_mean_type_shape_test` 与 `settings_ownership_shape_test` 属编译期类型钉，Step C 即通过；行为 RED 由其余断言测试贡献，合计 38 个 `todo` 失败。
- **留给后续批次**：`branch.next_yang_branch`/`next_yin_branch` 的 6 参 + `#(Option, Option)` tuple 返回 allowlist 2 条按 PLAN §2 留到 **22-09**（同模块 `leaf`/`branch` 读者归位一并收 record）；`leaf`/`branch` 字符串方法读者与 `lower_case_type_name` 留 **22-09**；`price_filter.check` 2 条 WAE 留 **22-10**；`sourcebar_gate` 完结判定与 `closed` 0 读者留 **22-14**。
