# ISSUE — 一个官文 kline 被做成两个 Gleam 类型（BinanceKlineWire 错误）

日期 2026-12-01 · 分支 `some-list-to-dict` · 状态：**owner 指令清理（2026-12-01：*"制定清理计划，然后gdltdd实施"*），GDLTDD 实施中**

## 1. 事实（git 与代码证据，非记忆）

- `BinanceKline`（`kline.gleam:118`）**先存在**：commit `fe50f46`。12 字段、强类型
  （`Timestamp`/`Float`/`Int`/`String`），interval 由 9 个变体承载（R23），
  配完整 `to_sourcebar`（`kline.gleam:260`）。
- 接真实 REST 时（commit `75474ab` "replace synthetic bars with live Binance
  REST klines"）另造了 `KlineWire`（今 `BinanceKlineWire`，`history.gleam:185`）：
  同一份官文 12 字段，但用原始 `Int`/`String`，interval 由**参数**传入，
  配第二份 `to_sourcebar`（`history.gleam:367`）。
- **生产路径只构造 `BinanceKlineWire`**：唯一构造点 `history.gleam:308`；
  `BinanceKline` 在生产代码零构造点，唯一构造在测试 `test/glibe_test.gleam:715`。
- 于是：正确类型成了测试空壳，补丁类型成了生产路径；一个官文类型两套字段类型、
  两套 interval 承载方式、两份 `to_sourcebar`。

## 2. 根因（owner 逐字定性）

owner 2026-12-01：*"为什么一个类型弄出两套东西，正确的类型设计了不用，用的是垃圾狗屎
BinanceKlineWire"*、*"这不是胡搞吗？"*

我的诊断：**把解码器的实现限制当成类型设计的理由**。当初选 `decode.field(整数, …)`
按位置读 JSON 数组，在 Erlang 上撞到"只能索引 Gleam List 前 8 个元素"，
我没有换解码方式，反而迁就它造出一个 raw 形态的类型。这是抄近路，
违反 gl-center "type 设计不迁就 mechanism"、"类型优先于实现便利"。

补充事实（防止再被当理由）：那个前 8 限制只存在于 `decode.field(整数)` 这条窄路；
`decode.list` 读全 12 元素已实测可行（见 ISSUE-2026-12-01-binance-wire-fields §4），
当前 `kline_decoder` 正是用 `decode.list` + `KlineCell` 读全——**限制早就不存在了，
补丁类型却留了下来**。

## 3. 纠正设计（待 owner 看过）

目标：**一个官文 kline = 一个 Gleam 类型 = 一个 `to_sourcebar` 出口。**

## 3. 清理计划（owner 已下令执行；GDLTDD）

一个官文 kline = 一个 Gleam 类型 = 一个 `to_sourcebar` 出口。

**A/B 定为 A（owner 已授权我定，不再请示）**：保留 `FetchBadNumber(field_index)`。
理由：R13 要求坏字段报索引；`decode.failure` 会把一切折成 `FetchDecodeFailed`
丢索引，所以解码不用 decoder 逐字段失败，改用
`decode.list(of: decode.dynamic)` 读整行（stdlib 实测无索引上限），在 Gleam 侧
按固定位置取 `Dynamic`、逐个 `decode.run(cell, decode.int/string)`，
每个字段带自己的 index。这样连 `KlineCell` 都不需要了（能删的都删）。

### 执行步骤（GDLTDD）

1. **测试 RED**：`test/binance_history_test.gleam` 把 wire 断言改成 `BinanceKline`
   强类型字段断言；新增"坏字段报 `FetchBadNumber(index)`"、"字段不全被拒"测试。
2. **type**：删 `history.gleam` 的 `BinanceKlineWire`、`KlineCell`、
   `binance_kline_wire_placeholder`、私有 `to_sourcebar`、公开 `decode_kline_wires`。
3. **签名**：`decode_klines` 保持 `(payload, interval, exchange_now_ms)` 不变；
   解码期直出 `List(BinanceKline)`，再按 `close_time` 过滤闭仓（用 `Timestamp`
   比较，不再用 raw ms），最后统一走 `kline.to_sourcebar`。
4. **body**：整行 `decode.list(of: decode.dynamic)` → 逐位置 `decode.run` →
   `String → Float`（带 index）、ms → `Timestamp`、按 `interval` 选 9 变体之一。
5. **GREEN**：跑测试到全绿（既有 130 + 新增）。
6. **文档**：`kline.gleam:97-105`、`history.gleam:13-26` 等按 R83 改成正面陈述
   （"一个 REST kline 类型 `BinanceKline`"）；ISSUE/DESIGN 审计记录保留被否名字
   的逐字引用。同步 `LATER-WORK`、`ISSUE-wire-fields` 里已过时的符号说明。
7. **六门禁 + 分块提交**。

### 归属判断（为什么构造在 history、标准化在 kline）

- `history.gleam` 拥有 wire（HTTP body + JSON 解码），负责 `wire → BinanceKline`；
- `kline.gleam` 拥有 `BinanceKline` 类型，负责 `BinanceKline → SourceBar`；
- 无循环依赖（history import kline，kline 不 import history），符合 R80/R50。

## 4. 实施状态 — ✅ 全部完成（2026-12-01）

| 步骤 | 状态 | 落地 |
|---|---|---|
| 1 测试 RED | ✅ | wire 断言改 `BinanceKline` 强类型字段；新增坏字段索引测试；RED 由 `decode_binance_klines` 不存在确认 |
| 2 删补丁类型 | ✅ | `BinanceKlineWire`/`KlineCell`/placeholder/私有 `to_sourcebar`/`decode_kline_wires` 全删，活动代码零命中（测试注释里的 owner 逐字引用除外） |
| 3 签名 | ✅ | `decode_klines(payload, interval, exchange_now_ms)` 不变；闭仓过滤改用 `Timestamp` 比较 |
| 4 body | ✅ | `decode.list(of: decode.list(of: decode.dynamic))` → 逐位置 `decode.run` → 强类型 → `build_binance_kline`（9 变体）→ 统一 `kline.to_sourcebar` |
| 5 GREEN | ✅ | 131 passed |
| 6 文档 | ✅ | `kline.gleam`/`history.gleam` 模块头正面陈述；`LATER-WORK` §1/§3、`ISSUE-wire-fields` §4.1 同步 |
| 7 六门禁 + 提交 | ✅ | 见下方门禁记录 |

**唯一出口确认**：全 provider 的 `to_sourcebar` 只在 `kline.gleam` 两个（REST + WS），
各归其原生类型；`history.gleam` 不再自持标准出口。`BinanceKline` 有了生产构造点
（`history.gleam` 的 `build_binance_kline`），不再是测试空壳。
