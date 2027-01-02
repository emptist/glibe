# 未使用函数与类型索引（top-down 整理期：只登记，暂不删除）

> 权威依据：owner 2027-01-01 11:31 第 3 条原话（R116.3，`docs/RULINGS.md`）：
> 「top->down 整理过程中发现没有用到的函数、类型等，暂时不删除，但是专门文档记录，方便以后再作保留或清理的索引」
>
> 配合 R105（判据① 是否 owner 概念 ≠ 判据② 当前读者是否存在；「没人用」≠「垃圾」）执行。
>
> **本档与既有机制的关系**：
> - 本档是**供 owner 与后续整体架构复核的可读总索引**，汇总函数与类型两个维度，并写明保留/未来接线理由。
> - `scripts/check-dead-code.sh` 与 `docs/DEAD-CODE-ALLOWED.txt` 继续作 G2 门禁（防新孤儿悄悄混入），其条目按 owner 本条规则**保留不删**。
> - 真正删除或移入 `deprecated/` 任何条目，须等整体架构搭好、进入 GDLTDD 细节/清理阶段并有明确裁定，同步登记 `docs/DELETED-SYMBOLS.txt` 并跑 `check-dead-symbols.sh`；**整理期 AI 不自行清理本档所列项**。
> - 行号为建档时实测（由 grep 现场生成）；后续若行号漂移以符号名为准重查。

## 一、在 `src/` 内无非注释跨函数读者的 `pub fn`（35 项；22-18 GREEN 后）

口径：`scripts/check-dead-code.sh`（以 `bash` 执行）当前列出 **34** 个 G2 候选；另有 `account_entry_applied` 因 `todo as` 字符串含同名文本而未被脚本 `-w` 计为候选，但它同样无真实调用方且在 `DEAD-CODE-ALLOWED.txt` 中登记，一并列入本索引，合计 **35** 项（恰等于 allowlist 非注释 **35** = 34 G2 + `account_entry_applied`）。22-18 GREEN（`19b2b5f`）退役 `desk_ingest` 模块：`ingest_sourcebar` 删除出列；原 `desk_ingest` 是 `sourcebar_gate`、`sourcebar_ingested`、`instrument.timeframe_at` 在 `src/` 的唯一调用方，其退出后这三者成为待 L6 worker 泵接线的入口/helper，按 R116.3 如实补入，**未伪造自调**；`merge_timeframe` 由 `src/glibe.gleam` 内 `desk_loop` 真实调用不入 G2。

| 符号 | 位置 | 分类 | 保留 / 未来读者说明 |
|---|---|---|---|
| `main` | `src/glibe.gleam:83` | 入口（组合根） | 程序入口；根 `Desk` 在本函数内作局部循环状态持有（R120.1）；由 `gleam run` 启动，库内不自调 |
| `sourcebar_gate` | `src/glibe/timeframe.gleam:282` | 入口（SourceBar 门） | R95/R115.2 无状态门函数，留 `timeframe.gleam`（R50）。22-18 退役 `desk_ingest` 后暂无 `src/` 调用方，实时主路径由 L6 Timeframe worker 先过门再调 `sourcebar_ingested`；按入口类登记 allowlist，不伪造自调 |
| `sourcebar_ingested` | `src/glibe/timeframe.gleam:391` | 入口（Timeframe 层单根外管） | R119/R120 指定的单根 bar `Timeframe` 层主入口；22-18 退役 `desk_ingest` 后待 L6 Timeframe worker 泵接线调用（view 触发已内聚于 `working_databar_archived` 的 `emit`），登记 allowlist |
| `timeframe_at` | `src/glibe/instrument.gleam:94` | Holder 槽位读写对（R64 出生读） | `Instrument.timeframes` 的 R64 读时补空槽 helper（对标 `broker.instrument_at`，后者被 `merge_timeframe` 调用）；22-18 前唯一 `src/` 调用方是 `desk_ingest`，退役后按 R116.3 保留至 Timeframe worker 槽位初始化接线 |
| `export` | `src/glibe/sourcebar_export.gleam:97` | 入口（出口） | ETF 导出边界入口（R89），外部调用 |
| `read` | `src/glibe/sourcebar_export.gleam:128` | 入口（出口回放） | ETF 回放读入边界入口（回放数据源），外部调用 |
| `fetch_historical_bars` | `src/glibe/ib/sourcebar.gleam:908` | 入口 / IB 骨架 | IB 历史数据接口（IB SKELETON，对应基线 WAE；22-11c 或整体架构后接线） |
| `subscribe_realtime_bars` | `src/glibe/ib/sourcebar.gleam:976` | 入口 / IB 骨架 | IB 实时 5s bar 订阅接口（IB SKELETON，对应基线 WAE） |
| `leaf_depth` | `src/glibe/leaf.gleam:118` | 领域度量读者（R105） | glib src/ 亦无生产读者（仅 census 旧注释）；Plushie View/统计投影为潜在读者，数值形态分析见 `docs/ISSUE-2026-12-15-metric-layer-detour.md` §8.6 |
| `recognised_start_idx` | `src/glibe/branch.gleam:232` | 领域 helper 读者 | 曾供 apply_manual_strategy 早期版本使用；现 apply_manual_strategy 未调它（已核），留作候选索引待整体架构后定去留 |
| `account_id_to_string` | `src/glibe/id.gleam:74` | 身份编解码 | string 与 AccountId 互转（R90 对）；provider 账户接口/序列化接线时接回 |
| `string_to_account_id` | `src/glibe/id.gleam:59` | 身份编解码 | 同上，方向 string -> AccountId |
| `broker_id_to_string` | `src/glibe/id.gleam:68` | 身份编解码 | BrokerId 序列化；外部接线时接回 |
| `string_to_broker_id` | `src/glibe/id.gleam:52` | 身份编解码 | BrokerId 解析；外部接线时接回 |
| `string_to_symbol` | `src/glibe/api/symbol.gleam:39` | 身份编解码 | Symbol 解析；外部入口/编解码接线时接回 |
| `from_string` | `src/glibe/action.gleam:70` | Action 文本解析 | action 模块闭集解析；持久化/配置/外部接口读取时接回 |
| `bar_error_text` | `src/glibe/indicator.gleam:79` | 错误文案 | BarError 文本投影；错误日志/展示投影接线时接回 |
| `describe_error` | `src/glibe/binance/history.gleam:457` | Binance 错误文案 | FetchError 文本描述；provider 接线日志处接回 |
| `kline_limit` | `src/glibe/binance/history.gleam:152` | Binance 参数校验 | REST klines limit 参数包装校验；fetch_klines 请求构造接线时接回 |
| `get_binance_account` | `src/glibe/broker.gleam:107` | Holder 读写对 | 按 R85 Account 挂 Broker；Binance 账户读写路径接线时调用 |
| `put_binance_account` | `src/glibe/broker.gleam:119` | Holder 读写对 | 同上（写回） |
| `get_ib_account` | `src/glibe/broker.gleam:132` | Holder 读写对 | IB 账户读；IB 账户路径接线时调用（保留不删） |
| `put_ib_account` | `src/glibe/broker.gleam:143` | Holder 读写对 | IB 账户写回；IB 账户路径接线时调用（保留不删） |
| `get_instrument` | `src/glibe/broker.gleam:73` | Holder 读 | broker 层 Instrument 读取对；部分调用点现走 instrument_at，保留作同层读接口待核 |
| `accumulate` | `src/glibe/ib/sourcebar.gleam:536` | IB 拼装边界 | IB 5s 合成大周期纯函数（22-14 已修边界丢根）；未来 IB 源侧组合/接线处调用（禁进内层 instrument） |
| `ib_download_limits` | `src/glibe/ib/sourcebar.gleam:855` | IB 参数表 | IB 历史下载 pacing 限制表；fetch_historical_bars 实现时内部或外部引用 |
| `request_bar_size_wire` | `src/glibe/ib/sourcebar.gleam:918` | IB wire 编码 | IB barSize 字符串 wire 值；fetch/subscribe 实现时接回 |
| `ib_realtime_what_to_show_wire` | `src/glibe/ib/sourcebar.gleam:942` | IB wire 编码 | IB whatToShow wire 值；subscribe 实现时接回 |
| `fetch_klines` | `src/glibe/binance/history.gleam:429` | Binance REST 入口 | Binance 历史 K 线拉取入口（HTTP provider 边界），外部接线时调用 |
| `realtime_kline_to_sourcebar` | `src/glibe/binance/kline.gleam:562` | Binance WS 转换 | BinanceRealtimeKline -> 标准 SourceBar；WS 事件接线时调用 |
| `binance_stream_update_interval_ms` | `src/glibe/binance/realtime.gleam:62` | Binance WS 参数 | 流推送间隔参数查询；realtime 流接线时调用 |
| `check` | `src/glibe/trading/price_filter.gleam:91` | 手动把关纯函数 | 22-10 已填体；R115.1 下手下单路径（22-13 研究后）接入调用 |
| `account_entry_applied` | `src/glibe/trading/trading_management.gleam:76` | 暂停填体骨架 | R115.1 暂停填体（3 条 WAE 挂账）；22-13 Binance API 研究裁定其去留/替换；因 todo 字符串含名暂未被 G2 脚本计为候选 |
| `branch_summary` | `src/view/branch_projection.gleam:38` | 入口（UI-B 分支投影） | 22-15 新建投影入口，把 4 个 `branch` 度量打包成 `BranchSummary`；供未来 UI 详情面板/报告层调用，按入口类登记在 `DEAD-CODE-ALLOWED.txt` 与 `DEBT-REGISTER.md` §1 |
| `databar_feed_event` | `src/view/chart_app.gleam:265` | 入口（UI-C 实时喂入事件构造器） | 22-16 新建：把新归档 `DataBar` 编码成私有 tag 的 `Stream(StreamEvent)` ETF 事件，供外部数据泵调 `plushie.dispatch_event(instance, databar_feed_event(bar))`；按入口类登记在 `DEAD-CODE-ALLOWED.txt` 与 `DEBT-REGISTER.md` §1 |

### 1.1 备查：已接回真实 `src/` 生产读者的原无读者函数（5 项，不再占 G2 与 allowlist）

以下前 4 个 `branch.gleam` 函数原列 §1 欠账，22-15 GREEN（commit `bddcf63`）起被 `src/view/branch_projection.gleam` 的 `branch_summary` body 真实调用；第 5 个 `databar_pushed` 在 22-16 GREEN（commit `ee06de4`）起被同模块 `chart_app.update` 的 `Stream` 分支真实调用。它们均已从 `docs/DEAD-CODE-ALLOWED.txt` 移除并退出 G2 候选。备查留此以便索引追溯（它们本身不再是欠账，不需删除）：

| 符号 | 位置（当前实测） | 真实 `src/` 读者位置 |
|---|---|---|
| `lower_case_type_name` | `src/glibe/branch.gleam:161`（已按 R116.5 返回 `"yin_branch"`/`"yang_branch"`） | `src/view/branch_projection.gleam:40`（`branch_summary` 字段 `type_name`） |
| `branch_size` | `src/glibe/branch.gleam:134` | `src/view/branch_projection.gleam:41`（`branch_summary` 字段 `branch_size`） |
| `start_end_move` | `src/glibe/branch.gleam:185` | `src/view/branch_projection.gleam:42`（`branch_summary` 字段 `start_end_move`） |
| `enter_exit_move` | `src/glibe/branch.gleam:205` | `src/view/branch_projection.gleam:43`（`branch_summary` 字段 `enter_exit_move`） |
| `databar_pushed` | `src/view/chart_app.gleam:135`（含连续 `idx == len` 守护） | `src/view/chart_app.gleam:216`（`chart_app.update` 的 `Stream` 分支调 `databar_pushed(model, data_bar)`） |

## 二、在其它 `src/` 模块中无跨模块类型名引用的 `pub type`（25 项）

口径：类型名在该定义文件之外的 `src/**/*.gleam` 非注释行出现次数为 0（`grep -w` 实测）。
**注意**：这类 type 大多被同文件其它 type 字段、函数签名或 `pub` 构造函数使用，**不是死类型**；列入本索引是为了整体架构盘点时统一审视「归属是否正确、`pub` 可见性是否必要、是否正等待外部接线读者」。

| 类型名 | 位置 | 分类 | 现状说明 |
|---|---|---|---|
| `KdjHelper` | `src/glibe/kdj.gleam:42` | 模块内中间状态 helper | 仅 kdj 模块内部与测试使用（R103 helper record）；跨模块 src 引用 0 属正常内聚 |
| `KdjWindow` | `src/glibe/kdj.gleam:49` | 模块内重扫参数 helper | 仅 kdj 模块内部使用（R107 收 dict/start/end 的 record）；正常内聚 |
| `SigmaState` | `src/glibe/bollinger.gleam:56` | 模块内布林带中间状态 | 仅 bollinger 模块内部使用；正常内聚 |
| `TimeframeSlotUpdate` | `src/desk_runtime.gleam:35` | 组合根 `main` 合并消息 record | R120.2/R120.3（22-19 迁至 `desk_runtime`）：worker/L6 完成后发给 `main` 的具名消息（4 字段无 tuple）；当前在 `src/desk_runtime.gleam` 内部使用并被测试引用，跨模块 src 类型名引用实测为 0，等 L6 worker 模块跨模块 import 后移出 |
| `MergeError` | `src/desk_runtime.gleam:47` | 组合根合并错误闭集 type | R120.2/R120.3（22-19 迁至 `desk_runtime`）：`merge_timeframe` 返回类型（构造子 `MergeErrorBrokerMissing`）；同上当前跨模块 src 类型名引用实测为 0 |
| `MovingAverage` | `src/glibe/config.gleam:31` | 配置值 type | config.gleam 内部与字段使用；外部调用方多以字段访问，跨模块 src 类型名引用 0 |
| `IndicatorSettings` | `src/glibe/config.gleam:42` | 配置常量 record | config.gleam 默认常量组装返回类型；settings_for 内部消费 |
| `IntervalSettings` | `src/glibe/config.gleam:89` | interval 设置聚合 | record config.gleam settings_for 返回类型，databar_processing 内局部拆用（非 Timeframe 字段） |
| `IbSourceBar` | `src/glibe/ib/sourcebar.gleam:173` | provider 原生 bar type | IB 源内主 type（R108），目前主要在 ib/sourcebar.gleam 内自引用；IB 接线与其他模块消费后跨模块引用增加 |
| `IbNotImplemented` | `src/glibe/ib/sourcebar.gleam:795` | IB 骨架错误构造子宿主 | IB 骨架未实现错误类型，随 IB fetch/subscribe 填体使用 |
| `IbDownloadLimit` | `src/glibe/ib/sourcebar.gleam:810` | IB wire 参数 type | 仅 ib/sourcebar.gleam 内使用（类型本身被同文件函数引用） |
| `IbBarSize` | `src/glibe/ib/sourcebar.gleam:826` | IB wire 参数 type | 同上，IB 模块内部与测试使用 |
| `IbRealtimeWhatToShow` | `src/glibe/ib/sourcebar.gleam:933` | IB wire 参数 type | 同上，IB 模块内部与测试使用 |
| `PriceSide` | `src/glibe/trading/price_filter.gleam:54` | price_filter 方向闭集 | price_filter.check 请求字段类型，src 调用方接线后被引用 |
| `PriceCheckResult` | `src/glibe/trading/price_filter.gleam:76` | price_filter 结果闭集 | price_filter.check 返回类型，src 调用方接线后被引用 |
| `AccountEntry` | `src/glibe/trading/trading_management.gleam:56` | 暂停交易入口 record | R115.1 暂停；22-13 裁定去留/替换 |
| `EtfError` | `src/glibe/sourcebar_export.gleam:49` | ETF 导出错误类型 | export/read 返回错误，src 外部调用方接线后引用 |
| `BarError` | `src/glibe/indicator.gleam:53` | 指标/管道错误类型 | bar_error_text 等参数类型；目前跨模块 src 引用 0（见 bar_error_text 条目） |
| `BinanceStream` | `src/glibe/binance/realtime.gleam:44` | Binance 流参数类型 | binance/realtime.gleam 内部与 binance_stream_update_interval_ms 参数使用 |
| `FetchError` | `src/glibe/binance/history.gleam:103` | Binance 拉取错误类型 | history.gleam 内 fetch_klines/describe_error 使用，外部调用方接线后引用 |
| `KlineLimit` | `src/glibe/binance/history.gleam:132` | Binance limit 包装类型 | history.gleam 内 kline_limit 与请求参数使用 |
| `KlineLimitError` | `src/glibe/binance/history.gleam:138` | Binance limit 错误类型 | history.gleam 内 kline_limit 返回错误 |
| `BinanceRealtimeKline` | `src/glibe/binance/kline.gleam:386` | Binance WS kline type | binance/kline.gleam 内部与 realtime_kline_to_sourcebar 参数使用，WS 接线后跨模块引用 |
| `BranchSummary` | `src/view/branch_projection.gleam:26` | UI-B 分支投影展示 record | 22-15 新建；当前在 `branch_projection` 自身签名/构造与测试中使用，等 UI 汇总/详情视图消费后产生跨模块引用 |
| `Model` | `src/view/chart_app.gleam:97` | UI-C Plushie MVU model | 22-15 新建；仅在 `chart_app` 内聚使用（同文件 `initial_model`/`update`/`view`/`databar_pushed`），MVU 模型不跨模块散传属正常内聚 |

## 三、在 `src/` 内未被其它模块 `import` 的边界模块（7 个，暂不删、待组合根/进程接线）

口径：模块路径在其它 `src/**/*.gleam` 的 `import <module>` 行出现次数为 0（22-18 实测 7 个：`desk_ingest` 已退役移出）。这 7 个全部是**边界入口、UI 入口或暂停骨架模块**，在整体架构图中有明确位置，等 `main`/进程泵或应用接线后自然获得调用方，**不视为内部死模块**（根入口模块 `src/glibe.gleam` 按程序入口惯例不列此表；`src/view/chart_projection.gleam` 已被 `src/view/chart_app.gleam` import，亦不在本表）：

| 模块 | 在整体架构中的位置 | 未来调用方 / 接线点 |
|---|---|---|
| `src/glibe/binance/history.gleam` | L1 Binance REST 历史源边界 | provider HTTP 拉取进程 / 启动回补逻辑 |
| `src/glibe/binance/realtime.gleam` | L1 Binance WS 实时流边界 | provider WS 订阅进程（流名与参数） |
| `src/glibe/ib/sourcebar.gleam` | L1 IB 源侧 5s 原生 bar / 合成与转换边界 | IB TWS 事件泵（`to_sourcebar` / `accumulate`）及 IB 订阅入口 |
| `src/glibe/sourcebar_export.gleam` | L1/出口 ETF 落盘与回放边界（R89） | ETF 录制写出入口与回放数据源泵 |
| `src/glibe/trading/trading_management.gleam` | L4 交易入口骨架（R115.1 暂停填体） | 由 22-13 Binance API 研究裁定保留/替换/退役；在此之前不接线、不填 body |
| `src/view/branch_projection.gleam` | L5 UI-B 分支只读投影边界 | 由 UI 汇总/详情面板或 L6 快照分发处调用 `branch_summary`（当前其 4 个内部字段函数已获 `src/` 读者，本模块自身待消费方接线） |
| `src/view/chart_app.gleam` | L5 UI-C Plushie MVU 应用壳入口（自带 `main`） | 直接由 `gleam run -m view/chart_app` 启动，或由 L6 组合根通过 `chart_plushie_app` + `plushie.start` 多实例启动，并调 `plushie.dispatch_event(instance, databar_feed_event(bar))` 喂数（`databar_pushed` 已在模块内由 `update` 调用） |

## 四、已在此前清理中移出 `src/` 的项目（备查，不在本档恢复）

- 2026-12-29 清理（见总纲 `22-00-MASTER-PLAN.md` §2/§5.1）：0 字节空目录 `src/plushie_view/`、`src/plushie_update/` 已 `git mv` 至 `deprecated/2026-12-29-placeholder-cleanup/`。
  - **更新（R116.6，owner 2027-01-01 第 6 条）**：UI 确定采用 **Plushie**（先遣项目 `try_plushie` 已验证）与自研 **`bar_stream_chart`** 库。未来 Plushie UI 边界模块在**整体架构骨架设计**中按真实归属与 R102 命名重新立骨架，不恢复旧的空目录占位名。
- 已删符号清单见 `docs/DELETED-SYMBOLS.txt`（受 `scripts/check-dead-symbols.sh` 保护，禁止复活）。
