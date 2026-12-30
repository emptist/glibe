# 22-SOURCEBAR-CLOSED-METHOD — 按 provider API 研究 sourcebar 完结判定的方法（任务 22-14）

> **依据（owner 2026-12-31 00:29，R115.2）**：
> - *"数据源的sourcebar是否已经完成，已经说过多次，要根据provider的API来做，不是凭空想象的。有的数据源自带校验或标识，有的则完全没有，有的要靠自己去拼装，所以问用什么方法判断，这个问题不是一个正确的问题，要首先去研究数据源。"*
> - *"而采用系统时钟与数据源提供的自定义sourcebar上的时间进行比较，是最后的办法。"*
>
> 原「决策 C：provider `closed` vs 系统时钟二选一」提问作废、从 `PENDING_DECISIONS.md` 撤下（R115）。
> 本文只记思路、实测起点和方法，本次不改 `src/`/`test/` 代码。后续编码仍按 GDLTDD：先 RED 后 GREEN、测试与实现分 commit。

## 1. 判据优先级（逐源执行，不搞一刀切）

对**每一个**数据源通道（注意：同一 provider 的 WS 与 HTTP 是两条不同通道，字段不同）按以下顺序找完结依据：

1. **第一优先：源 API 自带的完结标识或校验信息**
   - 例如 Binance 现货 WebSocket K 线的 `k.x`（kline closed 布尔标志，本仓 `BinanceRealtimeKline.is_closed`）——官方语义是「这根 K 线是否已收盘/完结」。以 Binance 现行官方 WS 文档核对字段语义为准。
   - 或源提供官方收盘时间/交易所时间依据：如 Binance 现货 REST kline 数组里的 `close_time`（索引 6）配合**交易所服务器时间** `GET /api/v3/time`（本仓 `history.gleam` 已用 `exchange_now_ms` 判断 `close_time` 是否已过，用的是交易所时钟而非本机系统时钟）。
2. **第二优先：拼装/合成机制自身的完结规则**
   - **小周期拼大周期**（如 IB `realTimeBars` 5 秒根合成 1 分钟/15 分钟等）：周期桶滚动或下一段首根到达决定上一桶完结——完结由合成器状态转移给出，不需要源给 `closed` 标志。
   - **同源高周期生长根**（owner 2026-11-30 1hour bar 原话例子，见 `RULINGS.md` R93 §2.3.1 与决策 A 撤销记录）：源每隔几秒推一次**同一个 1hour bar 的最新快照**，它已经是 1hour 周期但不是小周期合成，且**没走完** ⇒ 同一周期内后到快照应更新「生长中的那根」，完结条件由该源 API 能提供的信号或边界规则决定，绝不把每次生长快照都当成完结 bar 归档。
3. **最后办法：系统时钟与 `sourcebar` 时间比较**
   - 只有某通道 API **既无完结标识/收盘时间依据、也无法靠拼装边界判定**时才允许用。
   - 用时必须是**纯边界判断函数**（显式传入时钟值或比较时刻便于离线测试，或严格限制在适配边界），**绝不引 actor/timer/poll 去驱动 `Desk` 流水线**（守 R33 LIVE 纯 `Desk→Desk`）；`web`/视图时钟投影另属输出侧（R30）不混入领域。
   - 用此办法的位置必须在 `////` 写明「该源 API 查证后确认无标识/不可拼装」的证据出处，并写清边界精度（如 `close_time` 与 `timestamp` 是开盘还是收盘时刻，防止早一根/晚一根）。

## 2. 当前代码实测起点（2026-12-31 只读核查，非猜测；供后续 RED 直接引用）

| 位置 | 实测事实 | 问题/待 RED 核验点 |
|---|---|---|
| `src/glibe/api/sourcebar.gleam:148-234`、`:270-289` | 九个 `SourceBar` 变体均有 `closed: Option(Bool)`；`validate(..)` 只查 OHLC/成交量数值合法性，**不看 `closed`** | `///` 与模块文档写的是 owner 2026-11-30 `closed` 规则，但校验与文档脱节 |
| `src/glibe/timeframe.gleam:278-299`（`sourcebar_gate`） | body 只有 `sourcebar.validate(sourcebar)`；**全 `src/` 中 `.closed` 字段读取点 = 0**（`grep -rn '\.closed\b' src/` 实测 0 命中） | ① `closed` 只写不读（死字段嫌疑，违反 R47/R110 精神）；② `sourcebar_gate` 的 `///` 声称「未走完的 SourceBar 被忽略」，代码并不拦；③ 正上方挂着 owner 批注 `<**human: this function isnot fixed yet**>`（7 处批注之一），本任务的 RED→GREEN 正是闭环这条批注的核心证据 |
| `src/glibe/binance/kline.gleam:554-575`（`realtime_kline_to_sourcebar`） | WS 根忠实映射 `closed: Some(is_closed)`；`is_closed` 来自官方字段 `k.x`（同文件 `:376/:399`） | `///` 说「丢掉未成根是 live feed 的活（引 frozen glib `trading/live.gleam`）」——但 glibe 重写成纯 `Desk→Desk` 后**没有那个 live feed 层替它丢**（R105「缺应用层≠机制已存在」），于是 `Some(False)` 会直接漏过 gate 生成 DataBar！这是必须写 RED 复现的真实缺口 |
| `src/glibe/binance/history.gleam:194-205, 290-303, 420-450` | `decode_klines(payload, interval, exchange_now_ms)` 收交易所服务器时间；`fetch` 路径调 `server_time()` 取交易所时钟；`kline.gleam` 标准转换侧有 `closed: Some(True)` | 核对 REST 过滤器：未完结根是被丢弃、还是标 `Some(True)` 放行？返回值语义与文档是否一致，写进通道卡 |
| `src/glibe/ib/sourcebar.gleam:519-538`（`accumulate`）+ `src/glibe/api/interval.gleam:146-165`（`sourcebar_closed`） | IB 无完结字段 ⇒ `to_sourcebar` 填 `None`（`api/sourcebar.gleam` `///` 已记）。合成靠 `interval.sourcebar_closed(target_interval, arriving_ib_sourcebar.time)` 判断到达根时间戳是否落在目标周期整边界（unix 秒取模，**不是系统时钟**） | ① `sourcebar_closed` 对 `IntervalOneDay / OneWeek / OneMonth` 硬编码返回 `True`（`:161-163` 注释自承 market-calendar 延期欠账 R29）⇒ 日/周/月边界合成行为必须用 RED 核实；② `accumulate` 命中边界 `True` 时返回 `#(Some(growing), None)`，边界到达根未进入新 `growing`（新根从下一次调用 `None` 分支 `first_ib_sourcebar` 才开始）⇒ 用 RED 手算序列核实是否丢边界根/错一桶，不臆测；③ 与 D1（`desk_ingest` 拒根后拿陈旧 `archived_databar`）联动核 |
| 内层 `desk_ingest` / `timeframe` 外管 | `feed` 目前不区分 `closed = Some(False)` / `None` / `Some(True)` | 各通道（Binance WS 实时、Binance REST 历史、IB 5s 直通或合成、ETF 导出回放）进 `sourcebar_gate` 前的完结契约分别是什么，逐条写进 `////` |

## 3. 执行步骤（后续批次照做；每步可独立验证）

1. **给每条 provider 通道建「完结事实卡」**（纯文档表，先查官方 API 文档再填，附官方 URL/文档摘录）：
   - 通道：① Binance Spot WS kline；② Binance Spot REST `/api/v3/klines`；③ IB `reqRealTimeBars`（5s 原生与合成目标周期）；④ IB 历史 `reqHistoricalData`（含 forming 尾根行为，查官方文档/既有 seib 经验）；⑤ ETF 导出文件回放（已闭合历史根，标注依据）。
   - 每卡必填：源给不给完结标志（字段名）｜源给不给开/收盘时间（字段与含义，开区间还是闭区间）｜源是否推生长中的高周期快照｜该通道适用三类中的哪一类/组合｜完结判据函数应放在哪个 provider 模块（R50/R80：源的事归源模块，内层只收已判完结的标准 `SourceBar` 或统一判据）。
2. **先定责任归属再写 RED**（推荐归属方向供 RED 检验，非 owner 逐字命名）：
   - 能把未完结根挡在标准层之外的，优先在 **provider 出口/合成器边界** 或 **gate 统一判据** 完成——二选一要按 owner 既有裁定对齐：owner R95 已定 `sourcebar_gate` 是门（只收 `SourceBar`、返回 `Result(SourceBar, SourceBarRejection)`），且 owner 批注点名 `sourcebar_gate` 还没修好 ⇒ gate 是拦截未完结 `SourceBar` 的当然候选位置；同时 IB 合成器负责把 `None` 生长状态收敛成「已完结才发出的 `SourceBar`」，保证 gate 收到 `None` 时有明确规则（拒收还是仅在特定路径允许，由第 1 步事实卡决定，不拍脑袋）。
   - `SourceBarRejection` 若需新增「未完结拒收」变体（R13 闭集 = type）：检查 `DELETED-SYMBOLS.txt` 与现有构造子命名（如 `SourceBarRejectionNotClosed`），同步改 `///` 与所有穷尽 `case`（编译器会列出全部读者）。
   - **删或改 `interval.sourcebar_closed`**：若它最终只服务 IB 合成边界判断，归位到 `ib/sourcebar.gleam` 还是留 `interval` 按 R50/R81 判（它读的是 `Interval` 网格知识还是 IB 5s 合成规则）；日/周/月不得用裸 `True` 冒充已判（缺日历规则时宁可在 RED 写明支持边界或显式返回未知，不假绿）。
3. **RED 矩阵（测试 commit 在前，每条先手算期望值）**：
   - Binance WS `is_closed = False`（`closed = Some(False)`）→ 走完整 ingest 外管，断言 `databar_dict` 不增、`archived_databar` 不变、`sourcebar_list` 不记（或按事实卡确定的 gate 拒绝行为断言 `Error` 变体）。
   - Binance WS `is_closed = True`（`Some(True)`）→ 正常归档一根，`idx` 正确。
   - 合成序列（IB 5s 手算 12 根跨 1 分钟边界）：完结根恰好在目标桶收齐时产出 1 根、OHLCV 手算一致，边界到达根不丢不重。
   - `None` 输入：按事实卡规则断言接受或拒绝，**绝不静默混进已归档序列**。
   - 最后手段时钟比较（若某通道确需）：用显式传入的两个时刻测试临界值（差 1ms 未完结、恰好等于边界完结），测试不读真实系统时钟。
4. **GREEN 与收尾**：
   - 实现代码与测试分开 commit；改后 `sourcebar_gate` 的 `///` 与 body 一致；`SourceBar.closed` 有真实生产读者或按处置结论调整（若各通道在 provider 边界已全数过滤、标准 `SourceBar` 恒完结，应把「为什么还需要/不需要 `closed` 字段」用证据写清——注意 `closed` 字段本身有 owner 2026-11-30 原话支持，**不得无证据删 owner 定的字段**，可在 gate 中检查它，给 `closed` 真实读者）。
   - 闭环 owner 批注 `timeframe.gleam:277` 时在 SUMMARY 写明测试证据，批注原字保留到 owner 确认再移除（延续既有批注纪律）；同步更新 `22-00-MASTER-PLAN.md` §6 台账与 `STATE.md`。

## 4. 红线检查

- 禁止把「系统时钟 vs `timestamp`」当默认通用答案（owner 明定为**最后的办法**）。
- 禁止在内层（`timeframe`/`databar`/`instrument` 非边界层）引入 provider wire 字段解析（守 `check-provider-boundary.sh`）。
- 禁止加 timer/poll/actor 去驱动完结判断（守 R33）；BEAM 进程并发模型留给后续应用接线层，且遵守 Runtime 政策。
- 手算期望不挑浮点难除数（R104.1），不拿 `closed` 死字段假绿。
