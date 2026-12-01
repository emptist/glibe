# 后期事项清单（未着手）— 2026-12-01

> 把当前**已知但还没做**的工作集中写在这里。每条标注两件事：
> - **状态**：未着手 = 代码/测试没有任何改动（唯一例外见 §0 当前工作区）。
> - **计划完整性**：不完整 = 步骤、验收或设计尚未写全，后续补；**不伪装成完备计划**。
>
> 本文件**不是待裁决项**：`docs/PENDING_DECISIONS.md` 决策区仍为 **0 项**。下列全部是
> "按已定规则继续做"的实现工作，不设选择题、不推给 owner。
>
> 依据链：owner 逐字见 `docs/PENDING_DECISIONS.md`、`docs/ISSUE-2026-12-01-binance-wire-fields.md`；
> 官文字段见后者 §3；模块归属见 `docs/DESIGN-2026-12-01-binance-module-organization.md`。

## 0. 当前工作区（唯一已动的地方）

- `src/glibe/binance/rest.gleam`：只改了 **type 定义** —— `KlineWire` → `BinanceKlineWire`，
  字段 7 → 官文 12（§1.1）。函数一行未动。
- 因此 `gleam check` 当前 **RED**：`kline_decoder` / `to_sourcebar` 仍引用旧 `KlineWire`。
  这是 GDLTDD 的 RED 起点，属预期。
- 解码实验探针（`decode_*_probe_test.gleam`）已全部删除，工作区无残留。
- 代码未提交。

## 1. Binance REST wire 收尾（owner 2026-12-01 点名的那条线）

官文事实与 owner 逐字已入库 `docs/ISSUE-2026-12-01-binance-wire-fields.md`。
方案已实测可行：**未着手**（只写了 type，没写测试、没填体）。

### 1.1 ✅ 已做 — type 定义
`KlineWire` → `BinanceKlineWire`，7 → 12 字段，名字逐字用官文。状态：已改，未提交。

### 1.2 未着手 — 解码器读全 12 字段
- **状态**：未着手。
- **计划完整性**：**部分** —— 方案已实测（`decode.list` + `one_of(int|string)` 按位置组装，
  12 个混合类型元素可读全，探针 2026-12-01 跑过），但**测试 RED 未写、body 未填、验收未定**。
- **要做**：`kline_decoder` 从 7 字段改为读全 12；坏字段仍产出带 wire index 的
  `FetchBadNumber`/`FetchDecodeFailed`，不丢字段。
- **缺**：RED 测试用例（12 字段 wire 的完整构造断言、坏字段断言）、边界（字段数不足 12）。

### 1.3 未着手 — 转化函数签名同步
- **状态**：未着手。
- **计划完整性**：**完整**（机械改名，无设计分叉）。
- **要做**：私有 `to_sourcebar(wire: KlineWire, …)` → `BinanceKlineWire`；
  `decode_klines` 的 `///` 里 `KlineWire` 字样同步。

### 1.4 未着手 — 模块头错误描述修正
- **状态**：未着手。
- **计划完整性**：**完整**（事实纠错，非设计）。
- **要做**：`rest.gleam` 模块头把 `BinanceKline` 误称 "websocket-facing shape" 改正
  （WS 形态实为 `BinanceRealtimeKline`）；字段 7–11 "属于 WS 记录" 的错误说法删除。
  该文件若被 Phase 14 删除，则此条并入 Phase 14 的新模块文档，不重复做。

### 1.5 未着手 — 六门禁与提交
- **状态**：未着手。
- **计划完整性**：**部分** —— 门禁清单明确，但 `BinanceKlineWire` 的完整构造断言
  要补进哪些测试文件尚未逐一定位（grep 显示 `KlineWire` 还在 `kline.gleam:98`
  注释、旧审计文档多处）；历史文档按 R38 不动，只改活动代码与活动文档。

## 2. Binance WS 17 字段补全（未在 owner 本轮点名范围）

- **状态**：未着手。
- **计划完整性**：**不完整** —— 官文 17 字段已查齐（`t,T,s,i,f,L,o,c,h,l,v,n,x,q,V,Q,B`，
  见 ISSUE §3.2），但**字段集改动牵动 9 个变体构造点与 `realtime_kline_to_sourcebar`，
  逐一映射的设计、测试、验收全部未写**。
- **要做**：`BinanceRealtimeKline`（`kline.gleam:369`，现 7 字段）补到官文 17 字段；
  按 owner "不要丢失有用信息"逐项保留。
- **缺**：9 变体 × 17 字段的构造点清单、`realtime_kline_to_sourcebar` 的取值映射表、
  RED/GREEN 测试、与 Phase 13 实时推送参数的衔接。
- **注**：owner 本轮点名的是 REST 12 字段，这条**未点名**；列在这里是"已知后期事项"，
  不是把它塞进本轮。

## 3. Phase 14 — Binance 模块重组（`history.gleam` / `stream.gleam`）

- **状态**：未着手（设计文档完成，代码零改动；`14-00-PLAN.md` 标"待放行"）。
- **计划完整性**：**部分且已过时** —— Task 1–4 步骤齐全，但计划写在 §1 改名之前，
  `14-00-PLAN.md:11` 仍写 `KlineWire`(私有)，`docs/DESIGN…module-organization.md` §25/37/38/41、
  `docs/ISSUE…module-organization.md` §23/39/55 也仍写 `KlineWire`。**这些符号名须先同步为
  `BinanceKlineWire`，否则照旧计划执行会失败。**
- **要做**：`rest.gleam` 拆为 `history.gleam`（HTTP 下载）+ `stream.gleam`（WS 推送参数），
  `RestError` → `FetchError`，删除 `rest.gleam`，更新全部 import 与测试。
- **缺**：与 §1（wire 12 字段）、§2（WS 17 字段）的**执行顺序**未定 —— 先补全字段再搬模块，
  还是先搬再补，会影响冲突面。三条线不宜并行改同一文件。

## 4. Phase 10 — `databar_list` → `databar_dict`（排队最久的"正事"）

- **状态**：未着手。
- **计划完整性**：**不完整** —— `10-00-PLAN.md` 写在命名清理之前，其中符号名可能已过时；
  `10-02-PLAN.md`（S1）与 S1 测试核对清单 `10-01-S1-test-audit.md` 已读，但**当前代码符号尚未
  逐项核对**，不能直接照搬计划执行。
- **要做**：S1 = `databar_list` → `databar_dict: Dict(Int, DataBar)`，保持行为等价
  （dict 按 idx 寻址 vs list 按 head 寻址），影响面最大。
- **缺**：当前实际符号名对照表、S2 及以后阶段的细化、与 §1–§3 的先后顺序。

## 5. IB 三个骨架填充（最终产品必须做）

- **状态**：未着手（骨架已就位并带 `SKELETON` 标签，body 是 todo）。
- **计划完整性**：**不完整** —— 只钉死了缺口位置，无实现设计。
- **要做**：`ib/sourcebar.gleam` 的 `fetch_historical_bars`、`request_bar_size_wire`、
  `subscribe_realtime_bars` —— TWS/wire 订阅、pacing、socket 接线。
- **缺**：TWS API 接线方式、降级策略、WAE 转绿的验收条件。
- **现状**：开发期允许 WAE 红（3 条带标签 `Todo found` + 5 条骨架未用参数）；
  最终产品必须 WAE 绿。系统目前仅靠 Binance 运转，IB 无 `test/` 外调用方。

## 6. 执行顺序（建议，未定）

1. §1 REST wire 收尾 —— 当前 check RED 就是它造成的，先闭合。
2. §3 Phase 14 重组 —— 搬模块时带上已补全的 `BinanceKlineWire`（先同步计划符号名）。
3. §2 WS 17 字段 —— 与 Phase 13 实时推送参数衔接。
4. §4 Phase 10 dict 化 —— 排队最久、影响面最大，单独一轮。
5. §5 IB 骨架 —— 最终产品前填实。

> 这个顺序是**建议，不是已裁定**；owner 可调整。无论顺序如何，
> §3 计划里的旧符号名必须先同步，否则按计划执行会 RED。
