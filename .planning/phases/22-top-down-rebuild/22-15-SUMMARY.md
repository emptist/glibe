# 22-15 SUMMARY：整体架构 L5 UI 输出边界（Plushie + `bar_stream_chart`）闭环

> 依据：R116（owner 2027-01-01 11:31 七条 law，尤其第 3/6/7 条）、R116.6 补充（owner 14:47：Plushie 用 Gleam CLI 安装含 lib、无需 Rust；按规划继续）、R117（owner 15:04：`app`/`application` 只能在 BEAM/Elixir 语境理解，Plushie 多 `App` 实例并发 ≠ SwiftUI `App`）。
> 架构依据：`docs/DESIGN-2027-01-01-overall-architecture.md` §2、§5；PLAN：`22-15-PLAN.md`。
> 纪律核对：未执行任何 `rm -rf`（连 `build/dev` 也未删）；未用 Python 做文件操作；未用 `_` 静音任何参数；未 `--amend`；每步普通 push 到 `some-list-to-dict`。

## 1. 提交链（均已 push 到 origin/some-list-to-dict）

1. `0a37f2f`（前置 R116.1/4 批注清理，纯注释）：删除 `src/` 已修复的 7 处 `<**human:` 批注（原文在 RULINGS/issue/总纲 §6 留档），`src/` 批注数 **7 → 0**，`215 passed`。
2. `1e2683a`（前置架构与 R116 文档）：落 R116 七条逐字 law、`docs/DESIGN-2027-01-01-overall-architecture.md`（L0–L6 六层）、`docs/UNUSED-SYMBOLS.md` 专档。
3. `a7966a5`（依赖与无 Rust 实测 + 文档更正）：
   - 先实测 `mist`/`wisp` 在 `src/`+`test/` 为 0 import（VU 后遗留 web server 死依赖），`gleam remove mist`、`gleam remove wisp`（连带移除只被它们传递引入的 `glisten` 等；保留仍在用的 `gleam_http`/`gleam_httpc`/`simplifile`）。
   - `gleam add plushie_gleam bar_stream_chart` ⇒ hex 解析 `plushie_gleam 0.6.0`（依赖 `glepack`、`telemetry`）与 `bar_stream_chart 1.2.1`；`gleam.toml` 根级写 `plushie_rust_version = "0.7.1"`（位于 `[dependencies]` 之前，非 `[plushie]` 下）。
   - `gleam build` 纯 Gleam 编译通过；`gleam run -m plushie/download` 下载 `plushie-renderer-darwin-aarch64`（约 14 MB）到 `build/plushie/bin/` 并输出 **`Checksum verified.`**，全程零 Rust/cargo。
   - 核实官方文档 <https://plushie-gleam.hexdocs.pm/getting-started.html> 与包 README 原文 *"The precompiled binary requires no Rust toolchain."*；更正 AI 早先把根级版本键误当 Rust 源码编译开关的推断笔误（AI 笔误，非项目 issue），写入 `docs/RULINGS.md` R116.6 补充，并在原本没有 Plushie 安装说明的 `README.md` 与 `DEVELOPER_GUIDE.md` 补齐官方安装步骤（含勿误跑 `plushie/build` 说明）。
   - 上游下载器小瑕疵留档：`bin/plushie-renderer` 软链目标写成相对 cwd 的路径导致在 `bin/` 下断链，但 `plushie/binary.find()` 第 2 优先路径直接检查 `build/plushie/bin/plushie-renderer-{platform}-{arch}` 实体文件，运行定位不受影响；不改上游产物，`bin/` 已加进 `.gitignore`。
4. `b4c0172`：写 `22-15-PLAN.md`（三模块接口、Plushie 0.6.0 / `bar_stream_chart` 实测签名、手算 viewport 与精确浮点矩阵、G2 净减预算）。
5. `468c6d9` → **`926a049`**（Step B 骨架；一次真实 PDCA 纠偏）：
   - `468c6d9` 立 `src/view/chart_projection.gleam`、`src/view/branch_projection.gleam`、`src/view/chart_app.gleam` 三模块骨架（`////` 归属/READS/WRITES、`pub type`、逐 item `///`、全签名 `todo as "22-15 …"`）。
   - **偏差实录**：`branch_projection.gleam` 用了 `Option` 却漏写 `import gleam/option.{type Option}`，且 shell 多条命令用换行分隔（未 `set -e`），导致 `gleam check` 报 3 个 `Unknown type` 后仍继续执行了 commit/push。
   - 纠偏：立即补导入并用 `set -e` 严格串行复跑 `format --check`、`check`、`docs build`、`test`（215 passed）后提交修复 commit **`926a049`**（未 `--amend`）。此后所有批量门禁脚本一律 `set -e`。
   - **教训补充**：`gleam check` 连同 `test/` 一起编译（不只查 `src/`），后续批次跑 `check` 必须先把测试文件 import 同步好，或用明确路径 `git add` 隔离提交。
6. `8b10df1` + `05906ba`（R117 law 落盘与命名修正）：
   - `docs/RULINGS.md` 新增 **R117**：区分 ① OTP `application`（`.app` 资源 / hex `otp_app`）② Plushie `App` 描述值（`plushie/app.gleam:77` opaque record，只打包 `init`/`update`/`view` 闭包）与 `Instance` 运行实例（`plushie.start` 在 `RestForOne` supervisor 下为每个实例启动独立 `Bridge` 打开 renderer port + 独立 `Runtime` actor 跑 Elm loop）③ `try_plushie` 多实例并发（`try_plushie/src/try_plushie.gleam:4-5,769-790` 三次 `plushie.start` 生成互不共享 model 的实例）与 SwiftUI 进程级单场景 `@main App` 完全不同。
   - 函数 `chart_application` 更名 **`chart_plushie_app`**（直接对应 Plushie `App` 描述值类型），同步模块 `////`、PLAN 与 DESIGN（`05906ba`）。
7. `d8b85b7`（**纯 `test/` 行为 RED**，只新增 3 个测试文件 396 行）：
   - 实测 `gleam test` = **`215 passed, 10 failures`**；10 个失败**全部是新测试函数直接调用 Step B 骨架函数而崩溃于其 `todo`**，其余 215 个既有测试全过，无假绿。
   - 10 个 RED 测试逐名核对：
     - `chart_projection_test`（2）：`databar_to_chart_bar_maps_fifteen_fields_and_ignores_non_chart_fields_test`、`databar_to_chart_bar_maps_all_four_actions_test`。
     - `branch_projection_test`（3）：`ended_yang_branch_summary_all_four_windows_exact_test`、`growing_yin_branch_summary_has_no_size_or_moves_test`、`end_without_exit_gives_start_end_move_only_test`。
     - `chart_app_test`（5）：`initial_model_has_zero_bars_default_viewport_and_interval_test`、`databar_pushed_grows_chart_immutably_and_keeps_viewport_test`、`update_toolbar_buttons_route_to_exact_zoom_and_pan_steps_test`、`update_other_button_and_non_click_events_keep_model_test`、`view_returns_window_with_four_toolbar_ids_and_reacts_to_model_test`。
   - 写测试期修正两处 import 写法（编译期拦截）：`import glibe/databar.{DataBar}` 应为 `.{type DataBar, DataBar}`；`import plushie/event.{..., Event, ...}` 中 `Event` 是纯类型须写 `{type Event, Click, ...}`。
8. `def1f84`（**纯 `test/` 变异补证补强测试**，先于 `src/` GREEN 单独提交）：
   - 起因：变异 4（`databar_pushed` 每次对新建 `empty` chart 推入而丢弃旧 chart）首次跑出 **`225 passed` 存活**。
   - 根因（查 `bar_stream_chart` 库源码 `bar_stream_chart.gleam:393`）：库把内部 `count` 字段写成 **`bar.idx + 1`**（注释：*"The bar carries its own position … the count is idx+1"*），`bar_stream_chart.len(chart)` 返回的是这个 `count`，**不是推入次数**；测试用 `idx=0`、`idx=1` 时即使清空旧历史，`len` 仍是 1、2，而 `latest_close` 只看最后一根，故旧断言抓不到丢历史。
   - 补强：测试改为对 `bar_stream_chart.candle_shapes(chart)`（每 push 一根 `prepend` 一根）做精确列表形状模式匹配（推 0/1/2 根后分别为 `[]` / `[_]` / `[_, _]`），并在测试内单独用库 `push` 推满 30 根构造 `total=30` 的 viewport 测试场景。
   - 按 GDLTDD「事后补测试用变异补证」规则，先单独提交该纯测试 commit `def1f84`（补证绿 225、同变异红 224+1），再进 `src/` GREEN。
9. **`bddcf63`（GREEN）**：只改 `src/`（3 个新模块填体 + `src/glibe/branch.gleam` 仅更新 `///` 读者说明）与两份允许清单 txt（`DEAD-CODE-ALLOWED.txt`、`SPLIT-TYPE-ALLOWED.txt`），不含 `test/` 改动（测试已在 RED 与补强 commit 中先提交）。

## 2. GREEN 实现与领域边界核对

- **`src/view/chart_projection.gleam`（UI-A）**：
  - `databar_to_chart_bar(data_bar)` 收整根 `DataBar`（34 字段，R107），映射 14 个同名字段（`idx, open, high, low, close, volume, sma_medium, yin_leaf_cma, yang_leaf_cma, k, d, j, bb_u3, bb_l3`）+ 第 15 字段 `signal: action_to_signal(data_bar.action)`；不映射的 `sma_tiny`/`bb_m` 等不串入。
  - 私有 `action_to_signal` 4 臂穷尽 `case`（无 `_`）：`Buy→SignalBuy`、`Hold→SignalHold`、`Sell→SignalSell`、`Watch→SignalWatch`。库 `Signal` 共 6 构造子，另外 `SignalCall`/`SignalPut` 属期权信号，领域 `Action`（R112）不产生、不伪造映射。
  - 真实 `src/` 调用方 = `chart_app.databar_pushed`。
- **`src/view/branch_projection.gleam`（UI-B）**：
  - `BranchSummary(type_name: String, branch_size: Option(Int), start_end_move: Option(Move), enter_exit_move: Option(Move))` 字段名与领域函数名一致（R102）。
  - `branch_summary(branch)` 依次调用 `branch.lower_case_type_name(branch)`、`branch.branch_size(branch)`、`branch.start_end_move(branch)`、`branch.enter_exit_move(branch)`（`branch_projection.gleam:40-43`）。这使 4 个 `branch` 读者首次获得真实 `src/` 生产调用点。
- **`src/view/chart_app.gleam`（UI-C，Plushie 0.6.0 MVU 壳）**：
  - `Model(chart, viewport, interval)` 只持图表增量状态、视口与周期，不复制影子 `Desk`（R33/R116.5）。
  - `databar_pushed` 调 `bar_stream_chart.push(model.chart, chart_projection.databar_to_chart_bar(data_bar))`，保持 `viewport` 与 `interval` 不变；`///` 记录 `count = bar.idx + 1` 语义。
  - `update` 匹配 `Widget(Click(target: EventTarget(id:, ..)))` 的 4 个真实按钮 id（`chart_zoom_in`/`chart_zoom_out`/`chart_pan_left`/`chart_pan_right`）调库 `zoom_step`/`pan_step`（`total = bar_stream_chart.len(model.chart)`），返回 `command.none()`；其它按钮 id 与非点击事件返回原 model（对框架外部 `Event` 闭集用字面通配 `_` 分支，非参数 `_` 静音）。
  - `view` 返回 `List(Node)`：`ui.window("glibe_chart", ...)` 内 1 个 column 含 4 个按钮与 1 个 `chart_state_text` 文本（标题复用既有 `interval.to_string(model.interval)`，未新造包装函数）。
  - `chart_plushie_app(interval)` 用 `app.simple` 组装 `app.App(Model, Event)` 描述值；`main()` 用 `plushie.start(chart_plushie_app(IntervalOneMinute), plushie.default_start_opts())` 启动一个实例，`Ok` → `plushie.wait(instance)`，`Error` → `io.println_error(plushie.start_error_to_string(err))`（不 panic；测试从不调 `main`，`gleam test` 不开窗口）。
  - **K 线 canvas shape 翻译按 R116.7 延后到细节阶段**（壳阶段 `view` 诚实渲染最小窗口壳，不提前铺 canvas 细节）。
- **域边界铁律实测**：`grep -rn "import plushie\|import bar_stream_chart" src/glibe/` = **0 命中**（纯领域对 UI 库零 import；依赖方向只有 `view` → `glibe` 与 `view` → 外部 UI 包）。

## 3. Step B 临时 WAE gap list（21 条）与 GREEN 清零证据

Step B 阶段（`926a049` 隔离 git worktree 实测 `gleam build --warnings-as-errors`，不触碰主工作区 `build/`）总输出为 **`error: 32 warnings generated.`** = **11 条基线/挂账 WAE** + **21 条本批骨架临时 WAE**（下方逐条列全，行号为 `926a049` 快照；无一处 `_` 参数静音）：

### `src/view/branch_projection.gleam`（2 条）
| file:line | 警告类型 | 对应函数 | GREEN 去向 |
|---|---|---|---|
| 38:23 | Unused function argument | `branch_summary` 的 `branch` | 已用于 4 个字段读取 ⇒ 消 |
| 39:3 | Todo found | `branch_summary` | body 已填 ⇒ 消 |

### `src/view/chart_app.gleam`（13 条）
| file:line | 警告类型 | 对应函数 | GREEN 去向 |
|---|---|---|---|
| 43:22 | Unused function argument | `initial_model` 的 `interval` | 已写入 `Model.interval` ⇒ 消 |
| 44:3 | Todo found | `initial_model` | body 已填 ⇒ 消 |
| 51:23 | Unused function argument | `databar_pushed` 的 `model` | 已读 `model.chart` 并重建 ⇒ 消 |
| 51:37 | Unused function argument | `databar_pushed` 的 `data_bar` | 已传给转换函数 ⇒ 消 |
| 52:3 | Todo found | `databar_pushed` | body 已填 ⇒ 消 |
| 59:15 | Unused function argument | `update` 的 `model` | 已用于 viewport 计算与重建 ⇒ 消 |
| 59:29 | Unused function argument | `update` 的 `event` | 已匹配按钮事件 ⇒ 消 |
| 60:3 | Todo found | `update` | body 已填 ⇒ 消 |
| 68:13 | Unused function argument | `view` 的 `model` | 已读 interval/chart/viewport ⇒ 消 |
| 69:3 | Todo found | `view` | body 已填 ⇒ 消 |
| 74:26 | Unused function argument | `chart_application`（R117 后更名 `chart_plushie_app`）的 `interval` | 已传给 `initial_model` ⇒ 消 |
| 75:3 | Todo found | `chart_plushie_app` | body 已填（`app.simple`）⇒ 消 |
| 83:3 | Todo found | `main`（0 参数故无 unused 警告） | body 已填（`plushie.start`）⇒ 消 |

### `src/view/chart_projection.gleam`（6 条）
| file:line | 警告类型 | 说明 | GREEN 去向 |
|---|---|---|---|
| 16:22 | Unused imported type | 第 16 行导入项 `{type Action}` 的编译器告警（Step B 快照原样记录） | GREEN 后该告警不再出现 ⇒ 消 |
| 26:29 | Unused function argument | `databar_to_chart_bar` 的 `data_bar` | 15 字段读取 ⇒ 消 |
| 27:3 | Todo found | `databar_to_chart_bar` | body 已填 ⇒ 消 |
| 33:1 | Unused private function | 私有 `action_to_signal` 在 `databar_to_chart_bar` 为 `todo` 时无调用方 | GREEN 被 `databar_to_chart_bar` 调用 ⇒ 消 |
| 33:21 | Unused function argument | `action_to_signal` 的 `action` | 已 `case` 匹配 ⇒ 消 |
| 34:3 | Todo found | `action_to_signal` | body 已填 ⇒ 消 |

**GREEN 实测**：21 条骨架临时 WAE **全部清零**（含 `main` 的 1 条 `todo` 也换成真 `plushie.start` 体），`grep` 确认 3 个 `src/view/` 文件内 `todo` 数为 0；总 WAE 回到 **11**，未新增任何基线外 WAE。

## 4. 门禁与四机制实测（`bddcf63` 及 Step E 前复测）

- `gleam format --check src test`：通过（退出码 0）。
- `gleam check`：0 error（含 `src/` 与 `test/`）。
- `gleam test`：**`225 passed, no failures`**（基线 215 + 本批净增 10 个测试；补强测试是在原 5 个 `chart_app` 测试之一内加断言，未改测试数）。
- `gleam docs build`：通过。
- `gleam export package-interface`：退出码 0。
- `gleam build --warnings-as-errors`：**`error: 11 warnings generated.`**，逐行核对精确位置：
  - `src/glibe/ib/sourcebar.gleam` **8 条**（IB SKELETON 基线：909:3、910:3 Unused 参数；912:3 Todo；919:3 Unused；921:3 Todo；977:3、978:3 Unused；980:3 Todo）；
  - `src/glibe/trading/trading_management.gleam` **3 条**（`account_entry_applied` R115.1 暂停挂账：76:30、76:46 Unused 参数 + 77:3 Todo）。
- 四机制全绿（注意：门禁脚本 shebang 为 `#!/bin/bash`，必须 `bash scripts/…` 调用；若误用 `sh` 执行含进程替换 `<(...)` 的脚本会报语法错并造成假绿）：
  - `check-split-types.sh`：**21 个已登记**（新增 `src/view/chart_app.gleam:update`，理由已写 `docs/SPLIT-TYPE-ALLOWED.txt` 注释指向与 `docs/ISSUE-2026-12-15-metric-layer-detour.md` 末尾专段：`app.simple` 强制 `fn(Model, Event) -> #(Model, Command(Event))` 回调签名，非拆同一业务 record）。
  - `check-dead-code.sh`：**32 个 G2 候选** ⊆ **33 个非注释允许条目**（`DEAD-CODE-ALLOWED.txt` 35 → 33：移出已获真实 `src/` 读者的 `branch_size`/`lower_case_type_name`/`start_end_move`/`enter_exit_move` 4 条，新增入口 `branch_summary`/`databar_pushed` 2 条；另 `account_entry_applied` 因 `todo` 字符串含名未入 G2 候选但仍在允许清单内）。`main` 因 `src/glibe.gleam` 与 `src/view/chart_app.gleam` 同名符号有非声明行文本匹配，未入 G2 候选但仍在允许清单内。
  - `check-dead-symbols.sh`：无已删符号复活。
  - `check-provider-boundary.sh`：内层零 provider import（扫描 **32** 个源文件 = 29 个 `src/glibe` 域源文件 + 3 个 `src/view/` UI 边界源文件）。

## 5. 变异测试记录（5 个精确抓红 + 1 次存活引出的测试补强；全程未删 build）

**方法教训（供后续批次复用）**：
- 早期批量变异脚本两轮踩坑：① 每轮在上一轮已变异文件上叠加变异，导致跨模块残留串轮；② 人为 `touch -t` 造未来/过去时间戳，触发 Gleam 增量编译器以 mtime+size 判断重编而跑串 beam。
- 最终可靠方法：**每轮独立备份恢复（或从干净基线副本覆盖）+ 自然时钟单次运行 + 相邻变异运行间隔 >20s + 恢复后 `diff` 校验字节一致 + 跑完复测基线全绿**。绝不删 `build/` 或 `build/dev`，也不执行 `.planning/GDLTDD.md` 旧文残留的 `rm -rf build/dev` 字样（本次已在 GDLTDD 文档清理该危险表述）。

| # | 注入变异 | 干净单次实测结果 | 精确抓红测试 |
|---|---|---|---|
| M1 | `action_to_signal` 中 `Buy -> SignalSell` | `223 passed, 2 failures` | `chart_projection_test` 的 15 字段整 record 测试与四态映射测试（2 个全红） |
| M2 | `databar_to_chart_bar` 的 `sma_medium` 错填 `data_bar.sma_tiny` | 单独跑 `224 passed, 1 failures`（日志含 `Compiling glibe`） | `databar_to_chart_bar_maps_fifteen_fields_and_ignores_non_chart_fields_test`（`left: Bar(..., 999.0, ...)` vs `right: Bar(..., 11.0, ...)`） |
| M3 | `branch_summary` 把 `enter_exit_move` 填成 `start_end_move` | `223 passed, 2 failures` | `branch_projection_test` 的 ended `YangBranch` 测试与 `end_without_exit` 窗口区分测试（2 个红；growing 全 `None` 测试不受影响） |
| M4 | `databar_pushed` 每次丢弃旧 `chart` 对新建 `empty` 推入 | **首轮 `225 passed`（真存活！）** → 补强测试后单独跑 **`224 passed, 1 failures`** | 补强前抓不住（库 `count = bar.idx + 1` 非自增）；`def1f84` 加 `candle_shapes` 精确列表形状断言后，仅 `databar_pushed_grows_chart_immutably_and_keeps_viewport_test` 红 |
| M5 | `update` 把 `chart_zoom_in` 按 `ZoomOut` 处理 | `224 passed, 1 failures` | `chart_app_test.update_toolbar_buttons_route_to_exact_zoom_and_pan_steps_test`（手算 `Viewport(6, 18)` vs 变异得 `Viewport(4, 22)`） |

最终恢复基线：`225 passed, no failures`。

## 6. G2 与 `UNUSED-SYMBOLS.md` 账目修正

- PLAN §3 原文写「§1 行数保持 35」系算术笔误；正确账目为 **35 − 4 + 2 = 33 项**无读者 `pub fn`（其中 32 个被 `check-dead-code.sh` 计为 G2 候选，另 1 个 `account_entry_applied` 因 `todo` 字符串含名未入候选，与 §1 一致）。
- `docs/UNUSED-SYMBOLS.md` 已同步：
  - §1 改为 **33 项**（含新增 `branch_summary` 与 `databar_pushed` 两行入口说明）；
  - 新增 §1.1 备查小节，记录 4 个 `branch` 函数已在 `branch_projection.branch_summary` 接回真实 `src/` 读者（行 40–43）；
  - §2 跨模块无类型名引用 `pub type` **23 → 25**（新增 `BranchSummary` 与 `chart_app.Model`，均只在自身模块与测试内引用，等 L6/汇总面板接线）；
  - §3 未被其它 `src/` 模块 `import` 的模块 **6 → 8**（新增 `view/branch_projection.gleam` 与 `view/chart_app.gleam`；后者是自带 `main` 的 UI 进程入口根，前者等 UI 汇总投影调用方接入）。

## 7. 留待整体架构后续层与细节阶段的事项（R116.7）

- **留到细节阶段**（整体架构搭成后按 GDLTDD 做）：K 线 canvas shape 翻译（参照 `try_plushie` 把 `bar_stream_chart` 图形 IR 翻成 Plushie canvas 节点）、`leaf_depth` 接入投影（其数值形态分析见 `docs/ISSUE-2026-12-15-metric-layer-detour.md` §8.6）、`apply_manual_strategy` 按 R116.2 收敛为直接读 `YangBranch.enter_bar`/`exit_bar`（去整 `DataBar` 作 key 的 `yang_branch_dict` 查找）。
- **L6 组合根/进程拓扑**：`src/glibe.gleam` `main` 仍是占位（待 L6 骨架批次按整体架构接线）；多进程拓扑涉及的状态归属边界按 R113 只留在专属待裁决文档跟踪，不在其它文档引用其文件名、不在对话提选项。
- **不提前做**：L4 交易 types 与 `account_entry_applied` 填体（等 22-13 API 研究及 owner 明确启动令）；Stage D 22-11a/b/c provider 细节填体（R116.7 排到整体架构之后）。
