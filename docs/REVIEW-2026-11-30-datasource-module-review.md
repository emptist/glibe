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
- **骨架**：`fetch_historical_bars` / `request_bar_size_wire` 用 `todo` 体、参数
  不 `_` 前缀 → 保留 `Unimplemented function` + 未用参数 warning 作为缺损信号。
  owner 同日澄清：warning 分两类——这类是**刻意骨架信号**，保留；多余的 import 等
  非刻意 warning 必须去掉。实测普通 `gleam build` / `gleam test` 仍 exit 0
  （119 passed），只有 `build --warnings-as-errors` 因这 5 条骨架 warning 而 exit 1；
  最终产品应 WAE 绿。**系统仅靠 Binance 运转**：IB 模块无 `test/` 外调用方。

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

