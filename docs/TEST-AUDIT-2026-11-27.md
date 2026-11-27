# 测试真实性与覆盖审查（2026-11-27，`clean-up-model`）

> owner 指令：仔细检查 test 是套路还是真实有用，有多少功能没用 unit test，
> 为什么会如此。补充 tests。本文是审查结论，逐条带证据。

## 0. 方法

1. 逐测试文件按"函数体是否含 `assert`/`let assert`/`case…panic`"分类：
   有 → 行为测试；只有 `let _: fn(..) = ..` 类型标注 → 纯形状测试。
2. 交叉 `grep -rw` 统计 100 个 pub fn 在 `test/` 的出现次数，找零覆盖项。
3. 对零覆盖项逐个查 src 调用者：区分"被上层间接覆盖"、"IO 边界不可单测"、"真缺口"。

## 1. 套路 vs 真实（实测）

- 测试总数 **109**（`gleam test` 实测）。
- **行为测试 95**：有 assert 或 case-panic。典型：
  - `test/binance_rest_test.gleam` 用真实 kline payload 解码并断言 OHLCV/timestamp。
  - `test/timeframe_steps_test.gleam:indicator_*` 断言 5 条 SMA / 7 条 BB / KDJ 的数值递推。
  - `test/domain_steps_test.gleam` 断言 leaf/branch/strategy 的诞生与状态转移。
- **纯形状测试 14**（全在 `test/glibe_test.gleam`，函数体只有类型标注 + `Nil`）：
  `pipeline_steps_shape_test`、`databar_processing_shape_test`、`sourcebar_gate_shape_test`、
  `birth_shape_test`、`price_checker_shape_test`、`bars_listed_shape_test`、
  `chain_levels_shape_test`、`identity_shape_test`、`identity_readers_shape_test`、
  `sourcebar_interval_shape_test`、`sourcebar_closed_shape_test`、
  `provider_exit_shape_test`、`ib_composition_shape_test`、`instrument_composition_shape_test`。

### 1.1 对 14 个形状测试的客观评价

- **它们并非无用**：类型标注让编译器钉住 API 签名（GDLTDD 骨架阶段的合法产物），
  改签名会让测试编译失败。`chain_levels_shape_test` 钉住四层读写对 8 个签名，
  这是 R20 归属链的类型级证据。
- **但名字误导且行为不测**：`bars_listed_shape_test` 只标类型，真实行为在
  `bars_listed_reads_head_idx_test`；`sourcebar_closed_shape_test` 同理，真实在
  `sourcebar_closed_grid_test`。留下"shape 测试=已测"的错觉。
- **结论**：14 个形状测试是 GDLTDD 骨架遗留，保留（签名钉子），但**不能当作行为覆盖**。
  真正的行为覆盖要看 95 个带断言的测试。

## 2. 零单测覆盖的 pub fn（12 个）与根因

统计口径：100 个 pub fn，`grep -rw <fn> test/` = 0。

| 函数 | src 调用者 | 判定 | 根因 |
|---|---|---|---|
| `binance.rest.fetch_klines` | 无（模块文档：唯一 IO 边界） | **合理省略** | `////` 明定 "no network in test gate"；纯解析部分 `decode_klines` 有 7 个真实测试 |
| `binance.rest.server_time` | `rest.gleam:284` | **合理省略** | 同上；`decode_server_time` 有真实测试 |
| `indicator.bar_error_text` | **无** | **真缺口** | 公开 codec 函数、零调用零测试；glib 对应 `indicator.gleam:106-116`。无人用但导出，缺行为钉子 |
| `sma.sma_stream` | `kdj.gleam:53`、`sma.series:167` | **间接覆盖** | `timeframe_steps_test` 的 indicator_* 测了整链结果；但 O(1) 递推本身无直接断言 |
| `sma.sma_series` | `indicator.gleam:68-72` | 间接覆盖 | 同上 |
| `bollinger.sigma_stream` | `indicator.gleam:79` | 间接覆盖 | 同上 |
| `bollinger.sigma_add` | `sigma_stream:42` | 间接覆盖 | Welford O(1) 核心，缺直接反演断言 |
| `bollinger.sigma_remove` | `sigma_stream:49` | 间接覆盖 | 同上 |
| `bollinger.write_band` | `indicator.gleam:86` | 间接覆盖 | 7 条 BB 写入，indicator_* 测了结果 |
| `kdj.kdj_stream` | `indicator.gleam:88` | 间接覆盖 | indicator_kdj_* 测了结果 |
| `desk.broker_at` | `desk_ingest.gleam:39` | 间接覆盖 | `whole_chain_by_identity_keys_test` / `desk_ingest_test` 测了诞生链 |
| `broker.instrument_at` | `desk_ingest.gleam:40` | 间接覆盖 | 同上 |

### 2.1 "为什么会如此"——根因

1. **GDLTDD 骨架优先填"有调用者"的函数**：12 个零覆盖项里 10 个是被上层调用的
   内部递推算子/诞生点，测试跟着调用链走（`timeframe_steps`、`domain_steps`），
   没有为每个私有算子单独建 test 文件——间接覆盖够用，但**单测的隔离性不足**。
2. **IO 边界按设计不进测试门**（`fetch_klines`/`server_time`）：owner R33 纯 model，
   网络不可重放，测试只钉纯解码函数——这是正确的边界划分，不是疏忽。
3. **`bar_error_text` 是孤儿**：导出但生产不调用（view 层删除后失去消费者），
   测试自然也没跟过来——VU 清理的残留。
4. **14 个形状测试是骨架期 RED→GREEN 的产物**：当时只为让签名编译通过，
   后续行为测试补齐时没有回头删除或重命名，造成"测了"的错觉。

## 3. 补充计划（Phase 09-04，GDLTDD）

补真实行为测试，针对"关键但缺直接断言"的算子：

- **T1** `bar_error_text` 的输出格式（零覆盖 → 直接测）。
- **T2** `sigma_add` / `sigma_remove` 的 Welford 反演（add 后 remove 回到原状态；
  与朴素方差在固定样本上一致）——这是 O(1) 递推的核心防线。
- **T3** `sma_stream` 的三分支语义（空、未满窗、满窗滑动减去离开值）——
  钉住 O(1) 递推，防止回退到全窗重算。

做法：先写 RED 测试（断言函数输出），确认失败/编译通过后补任何缺失实现，
再 GREEN。IO 边界不补（设计如此）。间接覆盖的函数不逐个补（避免测试膨胀）。

## 4. 实施结果（2026-11-27，Phase 09-04）

- **新增 6 个真实行为测试**：`test/indicator_codec_test.gleam`（1：`bar_error_text` 输出格式）、
  `test/bollinger_stream_test.gleam`（2：Welford add/remove 反演 + 朴素均值一致）、
  `test/sma_stream_test.gleam`（3：`sma_stream` 空/未满/满窗三分支）。
- **RED 过程如实**：`sigma_add_then_remove` 测试初版断言 "remove 后 mean 归零" 失败
  （实测 mean=10.0）——核查确认是测试期望错（Gleam Float 除以 0 得 0，n=0 时 mean 不被消费），
  代码正确；改为断言 n/m2 与"空态加新值重建均值"后 GREEN。这不是改代码掩盖，是改错期望。
- **测试数**：109 → **115 passed**，六门禁 format/check/docs/export/WAE/test 全 0。
- **零覆盖纯函数**：`bar_error_text` 从 0 覆盖变为有直接行为钉子。
- **性能疑问 I1/I2**：补测中发现 `sma_stream` 的 `list.split`/`list.length` 与 O(1) 声称的可能矛盾，
  已按 owner 指令立即登记 `docs/ISSUE-2026-11-27-perf-and-tests.md` I1/I2，核定留后续阶段。
- 新增测试带 `////` 指向 `.planning/BRIEF.md`（R19）；只改 glibe，分支 `clean-up-model` 不变。

## 5. 验收

- `gleam test` 109 → 115 passed，六门禁全 0。
- 新增测试带 `////` 指向 plan（R19）。
- 只改 glibe，分支不变。
