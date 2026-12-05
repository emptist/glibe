# ISSUE — 过程状态用 dict 的可行性实测（2026-12-06）

## 缘起

owner 2026-12-06 提出，并要求**实测**（*"你要实测一下。我觉得它可能是对的"*）：

> 因为所有 indicator 值都是 Float 所以我觉得 dict 可以，不过它（对方 AI）认为中间状态有些东西
> 不是 Float 所以它坚持用 type。

这是 R92（每指标一个 dict + `IndicatorKey` type）落地前的可行性验证。本 issue 只做实测与结论，
**不改 `src/`**。

## 实测方法

独立 Gleam 工程 `/tmp/dictstate_probe`（Gleam 1.19.2 / OTP 29），把当前 glibe 三个指标的**真实
过程状态形状**搬进去，用编译器检验三种方案：

- **Plan A（owner：每指标一个 dict）**：`KdjStore(cached: Dict(Int, #(Float, Int, Float, Int)))`
  与 `SigmaStore(cached: Dict(Int, #(Int, Float, Float)))` —— 各自一个 dict，value 是该指标的状态 tuple。
- **Plan B（对方：一个统一 dict + IndicatorKey key）**：`Dict(IndicatorKey, <value>)`。

并在 glibe 真实工程（stdlib 1.0.5）下把 Plan A 源码放进去复验。

## 当前 glibe 过程状态的真实类型（源码取证）

| 指标 | 过程状态 | 类型 | 来源 |
|---|---|---|---|
| SMA（5 条） | 前一 bar 的均值 | `Float`，存在 `DataBar.sma_*`，从 `databar_dict[idx-1]` 读 | `sma.gleam:135-185` |
| KDJ 缓存极值 | high, high_idx, low, low_idx | **`#(Float, Int, Float, Int)`** 混合 | `kdj.gleam:46,85-89,144` |
| KDJ 的 K/D/M | prev_k, prev_d（前一 bar），prev_mean | `Float` | `kdj.gleam:53-71` |
| Bollinger Welford | n, mean, m2 | **`#(Int, Float, Float)`** 混合 | `bollinger.gleam:44-54,151-177` |

**结论：结果值全 Float（owner 对）；过程状态不是全 Float，含 `Int`（idx / count / n）——对方对。**
对方原话 L3051-3052：*"state_dict 的 value 不应该是裸 Float，而应是状态 ADT；指标结果都是
Float，但中间状态不是简单 Float"*（举例 `MaState.count: Int`、`MacdState.started: Bool`）。

## 实测结果

1. **Plan A 编译通过**（两套依赖均是）：KDJ 的 `Dict(Int, #(Float, Int, Float, Int))` 与
   Sigma 的 `Dict(Int, #(Int, Float, Float))` 共存，无类型冲突。`kdj_step` / `sigma_step`
   的递推（读 `idx-1`、写 `idx`）通过 `gleam check`。
2. **Plan B 强制 wrapper**：把 Sigma 状态 `#(Int, Float, Float)` 塞进声明为
   `Dict(IndicatorKey, #(Float, Int, Float, Int))` 的 dict，编译器报 Type mismatch
   （Expected `#(Float, Int, Float, Int)`, Found `#(Int, Float, Float)`）。这正是对方
   L1826-1870 论证的起点——它假设**所有指标状态塞进同一个 dict**，于是 value 类型必须统一，
   只能包 `StateValue` / `IndicatorState` ADT。
3. **`IndicatorKey` 与 state 载体正交**：`IndicatorKey` 作为命名/分发 type
   （`key_name(Kdj) -> "kdj"`，取代字符串）独立编译通过；它不是状态载体，与 dict 的 value 类型无关。

## 结论与裁定建议（待 owner 拍板）

- **对方的事实判断正确**：过程状态确实含非 Float，不能是裸 `Dict(Int, Float)`。
- **但对方的方案结论不必成立**：owner 的"每指标一个 dict"里，**value 用状态 tuple**
  （`#(Float, Int, Float, Int)` / `#(Int, Float, Float)`）即可，**不需要 `XXXState` / `StateValue`
  wrapper ADT**。Gleam 的 `Dict(k,v)` 只要求**同一个 dict 内** value 同型；不同指标各自 dict
  本就允许不同 value 类型。对方的"必须包装成 ADT"只在**单 dict 装所有指标**时才成立，而那正是
  owner 否掉的形态。
- **R92 方向不变、细节修正**：过程状态用 dict（每指标一个、value 为 tuple）、`IndicatorKey` 用
  type 取代 string key —— 两者都成立且已实测可行。需在 R92 注明"value 是异构 tuple 而非裸
  Float；无需 wrapper ADT"。
- **不落码**：本 issue 只实测；真正重构（typed 字段 → 每指标 dict）按 GDLTDD 另开任务。

*状态：实测完成，零 `src/` 改动，待 owner 确认后更新 R92 并规划实现。*
