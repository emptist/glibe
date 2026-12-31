# 22-07 SUMMARY — KDJ 四元 tuple → `KdjHelper` record

状态：**DONE（GREEN 已推送）**。日期：2027-01-01。分支：`some-list-to-dict`。

## 1. 交付物与范围（契约 §7 切分）
- `src/glibe/kdj.gleam` 新增公开 record `KdjHelper(kdj_h, kdj_h_idx, kdj_l, kdj_l_idx)`（R103 `Kdj⇒KdjHelper`、R21 全名构造子）与 `KdjWindow(databar_dict, start_idx, end_idx)`。
- 原 `#(Float, Int, Float, Int)` 四元 tuple 及 `.0/.1/.2/.3` 位置解构全部移除：`rsv_extrema` 返回 `KdjHelper`，内部改读 `extrema.kdj_h` 等具名字段；`batch_window`/`fold_window`/`fold_extrema` 全部改为 2 参 record 签名。
- `docs/SPLIT-TYPE-ALLOWED.txt` 删 `batch_window`/`fold_extrema`/`fold_window` 三行：**29 → 26 条登记**（文件总行数 32 → 29，含 3 行注释头）。保留 `kdj_stream` 与 `rsv_extrema` 两行（仍各 4 参，无 tuple 返回；`KdjSettings` 切片按契约 §7 留 22-08）。
- `kdj_stream` 公开签名本批不变；`sma.sma` 7 参调用与 `KdjSettings` 切片、`sma_mean` 均按契约 §7 顺延到 **22-08**（总纲 22-07 卡已在 Step B 注明此切分）。
- 既有 5 个 KDJ 手算测试期望值**一个数字未改**，全部原样通过。

## 2. Commit 链（全部先测试 RED commit 后实现 GREEN commit，均已 push）
- `d49460d` Step B Types/Skeleton：`KdjHelper`/`KdjWindow` 与调用链 record 化，仅最内层 `fold_extrema` 为 `todo`；`22-07-PLAN.md` 与总纲任务卡切分注记。
- `a7123b4` 纯 `test/` 行为 RED（`test/kdj_step_test.gleam` 新增 4 个测试）：`kdj_helper_and_window_record_shape_test` + 场景 A（缓存极值污染 `999`/`1` 指向离场 idx 0，证明从 dict 重扫）+ 场景 B（`||` 左支单独触发 + 离场根 `high=100/low=1` 放入 dict 验证窗口不含 `idx-size`）+ 场景 C（`||` 右支单独触发 + 高低极值并列 tie 保留更早 idx）。期望值经 `awk` 以 IEEE-754 double 算出后作 `float.loosely_equals`（容差 `0.000001`）。
- `095235c` 纯 `src/` + allowlist GREEN：填 `fold_extrema`（严格 `>.`/`<.` 才换 idx、`float.max`/`float.min` 取值），删 allowlist 3 行。零 `test/` 改动。

## 3. 实测门禁数字
- **RED**：`gleam test` = **192 passed, 3 failures**，3 个失败全部为 `src/glibe/kdj.gleam:290` 的 `todo` 崩溃（场景 A/B/C 精确命中）。
- **GREEN**：`gleam test` = **195 passed, no failures**（191 + 4 新增）；`format --check` / `check` / `docs build` / `export package-interface` 全 0。
- **WAE**：GREEN 回到 **14** = 基线 9（`ib/sourcebar.gleam` 8 + `desk.broker_at` 1）+ `price_filter` 2（22-10 清）+ `trading_management` 3（22-13 前暂停）。Step B 临时 3 条（`fold_extrema` 的 1 个 Todo + 2 个未用参数）未用 `_` 静音，已随 GREEN 全部消掉。R48 合规。
- **四机制**：`check-dead-code.sh`、`check-dead-symbols.sh`、`check-provider-boundary.sh`、`check-split-types.sh` 全 exit 0。代码中 `#(` 为 **0**（连注释字样也已改写），`grep -c` 实测 0。
- **owner `<**human:` 批注**：7 处原样未动。

## 4. 变异测试证据（均用 `/tmp` 备份恢复，未删 `build/`）
1. **机制变异**：把 `fold_extrema` 返回类型临时改为 `#(Float, Int, Float, Int)` → `bash scripts/check-split-types.sh` **exit 1**，输出点名 `src/glibe/kdj.gleam:fold_extrema` → 从备份恢复，`cmp` 一致。
2. **行为变异**：把 `float.max(extrema.kdj_h, databar.high)` 错改为 `float.max(extrema.kdj_l, databar.high)` → `gleam test` **exit 1（193 passed, 2 failures）**：场景 A `kdj_h` 得 `23.0`（期望 `25.0`）、场景 C 得 `22.0`（期望 `25.0`），断言精确抓到错位 → 恢复备份。
   - **踩坑记录（工具链事实）**：`extrema.kdj_h` 与 `extrema.kdj_l` 字节数完全相同，`cp` 在同一秒内覆盖恢复后，文件 **size 与秒级 mtime 均未变**，撞上 Gleam 增量编译缓存，`gleam test` 首轮仍跑变异后的 beam（显示 `193 passed, 2 failures`）。修复：`touch` 跨秒刷新 mtime 后重跑立即恢复 **195 passed**。以后做「同字节数原地变异恢复」必须跨秒 `touch`（或改内容长度）后再验绿。

## 5. 遗留与下一批
- 22-08 接手：KDJ `settings: IndicatorNumbers` → `KdjSettings` 切片；`sma.sma` 7 参 → `sma_mean(SmaName)`（契约定名 `sma_mean(SmaMeanInput)`）；内管其余步骤切片与 `MovingAverage` 改名、`interval.all()` 方案乙、薄路由 `ingest_sourcebar`（修 D1）与删 `broker_at`（基线 WAE 9→8）。
