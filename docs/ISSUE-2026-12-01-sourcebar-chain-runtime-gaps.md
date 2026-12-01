# ISSUE — 2026-12-01 — sourcebar 类型与转换链核查 + 系统运行链缺口

> **性质**：owner 2026-12-01 指令——*"你现在只能写issues报告把这些先记下来。
> 因为他们似乎不会影响Phase10实现，Phase10也不影响他们。但是，有关sourcebar类型，
> 以及数据源自定义类型向glibe标准类型的转换，是必须要做好的。现在其他类写成这个烂样，
> 整个系统根本无法跑，如果能跑那只能是你瞎编瞎跑"*。
> 本文**只登记事实、不改代码、不进 Phase 10**。`docs/PENDING_DECISIONS.md` 决策区仍为 0 项；
> 需要裁决的点在 §3 标明，不自行定案。
>
> **正交性（owner 原话的事实基础）**：本文 §3–§4 的缺口与 Phase 10
> `databar_list → databar_dict` 互不影响——Phase 10 改的是 `Timeframe` 内部容器
> （`databar_list` → `databar_dict`），本文的缺口在 provider 边界与运行时装配层；
> 两者没有共用的读写点。故这些缺口不阻塞 Phase 10，Phase 10 也不修复它们。

## 1. 结论摘要（先说清楚哪一层做对了、哪一层没有）

核查分三层，不能混为一谈：

1. **类型定义层（已做对）**：标准 `SourceBar`、三个 provider 原生类型、三个
   "原生 → 标准"转换出口，字段与官文对齐、`case` 穷尽、无 `todo`。逐条证据见 §2。
2. **转换语义层（已做对，但有两处脆弱点需记）**：interval 来自变体、closed 来自
   provider 自己的字段/时钟、volume 在唯一出口转换。两处脆弱点见 §3 G4/G5。
3. **运行时装配层（没做，这是"系统根本无法跑"的直接原因）**：三条数据入口
   （REST 下载、WS 推送、IB 订阅）没有任何一条被接进 `Desk`。`src/glibe.gleam` 的
   `main` 是 `echo "Hello, world!"`（`src/glibe.gleam:4-6`）。`131 passed` 全是孤立
   单元测试——各自手工构造输入、断言函数，没有一条端到端路径。见 §3 G1–G3。

**所以**：owner 说的"sourcebar 类型和转换必须做好"——这一层（§2）确实做对了；
但"整个系统根本无法跑"也属实（§3），因为做对的类型与转换从未被装配成一条活的数据流。
两句话不矛盾，是同一件事的两层。

## 2. 已做对的部分（逐条 file:line，2026-12-01 实读）

### 2.1 唯一标准类型 `api/sourcebar.SourceBar`

- 9 个变体（`SourceBarOneMinute` … `SourceBarOneMonth`），每个 7 字段：
  `timestamp / open / high / low / close / volume / closed`，`api/sourcebar.gleam:124-206`。
- interval 由变体承载，无 interval 字段；`interval()` 列全 9 变体（`:227-239`）。
- `validate()`（`:246-265`）、`to_databar()`（`:277-325`）均有实体，无 `todo`。
- `closed: Option(Bool)`：Binance 有判据填 `Some`，IB 官文八字段无判据填 `None`
  （`:111-123`）。本模块不含任何 provider 名、不解码 wire、不改周期（`:4-9`）。

### 2.2 三个 provider 原生类型（各自在各自文件，字段完整）

| 原生类型 | 定义位置 | 变体数 × 字段数 | 官文依据 |
|---|---|---|---|
| `binance/kline.BinanceKline`（REST） | `kline.gleam:119-246` | 9 × 12 | `/api/v3/klines` 12 字段全进类型 |
| `binance/kline.BinanceRealtimeKline`（WS） | `kline.gleam:383-546` | 9 × 16 + interval 变体 | spot WS `k` 对象 17 项，`i` 由变体承载 |
| `ib/sourcebar.IbSourceBar` | `ib/sourcebar.gleam:155-366` | 21 × 8 | IB 官方 21 个 barSize + 八字段 |

- 三个类型都无 `todo`；字段全程用全称，wire 单字母只在注释映射里（R21）。
- IB 21 个变体是官文全集，不是早期只写 5 秒的残缺版（`:4-21`）。

### 2.3 三个"原生 → 标准"转换出口（穷尽）

| 出口 | 位置 | 覆盖 | closed 来源 |
|---|---|---|---|
| `kline.to_sourcebar`（REST） | `kline.gleam:261-360` | 9/9 变体 | `Some(True)`（下载层已按 exchange clock 过滤未闭仓） |
| `kline.realtime_kline_to_sourcebar`（WS） | `kline.gleam:557-659` | 9/9 变体 | `Some(is_closed)` —— provider 自己的 `k.x` |
| `ib/sourcebar.to_sourcebar` | `ib/sourcebar.gleam:378-492` | 21/21 变体（9 映射 + 12 拒绝） | `None`（IB 官文八字段无判据） |

- 三个出口都吃**自己的**原生类型、只写标准变体；interval 读自变体，无调用方传入的
  `Interval` 参数可与之矛盾（R23/R37）。
- provider 原生类型零进入 `instrument.gleam` / `timeframe.gleam` / `desk_ingest.gleam`
  （这三处只 import `api/sourcebar` 与 `api/interval`）。
- REST 解码 `history.decode_binance_klines`（`history.gleam:242-251`）直出
  `BinanceKline`，无第二套 wire 类型；`decode_klines` 按 `close_time <= exchange_now`
  过滤后再调 `kline.to_sourcebar`（`:199-214`）。

## 3. 真正的缺口：为什么"系统根本无法跑"（按对 Phase 10 的影响排序）

以下全部**未着手**。标"需裁决"的只登记事实与选项，不自行定案。

### G1 — 运行时装配缺失（根因）

- `src/glibe.gleam:4-6` 的 `main` 只有 `echo "Hello, world!"`。
- 全 `src/` 内 `fetch_klines`（`history.gleam:560`、`history.gleam:521` 的真实 HTTP 入口）
  **零调用方**；`desk_ingest.feed`（`desk_ingest.gleam:32`）**零生产调用方**（仅
  `test/desk_ingest_test.gleam`）；`realtime_kline_to_sourcebar` 零生产调用方。
- 即：下载 → 解码 → 转化 → `desk_ingest.feed` → `Desk` 这条链，每一段都有函数和测试，
  但**没有任何运行时代码把它们串起来**。所谓"能跑"只是测试里手工喂值。
- 需裁决：装配层放在哪个模块（glibe 是纯领域模型，VU 层已删），以及是否引入
  actor/ impetus 来驱动——这是设计题，先 plan 再 GDLTDD，不在本 issue 定案。

### G2 — WS kline 缺 wire → `BinanceRealtimeKline` 解码入口

- REST 有完整解码链：`decode_binance_klines`（wire → `BinanceKline`）→ `to_sourcebar`。
- WS 侧只定义了 `BinanceRealtimeKline` 类型与 `realtime_kline_to_sourcebar`（原生 → 标准），
  **没有任何函数把 WS JSON payload 解成 `BinanceRealtimeKline`**。证据：全 `src/` 的
  `json.parse` 只在 `history.gleam:222/246`；`binance/realtime.gleam` 只有常量与
  `BinanceStream` 类型（`:34-95`），无解码函数；测试里 WS kline 是手工
  `one_minute_kline()` 构造（`test/binance_realtime_test.gleam:85-107`）。
- 结果：WS 这条转换出口虽然类型正确，却拿不到真实数据——"必须做好的转换"缺了最前端一步。
- 需裁决：解码函数归属（`realtime.gleam` 还是 `kline.gleam`），以及 17 字段的 wire 解码
  与 12 字段 REST 解码如何共用 cell 解析。先 plan 再 GDLTDD。

### G3 — IB 数据无入口

- IB 三个真实订阅函数全是 `todo as "SKELETON..."`：`fetch_historical_bars`
  （`ib/sourcebar.gleam:801-806`）、`request_bar_size_wire`（`:811-815`）、
  `subscribe_realtime_bars`（`:869-874`）。
- 9 个 `five_second_to_*`（`:560-682`）与 `to_sourcebar`（`:378`）本身有实体且测试覆盖，
  但**零生产调用方**；IB 侧同样没有"数据进来 → 合成 → 转化 → feed"的装配。
- 状态：owner 已裁 IB 可暂不完整、系统先靠 Binance（`:105-142`）。但这意味着"整个系统"
  目前只有 Binance 一条可能活的路，而这条路也被 G1 切断。

### G4 — REST `closed` 恒 `Some(True)` 的跨模块隐含契约（脆弱点，需裁决）

- `kline.to_sourcebar`（`kline.gleam:268-359`）不看任何字段就写 `closed: Some(True)`。
  它依赖 `history.decode_klines`（`history.gleam:206-213`）先按 exchange clock 过滤未闭仓。
- 类型本身不强制这一点：任何直接调用 `kline.to_sourcebar` 的新调用方都会拿到一个
  自称"已闭仓"的 bar，即便它其实未闭。WS 出口相反，忠实映射 `k.x`（`Some(is_closed)`）。
- 需裁决：是否把 REST 的闭仓判据也做成类型可表达的事实，或明确"唯一出口即 history"
  为硬约束并由代码强制。不擅改。

### G5 — volume 精度丢失（需裁决）

- 标准 `SourceBar.volume` 是 `Int`（`api/sourcebar.gleam:131` 等）；Binance 原生
  `BinanceKline.volume` 是 `Float`（`kline.gleam:126`）；出口用
  `float.truncate`（`kline.gleam:267`、`kline.gleam:565`）截成整数——如真实 payload 的
  `6.90149` 变成 `6`（`test/binance_history_test.gleam:53` 明确断言 `volume: 6`）。
- IB 原生 `volume` 本身是 `Int`（`ib/sourcebar.gleam:162` 等），不丢。
- owner 既有硬约束 *"不要丢失有用信息，即便暂时没有用到，也不要丢失，要保留"*。
  需裁决：标准 `SourceBar.volume` 是否应改为可容纳小数（影响 Phase 10 之外的公共类型），
  或明确"成交量按整单位计"为领域约定。本 issue 只登记，不擅改类型。

## 4. 已登记的相邻缺口（不重复展开，指向既有记录）

owner 2026-12-01 看代码后指出的空壳，已记，状态均为"未着手、计划不完整"：

- **Account 按 provider 分族**：`docs/RULINGS.md` R85 + `docs/ISSUE-2026-12-01-account-provider-families.md`
  + `.planning/LATER-WORK-2026-12-01.md` §6。官文字段已调研，Gleam 形状未设计。
- **Broker = provider 身份**：`docs/RULINGS.md` R86 + `LATER-WORK` §6b。当前 `Broker`
  只有两个 Dict（`broker.gleam:46-51`），`BinanceBroker`/`IBBroker` 活动树零命中。
- 这两项与本文 §3 同样"与 Phase 10 正交"，owner 已允许先记为 issue。

## 5. 状态与后续

- 本轮**只写本 issue**；未改任何 `.gleam`、未动门禁、未进 Phase 10。上一轮门禁状态见
  `LATER-WORK` §8（131 passed，WAE 仅 IB 骨架 warning）。
- §2 是已核对的事实，可直接作为后续 GDLTDD 的起点，不需要重做。
- §3 G1–G5 与 §4 全部标记**未着手**；每一项都要先出 plan、明确归属与测试，再 GDLTDD。
- 索引更新：`.planning/LATER-WORK-2026-12-01.md` §9。
