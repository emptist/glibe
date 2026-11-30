# REVIEW — 2026-11-30 — 数据源模块责任边界复查（IB + Binance）

> **性质**：执行 owner 2026-11-30 指令（*"根据这个原则，你可以复查一下当前数据源模块是否做对了。不仅是 ib，也要包含复查 binance 的"*）。**只报告事实 + 出处 + 判断，不改实现、不裁决设计、不新建类型**。
> 事实标 `file:line` 或官方 URL；官文本次查实，未查到的如实写"未查到"，不推断。

---

## 0. 复查依据的原则（owner 2026-11-30 原话）

1. *"模块分割的一个浅显的用意，就是让各自应该承担的责任，归还给责任主体，并且各自工作的时候，无论在线程上，还是在逻辑上，错误都被严格隔离，如果有问题需要修改，不需要到别的模块去改，他的毛病也不会传染到其他模块。"*
2. *"下载历史数据这个任务，是通用任务，但是会由各数据源独自完成，而与之相关的各项参数，都应该在各自的模块定义，因为他的定义域和作用域都不应该溢出。"*
3. *"你之前已经查到 ib 的下载数量限制，这部分是否已经定义充分，在实际下载时，已经能够体现对这些限制的尊重。很多数据源可能都会多少有所限制，要查实。"*

据此，复查分四问：**① 责任是否归还各自模块？② 下载相关参数是否定义在各自模块、未溢出？③ 官文限制是否查实？④ 限制是否被代码承载并在下载时尊重？**

---

## 1. 做对的（责任归属：各自的东西在各自模块）

| 事实 | 出处 | 判断 |
|---|---|---|
| Binance 的 host、server_time_url 常量在 binance 模块 | `src/glibe/binance/rest.gleam:77`、`:324` | ✓ binance 的边界事实归 binance |
| Binance 的 interval wire 拼写（`1m/1w/1M`…）映射在 binance 模块 | `src/glibe/binance/rest.gleam:120-133` `interval_to_binance_string` | ✓ adapter 自己的词汇（R26/R28） |
| Binance 的 REST 错误类型在 binance 模块 | `src/glibe/binance/rest.gleam:82-97` `RestError` | ✓ 错误隔离在数据源模块 |
| Binance 的原生 wire 形状、解码在 binance 模块 | `src/glibe/binance/rest.gleam:103-113` `KlineWire`、`:143` `decode_klines` | ✓ 原生形状不外泄（R28） |
| IB 的 21 个 barSize 变体、to_sourcebar、合成在 ib 模块 | `src/glibe/ib/sourcebar.gleam:116` 起 | ✓ 上一轮刚纠正，边界正确 |
| config.gleam 明确不收 provider / 下载参数 | `src/glibe/config.gleam:29-32` SCOPE | ✓ 定义域没溢出到 config |

**结论**：**类型/常量/错误这些"身份性"的东西，责任归属是对的**——各家自己的东西留在自己模块，没有互相传染。这部分符合原则。

---

## 2. 没做对的（下载参数：没定义充分，也没在下载时尊重）

### 2.1 IB —— 下载数量限制只在注释里，且 IB 根本没有下载代码

- 下载上限表（2000 S / 86400 S / 365 D / 52 W / 12 M / 68 Y）与 pacing 限制（15 秒 / 2 秒 / 10 分钟）**只写在模块文档注释**：`src/glibe/ib/sourcebar.gleam:23-59`。
- 全树核查：没有任何类型 / 常量 / 函数承载这些数字。`grep -rniE 'limit|duration|pacing|2000|86400|max_' src/glibe/ib/` 只命中上述注释行。
- `src/glibe/ib/` 目录下**只有 `sourcebar.gleam` 一个文件**，没有任何 `http` / `request` / `fetch` / 下载实现（全树 grep `@external|httpc|fetch|request` 在 IB 模块零命中）。

判断：
- **"定义充分"？否。** 限制是注释里的文字，不是代码里的值。注释不会被编译器检查，也不会被下载逻辑读取——owner 说的*"应该……在各自的模块定义"*，现在只是"写在各自的模块"，不是"定义"。
- **"实际下载时体现尊重"？无从谈起。** IB 没有下载函数，没有任何代码去消费这些限制。不是"没尊重"，是根本没有下载的载体。

### 2.2 Binance —— 下载有实现，但官文限制一个都没进代码

- 下载实现存在：`src/glibe/binance/rest.gleam:352-376` `fetch_klines`。
- `limit` 是**裸 `Int`**：`rest.gleam:355` `limit: Int`，`:364-365` 直接 `int.to_string(limit)` 拼进 URL。
- 官文的 `limit` 默认 500 / 最大 1000 / 权重 2、`/api/*` 每分钟 6000 权重、429/418 惩罚（本次查实，见 §3）——**代码里没有任何常量、类型、校验承载它们**。传 `limit = 99999` 会原样发给交易所。

判断：
- **"定义充分"？否。** 唯一与下载数量相关的参数是外部传进来的裸 `Int`，定义域在调用方而非数据源模块——这正是 owner 说的*"定义域和作用域都不应该溢出"*的反向例子：binance 自己的数量上限，却既不在 binance 定义，也不被 binance 校验。
- **"实际下载时体现尊重"？否。** `fetch_klines` 不校验 `limit`，不处理 429/418，没有 pacing/权重概念。

### 2.3 "通用任务由各数据源独自完成"这一层

- 整个 `src/glibe/` 无通用的"下载历史数据"任务抽象；只有 binance 一个具体 `fetch_klines`，IB 无对应实现。
- 两个数据源的下载能力**严重不对称**：binance 有 impure 边界能取真实数据，IB 只有类型与转化/合成。
- 这是事实陈述，不是缺陷裁决——是否要补 IB 下载入口、是否要给 binance 的 limit 建受限类型，属设计决策，本复查不裁决。

---

## 3. 官文查实结果（本次新做，未跳过）

### 3.1 Binance 现货 `GET /api/v3/klines`（glibe 用的现货公开行情 host）

出处：`https://developers.binance.com/legacy-docs/zh-CN/binance-spot-api-docs/rest-api/market-data-endpoints`（官方中文版）；`https://developers.binance.com/zh-CN/docs/products/derivatives-trading-portfolio-margin-pro/general-info`（限频与返回码）。

| 参数 / 规则 | 官文原文要点 |
|---|---|
| `limit` | `默认值: 500; 最大值: 1000` |
| 权重 | `权重: 2`（现货 klines 每请求固定 2） |
| `startTime`/`endTime` | 可选取；未发送则返回最近的 K 线 |
| 支持的 interval | 区分大小写：`1s / 1m,3m,5m,15m,30m / 1h,2h,4h,6h,8h,12h / 1d,3d / 1w / 1M` |
| IP 限频 | `/api/*` 按 IP，所有接口共用每分钟 6000 权重；返回头 `X-MBX-USED-WEIGHT-1M` |
| 超限惩罚 | `HTTP 429` = 警告访问频次超限、即将封 IP；`HTTP 418` = 收到 429 后继续访问即被封 |

**注意区分（避免张冠李戴）**：按 `limit` 分档的权重表 `[1,100)→1 / [100,500)→2 / [500,1000]→5 / 1000→10` 属于 **coin-margined 期货 `/dapi/v1/klines`**，不是 glibe 用的现货 `/api/v3/klines`。现货 klines 权重固定为 2。

### 3.2 IB 历史 bar（上一轮已查实，本轮复核引用）

出处：`interactivebrokers.com/docs/tws-api/doc/md/historical-bars`、`market-data-limitations`。

- Valid Bar Sizes 共 **21 个**（1/5/10/15/30 secs；1/2/3/5/10/15/20/30 min；1/2/3/4/8 hour；1 day/week/month）。
- 每周期最大下载时长：1 secs 仅 2000 S；其余 86400 S / 365 D / 52 W / 12 M / 68 Y。
- pacing：15 秒内重复请求、2 秒内同合约同 tick type 六次以上、10 分钟内超过 60 次均为违规。
- 30 秒及以下的 bar 超过六个月不可用。

（详见 `docs/ISSUE-2026-11-30-ib-sourcebar-incomplete.md` 与 `src/glibe/ib/sourcebar.gleam:23-59`。）

---

## 4. 四问汇总

| 复查项 | IB | Binance |
|---|---|---|
| ① 责任归还各自模块 | ✓ barSize/转化/合成分派在 ib | ✓ host/interval 映射/错误/wire 在 binance |
| ② 下载参数定义在各自模块 | ✗ 限制仅在注释 | ✗ `limit` 是裸 `Int`，来自调用方 |
| ③ 官文限制查实 | ✓ 21 变体 + 上限表 + pacing | ✓ limit 500/1000、权重 2、6000/min、429/418 |
| ④ 定义充分 + 下载时尊重 | ✗ 无代码承载、无下载实现 | ✗ 无常量/校验、不处理 429/418 |

**一句话结论**：**责任归属做对了，下载参数没做对。** 两家的数据源"身份性"东西都在各自模块、没有互相传染；但"下载数量限制"这类参数，IB 只停留在注释、没有下载载体，Binance 用裸 `Int` 且不加校验——官文限制查实了，却没有一个进入代码，因此在下载时都谈不上"尊重"。

---

## 5. 落实（owner 2026-11-30 方针后，同日完成）

> 复查后 owner 定方针：*"ib 功能不全……注明哪些不全、写骨架留待填充，骨架以不影响系统正常运行为准……Binance 功能必须完整，因为他是最后防线"*。按
> `.planning/phases/12-datasource-completeness/12-00-PLAN.md` 落实如下。

### 5.1 IB（允许不全 → 骨架 + 注明）
- **下载上限从注释升为代码定义**：`src/glibe/ib/sourcebar.gleam` 新增
  `IbBarSize`（21 变体）、`IbDownloadLimit`、`ib_download_limits()`（21 行总表，
  1 secs=2000 S 唯一例外，其余 86400 S/365 D/52 W/12 M/68 Y）。§2.1 的"只在注释"
  已改为"在模块里定义充分"；未来下载实现直接消费该表，限制不会漂移。
- **功能不全清单写进模块文档**：IMPLEMENTED / NOT IMPLEMENTED 两段逐项列清。
- **骨架**：`fetch_historical_bars` / `request_bar_size_wire` /
  `subscribe_realtime_bars` 用 `todo as "SKELETON: ..."` 体、参数不 `_` 前缀 →
  保留 `Todo found` + 未用参数 warning 作为缺损信号。实测 Gleam 把 `todo as`
  的标签逐字打印进 warning（源码行带下划线），且 `gleam format` 不改长标签，
  故 `gleam build 2>&1 | grep SKELETON` 精确列出所有刻意缺口、与真错误区分。
  owner 同日澄清：warning 分两类——这类是**刻意骨架信号**，保留；多余的 import 等
  非刻意 warning 必须去掉（不带 `SKELETON` 标签，grep 不到）。实测普通
  `gleam build` / `gleam test` 仍 exit 0，只有 `build --warnings-as-errors` 因这批
  骨架 warning 而 exit 1；最终产品应 WAE 绿。**系统仅靠 Binance 运转**：IB 模块无
  `test/` 外调用方。

### 5.2 Binance（最后防线 → 完整）
- **limit 受限类型**：`KlineLimit` + `kline_limit(Int) -> Result(KlineLimit, KlineLimitError)`
  拒绝 0 与 >1000；`fetch_klines` 改收 `KlineLimit`，官文默认 500 / 最大 1000
  定义在 `binance/rest.gleam:144/147`。§2.2 的"裸 Int 无校验"已消除。
- **429/418 独立错误**：`RestError` 新增 `FetchRateLimited` / `FetchIpBanned`，
  `status_to_error` 把它们与一般 `FetchBadStatus` 分开；不再压成裸 code。
- **官文限制写入模块文档**：现货 `/api/v3/klines` 权重 2、limit 500/1000；
  REST 现行 IP 权重上限取 `exchangeInfo.rateLimits`（不硬编码会漂移的数字），
  WebSocket 页当前示例 `6000/min`；429/418 语义。

### 5.3 复查结果
- 命名完整无缩写；内部层（`instrument`/`timeframe`/`databar`/`api`）实现行零 provider
  原生类型；warning 仅 5 条刻意骨架、无多余引用类错误。
- 门禁：`format --check` / `check` / `docs build` / `export package-interface` /
  `test`（119 passed）全绿；`build --warnings-as-errors` 因刻意骨架 warning 为红
  （符合 owner "开发过程中不影响、最终产品才用"的区分）。

## 6. 本复查不做的事

- 不给 IB 写真实网络下载 / wire 报文 / pacing（owner 明示功能不全可留待以后）。
- 不改 `instrument`/`timeframe` 的边界（上一轮已纠正）。
- 不把会漂移的限频数字硬编码成真理。


---

## 7. 主动推演——数据源模块的通用任务全集（owner 2026-11-30 23:59 指令）

> owner: *"以上我仅仅是举例，说了例如下载历史数据。但是你不能只管我提到的事情，
> 其他的完全不去动脑子。再如，实时数据的获取方式，各自不同，如果是推送，推送间隔，
> 推送的类型，也会各式各样，这些都应该在各自模块中有准确定义，否则就只能瞎编，
> 以后出现bug都不知道怎么出现的。这些是你在逻辑推演中必然会发现的，不要等我一个
> 一个指出来。"*
>
> 所以本节不再只回答"下载历史数据"这一个被点名的例子，而是把**凡属"通用任务、
> 各数据源独自完成、参数定义域不溢出"**的职责逐项推演出来，逐项核对两家现状。
> 事实标 `file:line`；官文第 7.3 节本次新查。

### 7.1 通用任务全集（从职责推演，不从文件名推断）

一个数据源适配器要做的事，从"把外部数据接成内部标准 bar"这条职责拆开，穷举如下。
判据统一：owner 的原则——**这件事是否是通用任务、是否由各数据源独自完成、
其参数/类型是否属于该数据源的定义域**。是 → 必须在各自模块准确定义，定义域不溢出。

| # | 通用任务 | 为什么各数据源必须各自定义（定义域） |
|---|---|---|
| T1 | **数据获取方式**（拉取 REST / 推送 WS / socket 订阅） | 传输机制是 provider 自己的选择，不是内部域的知识 |
| T2 | **历史数据下载**（周期全集、每次数量上限、分页/拆分） | 上一轮已点名；barSize / limit 是 provider 自己的词汇与上限 |
| T3 | **实时数据获取**（推送间隔、推送类型、订阅选项） | owner 本轮点名：各家推送间隔、类型"各式各样"，不定义只能瞎编 |
| T4 | **原生数据形状**（wire / callback 字段） | R28：各家原生形状不同，保留原生态、各自标准化 |
| T5 | **标准化转化**（原生 → 标准 SourceBar） | R28：转化在数据源模块，只有标准 bar 进内部 |
| T6 | **周期合成**（只有细粒度时合成为大周期） | R50：合成在拥有该原生类型的模块，产出仍是该模块的类型 |
| T7 | **closed 判定依据**（哪根 bar 已走完） | provider 事实（close_time / x 标志 / 无字段），不可用本地时钟推断 |
| T8 | **时钟基准**（用谁的时间判断走完） | 交易所时钟 vs 本地时钟是 provider 事实，R30 输出投影不进模型 |
| T9 | **限流 / 错误词汇**（pacing、权重、429/418） | 各家限流语义不同，错误须在各自模块成为类型化值 |
| T10 | **连接 / 会话参数**（host、订阅上限、保活、重连） | provider 的边界事实，不属于系统配置 |

### 7.2 逐项核对现状（T1–T10）

| # | Binance 现状 | IB 现状 | 判断 |
|---|---|---|---|
| T1 | 拉取 REST 已实现（`fetch_klines`）；推送 WS **无任何类型/间隔/类型定义** | socket 订阅**无定义**；只有 `reqRealTimeBars` 的 5 秒事实写在注释 `ib/sourcebar.gleam:6-9` | 获取方式两家的推送侧都没进代码 |
| T2 | `KlineLimit` 受限类型 + 500/1000 常量（`rest.gleam:132-164`），✓已落地 | `IbBarSize`21 + `IbDownloadLimit` 总表（`ib/sourcebar.gleam:692-786`），✓已落地；真实下载是骨架 | 上一轮已补 |
| T3 | **推送间隔 / 推送类型零定义**：`binance/kline.gleam` 只有 REST 的 12 字段 `BinanceKline`，`@kline`/`@trade`/`@aggTrade` 等 stream 类型、`x` 完结标志、1000ms/100ms 间隔均未定义 | **实时选项零定义**：`whatToShow`(TRADES/MIDPOINT/BID/ASK)、`useRTH`、5 秒间隔、60/600s pacing 都只在官文，代码里没有类型 | **本轮缺口核心** |
| T4 | REST `KlineWire`（`rest.gleam`）+ 9 变体 `BinanceKline`（`kline.gleam:108-235`）✓ | 21 变体 `IbSourceBar` ✓ | ✓ 已做对 |
| T5 | `binance/kline.to_sourcebar` ✓ | `ib/sourcebar.to_sourcebar` ✓ | ✓ 已做对 |
| T6 | 不需要（Binance 直接供全部 interval，`kline.gleam:56-68`）✓ | 九个 `five_second_to_*` 产 IB 变体 ✓ | ✓ 已做对 |
| T7 | REST 用 `close_time` 判走完（`rest.gleam:31-45`、`:151`）；WS 的 `x` 标志**未定义** | 官文确认 8 字段无 closed，`to_sourcebar` 填 `None` ✓ | REST ✓；WS `x` 缺 |
| T8 | `server_time()` 用交易所时钟（`rest.gleam:399`）✓ | bar 自带 time，`realtimeBar` 回调带时间戳；无需独立时钟 | ✓ 已做对 |
| T9 | 429/418 独立错误 + 权重文档（`rest.gleam:103-131`、`:56-75`）✓ | pacing 事实只在注释（`ib/sourcebar.gleam:55-59`），无代码载体 | REST ✓；IB 限流未进代码 |
| T10 | host 常量 ✓（`rest.gleam:98`）；WS 连接参数（24h 有效期、20s PING、1min PONG、每秒 5 消息、组合流上限）**未定义** | socket 连接参数无定义 | WS/IB 缺 |

**推演结论**：被点名的 T2 已落地；T1/T3/T7/T9/T10 的**实时/推送侧**是真正的空白——
"下载"做完不等于"数据源模块做完整"。这正是 owner 说的"logic 推演必然发现"。

### 7.3 实时获取官文（本次新查，逐字）

**Binance 现货 WebSocket 行情**（`developers.binance.com` › 现货 WebSocket 行情接口 / K线）：
- base url `wss://stream.binance.com:9443` 或 `wss://stream.binance.com:443`；只读行情 `wss://data-stream.binance.vision`；"每个到 stream.binance.com 的链接有效期不超过24小时"；"WebSocket 服务器每20秒发送 PING";"如果没有在一分钟之内收到PONG 消息应答，连接会被断开";"WebSocket服务器每秒最多接受5个消息";组合流 `/stream?streams=`，payload 封装 `{"stream":"","data":}`;"stream名称中所有交易对均为小写"。
- K线流 `<symbol>@kline_<interval>` **"推送间隔1000毫秒(如有刷新)"** / "更新速度 1000ms"；payload `k.x` = "这根K线是否完结(是否已经开始下一根K线)"（bool）——这是 closed 的真实字段。
- 推送类型（现货，各自更新速度）：`@kline_`（1000ms）、`@aggTrade`（100ms，"同一价格、同一方向、同一时间(100ms计算)的trade会被聚合"）、`@trade`（逐笔）、`@miniTicker`（1000ms）、`@ticker`、`@bookTicker`、`@depth`。
- interval 合法值：`1s,1m,3m,5m,15m,30m,1h,2h,4h,6h,8h,12h,1d,3d,1w,1M`（WS kline 页，"最短为分钟线，最长为月线"——注意 1s 在 REST 有、WS kline 支持集略不同，按页逐字）。

**IB 实时 bar**（`interactivebrokers.github.io/tws-api/realtime_bars.html`、`classIBApi_1_1EClient.html`）：
- 逐字：`reqRealTimeBars(int tickerId, Contract contract, int barSize, string whatToShow, bool useRTH, List<TagValue> realTimeBarsOptions)`。
- 逐字："will create an active subscription that will return a single bar in real time every five seconds";"reqRealTimeBars can only be used with a bar size of 5 seconds";EClient 页 "Currently, only 5 seconds bars are provided"，且 "barSize currently being ignored"。
- `whatToShow` 逐字四项：`TRADES`、`MIDPOINT`、`BID`、`ASK`；"To receive volume, VWAP, or trade count data, it is necessary to specify whatToShow as TRADES"。
- `useRTH` 逐字："set to 0 to obtain the data which was also generated ourside of the Regular Trading Hours, set to 1 to obtain only the RTH data"。
- 限制逐字："no more than 60 *new* requests for real time bars can be made in 10 minutes"；"total number of active active subscriptions of all types cannot exceed the maximum allowed market data lines"。
- `realtimeBar` 回调逐字字段：`realtimeBar(int reqId, long time, double open, double high, double low, double close, Decimal volume, Decimal wap, int count)`——与历史 bar 同一 8 字段。
- "Volume for US stocks has a multiplier of 100"（IB 自身的字段语义，属 provider 事实）。

**两家的本质差异（owner 说的"各式各样"）**：Binance 是 WS 推送、间隔按 stream 类型 100ms/1000ms、完结由 `x` 标志给出；IB 是 socket 订阅、固定 5 秒、无完结标志、靠 `whatToShow` 选数据类型。这些差异若不定义成类型，调用方只能"瞎编"参数，出 bug 无法追溯。

### 7.4 处理方式（遵循 owner 已定方针，不新造决策）

- **Binance（最后防线，完整）**：T1/T3/T7/T10 的推送侧参数定义为真实类型与常量——`BinanceStreamType`（推送类型全集）、推送间隔（1000ms/100ms 为 provider 事实值）、`x` 完结标志进 WS bar 形状、连接会话常量。全部在 `binance` 模块，定义域不溢出。
- **IB（允许不全，骨架+注明）**：T3 的实时订阅选项定义为 `IbRealtimeWhatToShow`(4)、5 秒间隔、useRTH、60/600s pacing——官文事实清楚的类型/常量**真实定义**；真实 socket 订阅去向留骨架。IMPLEMENTED/NOT IMPLEMENTED 清单更新。
- 两家都**不把推送间隔/类型当系统配置项**（它们是 provider 事实，非用户可设；config.gleam 的 SCOPE 已排除 provider 参数）。

### 7.5 落实（2026-11-30 同日，phase 13）

> `.planning/phases/13-realtime-feed-params/13-00-PLAN.md`。T1/T3/T7/T9/T10 的实时/
> 推送侧空白已按官文定义成代码值，定义域留在各自模块。

**Binance（最后防线，参数定义完整）**——`binance/rest.gleam` / `binance/kline.gleam`：
- `BinanceStream`（7 变体闭集，`rest.gleam:178`）：Kline / AggregateTrade /
  Trade / MiniTicker / Ticker / BookTicker / PartialBookDepth，全名带前缀（R21）。
- `binance_stream_update_interval_ms`（`:196`）：官文更新速度 1000ms / 100ms，
  穷尽 case（R13）——T3 推送间隔进代码。
- 连接会话常量（`:210-229`）：base url、market-data-only url、24h 有效期、
  20s PING / 60s PONG、每秒 5 消息——T10 进代码。
- `BinanceRealtimeKline`（9 变体，`kline.gleam:369`）+ `realtime_kline_to_sourcebar`
  （`:462`）：WS `k.x` → `closed: Some(bool)`，与 REST 形状分开、共用标准出口——
  T7 的 WS 侧补齐；网络订阅连接本身因系统当前为纯 domain model（VU 层已删、
  无实时入口）而留待以后，本阶段完成的是"参数准确定义"（owner 本条指令的落点）。

**IB（允许不全，官文事实真实定义 + socket 骨架注明）**——`ib/sourcebar.gleam`：
- `IbRealtimeWhatToShow`（4 变体，`:817`）+ `ib_realtime_what_to_show_wire`（`:826`）：
  TRADES/MIDPOINT/BID/ASK 与官文 wire 拼写——T3 推送类型进代码。
- `ib_realtime_bar_seconds = 5`、`ib_realtime_max_new_subscriptions = 60`、
  `ib_realtime_pacing_window_seconds = 600`（`:842-850`）：5 秒间隔与 60/600s
  pacing——T3 间隔、T9 限流进代码。
- `subscribe_realtime_bars`（`:858`）socket 订阅留骨架（todo + 命名参数，保留
  warning）；IMPLEMENTED / NOT IMPLEMENTED 清单已更新为逐项列清。

**复查**：provider 实时参数零溢出到 config/instrument/timeframe/databar/api；
命名完整无缩写；warning 两类分清（3 Todo + 5 未用参数全是刻意骨架，无多余
引用类错误）；测试 127 passed。

