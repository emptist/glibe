# ISSUE — AI 混乱命名系统（2026-11-28，owner 当面指出）

> **性质**：唯一允许列出错误词形的地方（本轮 owner 明令「报告哪些地方…列出错误命名，写明
> 在哪里改成什么」）。修复完成后，`src/`、`test/`、活动文档与 `.planning` 当前树不得再出现
> 下表左列词形；历史只在 `docs/RULINGS.md` 的 owner 逐字引用中保留。

## 0. 判据与保护范围

1. **判据**：名字必须来自已有 type / module / function / field 名词；变量与字段是名词，函数是
   动词；`DataBar` / `SourceBar` / `DataLeaf` / `DataBranch` / `Timeframe` 不得缩写为 `bar` /
   `working` / `b` / `tf`；owner 逐字 `working_databar` 不得缩成 `working`；不得有 AI 自造词。
2. **保护**：冻结 glib 的函数名（`single_bar_test`、`bar_error_text`、`ordered`、`float_max`、
   `manual_signal`、`bars_listed`、`working_databar_archived`、`next_yang_branch` 等）是 owner
   语汇，**函数名不改**；Welford 内部记数 `n` / `mean` / `m2`、布尔标志 `recognised_yang` /
   `exited_yang`、glib 同源的 `name` / `value` 等不构成系统混乱，本轮不动。
3. **依据**：owner 2026-11-28 逐字（本轮对话）*"不得用 working 去改 working_databar…不得用
   bar 去改 sourcebar or databar"*、*"所有的命名基于 type 名 module 名 function 名"*；
   R42（抄 glib + owner 修正）；R49（不用 `new`/`create`/`make`）；R83（单向流，禁止 `re-`
   类说法）；glib 冻结源码为名字基准。

---

## 1. `Timeframe` 的 `working_databar` 被改名 / 被缩写

| 位置 | 错误命名 | 改成 | 理由 |
|---|---|---|---|
| `src/glibe/timeframe.gleam:193,195` | `new_bar` | `working_databar` | AI 自造名；它正是刚出生、将被写入同名字段的那根 DataBar |
| `src/glibe/timeframe.gleam:237,275,297,428,507` | `Some(working)` | `Some(working_databar)` | `working` 是动名词且不是 owner 名词；值就是 `working_databar` |
| `src/glibe/timeframe.gleam:324,364` | `bar` | `working_databar` | 被写回 `working_databar` 字段的 DataBar |
| `src/glibe/timeframe.gleam:553` | `Some(bar)` | `Some(working_databar)` | 归档动作唯一读取的就是 `working_databar` 字段 |
| `src/glibe/sma.gleam:127,162`（及函数体） | 参数 `working` | `working_databar` | 纯计算层也传这一根；owner 裁定不得缩写（glib 名不敌 owner 修正） |
| `src/glibe/kdj.gleam:30,73,108` | 参数 `working` | `working_databar` | 同上 |
| `src/glibe/bollinger.gleam:34` | 参数 `working` | `working_databar` | 同上 |
| `test/fixture.gleam:49,54` | 参数 `working` | `working_databar` | 直接对应 `working_databar` 字段 |
| `test/glibe_test.gleam:1075-1077,1089-1093` | `working` | `working_databar` | 同上 |
| `test/domain_steps_test.gleam:82,164,188,312,372` | 参数 / 局部 `working` | `working_databar` | 同上 |
| `test/timeframe_steps_test.gleam:99,103,123,136,145,160,175,205,226,249,271,287,307` | `working` | `working_databar` | 同上 |
| `test/sma_stream_test.gleam` 与其余测试中的 `working` | `working` | `working_databar` | 同上 |

## 2. `DataBar` / `SourceBar` 被缩成 `bar` / `bars`

| 位置 | 错误命名 | 改成 | 理由 |
|---|---|---|---|
| `src/glibe/indicator.gleam:104-111` | 参数 `bar` | `databar` | 冻结 glib `indicator.single_bar_test(databar:)` 原名；AI 改短 |
| `src/glibe/sma.gleam:65,70-74,82,86-90` | 参数 `bar` | `databar` | 冻结 glib `sma_of(databar:)` / `set_sma_of(databar:)` |
| `src/glibe/bollinger.gleam:105,110` | 参数 `bar` | `databar` | 该函数读写的类型是 `DataBar` |
| `src/glibe/ib/sourcebar.gleam:171-182` | `Some(bar)` | `Some(growing_target_sourcebar)` | 它是 `Timeframe.growing_target_sourcebar` 的值，不是随便一根 bar |
| `src/glibe/desk_ingest.gleam:54-60` | `bar` | `databar` | 从 `databar_dict` 中取出的已归档 DataBar |
| `test/glibe_test.gleam:115,155,441,477-479,959,1090` | `listed_bar` / `ma_bar` / `bar` | `listed_databar` / `ma_databar` / `databar` | 测试里的构造器与值也是领域名词 |
| `test/glibe_test.gleam:226-231,293-302` | `bar`（SourceBar） | `sourcebar` | 类型决定名词 |
| `test/desk_ingest_test.gleam:19,29-46` | helper `bar` | `sourcebar` | 构造的是 `SourceBar` |
| `test/binance_rest_test.gleam:24-36,99-115,134-135` | `bars` / `bar` | `sourcebars` / `sourcebar` | 解码产物是 `List(SourceBar)` |
| `test/branch_test.gleam:24`、`test/leaf_test.gleam:23`、`test/move_test.gleam:23`、`test/domain_steps_test.gleam:44`、`test/timeframe_steps_test.gleam:55` | helper `bar_at` | `databar_at` | 构造器产出 `DataBar` |
| `test/sma_test.gleam:34`、`test/sma_stream_test.gleam:13` | `bar_with_series` / `bar` | `databar_with_sma_series` / `databar` | 同上 |
| `test/move_test.gleam:75` 测试名 | `single_bar` | `single_databar` | 测试名也是接口，不得用禁词 |
| `test/desk_ingest_test.gleam:32,60` 测试名 | `returns_bar` / `unqualified_bar` | `returns_databar` / `unqualified_sourcebar` | 按类型区分 |
| `test/binance_rest_test.gleam:23,32,49` 测试名 | `bars` / `bar` | `sourcebars` / `sourcebar` | 同上 |

## 3. AI 自造词替代了已有 field / owner 名词

| 位置 | 错误命名 | 改成 | 理由 |
|---|---|---|---|
| `src/glibe/kdj.gleam:107,83` | `rescan_window` | `batch_window` | 恢复冻结 glib 函数名；同时去掉 R83 禁止的 `re-` 词形；`rsv_extrema` 注释里的 `rescan` 改为正面陈述 |
| `src/glibe/kdj.gleam:75,110` | 参数 `w` | `kdj_window_size` | AI 引入的裸参数名；field 已有全名 |
| `src/glibe/kdj.gleam:34,77,85-96` | `h_idx` / `l_idx` / `prev_h` / `prev_h_idx` / `prev_l` / `prev_l_idx` | `kdj_h_idx` / `kdj_l_idx` / `kdj_h` / `kdj_h_idx` / `kdj_l` / `kdj_l_idx` | 都是 `DataBar` 的 KDJ 缓存字段，field 名已存在 |
| `src/glibe/kdj.gleam:41,45-46` | `prev_k` / `prev_d` | `kdj_k` / `kdj_d` | 取值来自 head DataBar 的 `k` / `d` 字段 |
| `src/glibe/kdj.gleam:81` | `leaving_idx` | `leaving_databar_idx` | 名字要说清 idx 属于谁 |
| `src/glibe/bollinger.gleam:36` | `size` | `window_size` | 参数是窗口大小，不是任意尺寸 |
| `src/glibe/bollinger.gleam:38-49` | `n` / `mean` / `m2` / `leaving` | `sigma_n` / `sigma_mean` / `sigma_m2` / `leaving_databar_close` | `sigma_*` 是 DataBar 字段名；`leaving` 是从离窗 DataBar 读出的 close |
| `src/glibe/timeframe.gleam:341,350,357,407,433` | `exit_size` | `branch_exit_leaf_size` | `IntervalSettings` 的字段名已存在；AI 缩短 |
| `src/glibe/timeframe.gleam:304,306,312,314,436,437` | `yin_settled` / `yang_settled` / `yin_grow` / `yang_grow` / `yin_prev` / `yang_prev` | `yin_leaf_settled` / `yang_leaf_settled` / `growing_yin_leaf` / `growing_yang_leaf` | 与 `Timeframe` 字段逐字一致 |
| `src/glibe/timeframe.gleam:441-471,498` | `riding` | `growing_yin_leaf` / `growing_yang_leaf` / `data_leaf` | 分词作名词；值是 DataLeaf |
| `src/glibe/timeframe.gleam:451-474` | `yang_next` / `yin_next` | `growing_yang_branch` / `growing_yin_branch` | 值是写回同名字段的 DataBranch |
| `src/glibe/timeframe.gleam:478,482` | `closed` | `exited_branch` | 值是刚退出的 DataBranch |
| `src/glibe/timeframe.gleam:521,527` | `mark` | `signal` | 值是写在 DataBar 上的 `Signal` |
| `src/glibe/desk_ingest.gleam:33,39-41,55-60` | `desk_value` / `broker_value` / `instrument_value` / `timeframe_value` / `new_instrument` / `new_broker` / `new_desk` | `desk` / `broker` / `instrument` / `timeframe` / `instrument` / `broker` / `desk` | `_value` 与 `new_` 都是 AI 造的替身（R49）；类型就是名字 |
| `src/glibe/instrument.gleam:109-120,200` | `key` / `arriving` / `closed` / `growing` / `updated` | `interval` / `ib_sourcebar` / `closed_sourcebar` / `growing_target_sourcebar` / `timeframe` | `key` 的值是 `Interval`；`arriving` 的值是 `IbSourceBar` |
| `src/glibe/ib/sourcebar.gleam:155-313` | 参数 `arriving` / `make` | `ib_sourcebar` / `make_sourcebar` | 值分别是 `IbSourceBar` 与 `SourceBar` 构造器 |
| `src/glibe/config.gleam:192-203` | `i` | `indicator_settings` | 值是 `IndicatorSettings`，一个字母不是名词 |
| `src/glibe/config.gleam:236,260` | `each` | `interval` | 值是闭合类型 `Interval` |
| `src/glibe/config.gleam:259-265` | `missing` | `missing_intervals` | 值是 `List(Interval)` |
| `src/glibe/move.gleam:79-87` | `from_bar` / `to_bar` / `from_ma` / `to_ma` | `from_databar` / `to_databar` / `from_sma_tiny` / `to_sma_tiny` | `bar` 是 DataBar 缩写；`ma` 是 `sma_tiny` 的旧缩写 |
| `src/glibe/sma.gleam:127,134,162,171-173`、`src/glibe/kdj.gleam:41-58,115-124`、`src/glibe/leaf.gleam:187-191`、`src/glibe/desk_ingest.gleam:45,51`、各测试中的 `b` / `tf` / `s` / `m` / `yin` / `yang` / `prev` / `last` | 见各文件 | `databar` / `timeframe` / `settings` / `move` / `yin_leaf` / `yang_leaf` / `databar` / `databar` | 按值的 type 取名；消除一套并行的缩写词表 |

## 4. 文档中的同源漂移

| 位置 | 错误命名 | 改成 |
|---|---|---|
| `DEVELOPER_GUIDE.md:142` | `working.idx` | `working_databar.idx` |
| `docs/DICT-REFACTOR-ANALYSIS-2026-11-28.md:60,62-65,80,100` | `working.idx` / settled head / `bar` | `working_databar.idx` / `databar_dict` 中按 idx 读取 / `databar` |
| `.planning/phases/10-dict-model/10-00-PLAN.md:19,21,28,46` | `working.idx` / `Some(bar)` / 离场 bar | `working_databar.idx` / `Some(databar)` / 离场 `databar` |
| `.planning/phases/10-dict-model/10-01-S1-test-audit.md:13-15,31` | `working.idx` / settled / last_bar | `working_databar.idx` / `databar_dict` / `databar` |
| `README.md:170` 附近、`docs/HANDOFF.md` 中残留 | `desk_ingest.ingest` | `desk_ingest.feed`（函数名按代码事实） |

## 5. 明确不改（避免反向引入新混乱）

- 冻结 glib 函数名：`single_bar_test` / `bar_error_text` / `ordered` / `float_max` /
  `manual_signal` / `bars_listed` / `working_databar_archived` / `next_yin_branch` /
  `next_yang_branch` / `batch_window` / `sma_of` / `size_of`。
- Welford 私有记数 `n` / `mean` / `m2`（glib 同源、类型单一、无歧义）。
- `settings`（`Settings` / `IntervalSettings` 的名词）、`name`（`SmaSeries` 的名字）。
- `docs/RULINGS.md` 全部历史原文（owner 逐字档案，不编辑）。
