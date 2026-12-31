# 22-14 SUMMARY — SourceBar 完结按 provider API 落地 + `sourcebar_gate` 修复 + IB 合成边界修正

> 依据：R115.2、方法文档 `22-SOURCEBAR-CLOSED-METHOD.md`、计划 `22-14-PLAN.md`（五通道官方 API 完结事实卡全文在 PLAN §1）、总纲任务 22-14（M，拆 2 子批各 ≤5 文件）。
> 完成时间：2027-01-01。分支 `some-list-to-dict`，全部 commit 已普通 FF push 至 `origin`。

## 1. 五通道完结事实卡结论落点（系统时钟比较 = 0 处使用）

| 通道 | 官方/owner 依据 | 完结判据类别 | 落地结果 |
|---|---|---|---|
| ① Binance Spot WS Kline | 官方 `k.x` `"Is this kline closed?"`，形成期每 1000/2000ms 推快照（URL 见 PLAN §1 卡①） | ① 源自带标识 `k.x` → `closed: Some(Bool)` | `sourcebar_gate` 拒绝 `Some(False)`（`SourceBarRejectionNotClosed`），把 frozen glib `live.gleam`「provider drops every kline the exchange has not closed」的丢弃职责落到门内（glibc 无独立 live feed 层） |
| ② Binance Spot REST `/api/v3/klines` | 官方 `[0] Open time`/`[6] Close time`（末毫秒，`open+span−1ms`）+ `GET /api/v3/time` `serverTime`（URL 见 PLAN §1 卡②） | ① 官方收盘时间 + 交易所时钟（非系统时钟） | 既有 `history.decode_klines` 在 provider 边界已过滤未完结根并由 `to_sourcebar` 标 `Some(True)`，符合 gate 契约；`close_time <= exchange_now` 的至多 1ms 边界精度已如实记录，未改已测过滤器 |
| ③ IB `reqRealTimeBars`（5s 原生 + 合成） | 官方 5s 页（URL 见 PLAN §1 卡③）：每 5 秒交付一根已走完 5s bar，`time` = bar start；无 `closed` 字段 | ② 交付契约 + 周期桶边界合成（`accumulate` 下一桶首根到达即上一桶完结） | ① 修 `accumulate` **边界丢根**：由 `#(Some(g), None)` 改为 `#(Some(g), Some(first_ib_sourcebar(arriving, target)))` —— 上一桶发出且边界到达根成为下一桶 `growing`（下一桶不再丢首 5s 的 open/high/low/volume）；② 修 `interval.sourcebar_closed` 对 `Day/Week/Month` 的裸 `True` 假完结为真 UTC 网格（日 00:00 UTC、周一 00:00 UTC、公历每月 1 日 00:00 UTC，Hinnant `civil_from_days` 纯整数精确处理闰年 2 月）；③ R29 市场会话/DST/交易所本地日周月界仍如实登记为延期 `tzif` 债务，未假装解决 |
| ④ IB `reqHistoricalData`（`keepUpToDate`） | 官方历史栏页（URL 见 PLAN §1 卡④）：`False` 批量由 `historicalDataEnd` 收尾；`True` 的 `historicalDataUpdate` 推 `"most recent partial five-second bar"` 未完结更新 | ② 协议完结标记与回调种类边界 | 因 IB `to_sourcebar` 按 owner 原话填 `closed: None` 而 gate 接纳 `None`，已在 `ib/sourcebar.gleam` 模块 `////` 明写 **22-11c 接线硬契约**：`keepUpToDate=False` 批量或合成完结根才可转标准根入内管；**`historicalDataUpdate` partial 生长快照不得直喂 `ingest_sourcebar`**（须先在 provider 侧合成/累计至完结） |
| ⑤ ETF 离线回放（`sourcebar_export`） | R89 与模块内 ETF 逐根保真记录；`sourcebar_list` 只收已过 gate 的根 | ② 录制源已完结（继承录制时 gate 判定，`closed` 原值 round-trip） | 零代码改动，回放规则自洽（`Some(True)` / 合成 `None` 与 gate 一致） |

**R115.2 第 ③ 类（系统时钟与 bar 时间比较）**：五条通道分别在 ①/② 找到源标识、交易所时钟或合成/协议边界 ⇒ **未新增任何系统时钟比较函数、未加任何 timer/poll/actor**（守 R33），测试零真实时钟读取。`None` 判据由 owner 2026-11-30 原话与 R93 §2.3.1 三态表钉死：`None` = 源无标志（不是未完结）⇒ gate 接纳 `None` 与 `Some(True)`，仅拒 `Some(False)`。

## 2. Commit 链与 RED/GREEN 实测（GDLTDD / R19 严格顺序）

### 子批 22-14a（Gate 拒 `Some(False)`，每 commit ≤2 文件）
- Step B `1429bd7`：`api/sourcebar.gleam` 加 `SourceBarRejectionNotClosed` 构造子（R21 前缀，已查 `DELETED-SYMBOLS.txt` 无同名记录）+ `test/desk_ingest_test.gleam` 唯一一处 `case rejection` 机械补臂 ⇒ **199 passed**，WAE 13，零新骨架 `todo`/WAE。
- Step C `e28a0d0`（**纯 `test/`** 1 文件，4 个新测试）：实测 **`201 passed, 2 failures`**，两条失败全是真实行为断言不符（非 `todo`）：
  - `sourcebar_gate_rejects_explicitly_unclosed_some_false_test`：OHLCV 合法 `Some(False)`（`sourcebar.validate` 断言先过）被 gate 返回 `Ok(SourceBarOneMinute(..., Some(False)))`，期望 `Error(SourceBarRejectionNotClosed)`；
  - `ingest_sourcebar_blocks_binance_ws_forming_kline_end_to_end_test`：真实 `BinanceRealtimeKlineOneMinute(is_closed: False)` 经 `realtime_kline_to_sourcebar` + `ingest_sourcebar` 端到端漏进内管，日志实测该未完结根落进 `databar_dict` 第 2 项（`idx=1, close=109.0`）、cons 进 `sourcebar_list` 并参与生成了叶子与 `YangBranch`（`Buy`）—— 铁证复现漏根危害。
- Step D GREEN `3939a9e`（**纯 `src/`** 2 文件：`timeframe.gleam`、`api/sourcebar.gleam`）：填 `case sourcebar.closed { Some(False) -> Error(SourceBarRejectionNotClosed); Some(True) | None -> sourcebar.validate(sourcebar) }`；`SourceBar.closed` 从 0 读者变为 gate 直接读取；`sourcebar_gate` `///` 与 `////` 改为与 body 一致的正面陈述（顺带修正 `///` 残留「gate 写 `sourcebar_list`」的旧 R95 前错位叙述）；`///` 中重复的 `closed` 引文段去重。实测 **`203 passed, no failures`**，WAE **13**。
- 变异测试：临时把 `Some(False)` 臂改回放行 `sourcebar.validate` ⇒ **201 passed, 2 failures**（精确打红上述 2 个测试）⇒ 恢复并 `sleep 1.2 && touch` 跨秒刷新后复跑 **203 passed**。

### 子批 22-14b（IB `accumulate` 边界不丢 + `sourcebar_closed` 日/周/月真网格，每 commit ≤2 文件）
- PLAN commit `65af3e3`（文档先行）；签名零变更（`accumulate` 与 `sourcebar_closed` 签名原样），按 GDLTDD 直接 Step C RED。
- Step C1 `a5771bf`（**纯 `test/`** 1 文件，只追加 3 个新测试不改旧测试）：实测 **`203 passed, 3 failures`**（旧 203 个测试全绿，3 个新测试精确红在）：
  1. `accumulate_one_minute_twelve_bars_keeps_boundary_root_test`：前 12 根 `:00`..`:55` 合成的 `closed` OHLCV 期望先通过（`open 100/high 112/low 99/close 111.5/volume 186/wap 111.0`），红在 `next_growing` 实际 `None` vs 期望 `Some(IbSourceBarOneMinute(time ts0+60, open 200.0, ..., volume 50))`（铁证：边界 5s 根被丢）；末尾还验证合成根经 `to_sourcebar`（`closed: None`）能过新 gate。
  2. `accumulate_day_does_not_close_on_every_five_second_bar_test`：`IntervalOneDay` 在 `+5s` 到达时实际发出 `Some(IbSourceBarOneDay(...))`，期望 `closed == None`（铁证：裸 `True` 每根 5s 完结一天）。
  3. `sourcebar_closed_day_week_month_utc_grid_test`：日/周/月非网格时刻（01:00 UTC 等）被裸 `True` 判 `True` 而红；测试 epoch 全部由 `date -u` 实算（含周一 2017-06-19 = `1_497_830_400`、2016 闰年 2-29 = `1_456_704_000` 与 3-01 = `1_456_790_400`）。
- 按 R19「确认红 → 删掉/替换被取代的旧测试」独立 Step C2 `0bec4dc`（**纯 `test/`** 1 文件）：替换 `the_period_closes_on_its_boundary_test` 与 `the_one_minute_period_closes_on_the_minute_test` 中固化丢根缺陷的 `assert growing == None` 为正确的边界根 `Some(...)` 期望值 ⇒ 复跑 **`201 passed, 5 failures`**（2 个替换旧测试 + 3 个新测试全部红在同一根因上），四机制绿。
- Step D GREEN `107163a`（**纯 `src/`** 2 文件：`interval.gleam`、`ib/sourcebar.gleam`）：
  - `accumulate` 边界返回 `#(Some(g), Some(first_ib_sourcebar(arriving, target)))`；
  - `sourcebar_closed` 9 臂全为真 UTC 网格（`OneDay` `% 86_400`；`OneWeek` `{ seconds + 259_200 } % 604_800`；`OneMonth` 私有纯整数 `is_first_day_of_month_utc(seconds)`，Hinnant `civil_from_days` 分解取 `day == 1`）；`///` 与 `////` 明写 UTC 网格与 R29 市场日历边界；`ib/sourcebar.gleam` 模块 `////` 写入卡④历史 `historicalDataUpdate` partial 边界契约。
  - 实测 **`206 passed, no failures`**；六门禁其余全 0；四机制全绿；WAE **13**（零新增 warning）。
- 变异测试 2 个（恢复均 `sleep 1.2 && touch` 跨秒刷新）：
  1. `accumulate` `True` 臂改回 `None` ⇒ **203 passed, 3 failures**：精确打红 2 个 R19 更新测试 + 12 根合成测试。
  2. `IntervalOneMonth` 臂改回 `True` ⇒ **205 passed, 1 failures**：精确打红 `sourcebar_closed_day_week_month_utc_grid_test`。
  恢复后完整 `gleam test` 复验 **206 passed, no failures**。

## 3. owner 批注与欠账交接

- **`sourcebar_gate` owner 批注**：`<**human: this function isnot fixed yet**>` 按方法文档 §3.4 与总纲 §6 **原字保留在 `src/glibe/timeframe.gleam`（第 7 处 `<**human:` 批注计数未减）**；代码侧修复证据已齐（body 与 `///` 一致、`closed` 有真实生产读者、Binance WS 端到端 RED→GREEN、IB `None` 合成根顺畅通过），待 owner 复核确认后再移除批注文字。
- **交 22-11c 的 IB 接线约束**：`ib/sourcebar.gleam` `////` 已写死 `historicalDataUpdate` partial 快照不得直接进 `ingest_sourcebar`；22-11c 填 IB 历史下载 SKELETON 时按此契约接线并配测试。
- **R93 §2.3.1 `growing_target_sourcebar` 字段**：保留未删；其「同周期 `Some(False)` 快照在 Timeframe 内合并」的配对设计属未来推快照型 provider 接线时的独立课题（R95 已定 `sourcebar_gate` 为无 `Timeframe` 参数的无状态门，本批未越权在 gate 里发明状态）。
- **当前状态**：`206 passed, no failures`；WAE = **13**（IB 基线 8 + `price_filter` 2 待 22-10 清 + R115.1 挂账 `trading_management` 3）；四机制绿；owner `<**human:` 批注 **7 处**原字完好。
