# 决策文档 — record update 成本如何处理（2026-12-08）

> ## ⚠ 2026-12-09 全文作废 —— 本文的问题已不存在，推荐方案已被实测推翻
>
> **owner 2026-12-08 的裁决（逐字，五级阶梯）**：先完全按 Gleam 方法老老实实写；
> 若老实写后问题自动消失，则"优化"本就是自造问题；仍慢才查 hex.pm → BEAM/@external →
> dict 组装 → 换语言。**本文是在"问题确实存在"这个错误前提上做的方案空间分析。**
>
> **实测结论（`docs/RETEST-2026-12-08-record-update-on-clean-code.md`）**：在**真实生产
> 代码**（真实 33 字段 `DataBar` + 真实 `timeframe.indicator` 管道）上，单次 update
> **~34 ns**（净 ~25 ns），8 次跨函数 update ~170 ns，一次合并 ~30 ns，
> **端到端 1.31 μs/bar**（单核 ~76 万 bar/s）。update 只占 ~13%。
> → **第 2 级判定成立：优化是伪问题。**
>
> **具体作废点**：
> - 本文 §"问题"段引用的 **91–107 ms / 200k bar、9–11× 差** 来自
>   `ISSUE-2026-12-08-record-update-beam-optimization.md`，该文件**已整体作废**
>   （26 字段模拟 Bar + 黑箱 `compute_bar` 形态 + inline 对照，不是生产代码）。
> - 本文的**分析对象 `compute_bar` 已经不存在**——2026-12-08 提交 `3f6db81` 删除了它，
>   `indicator` 改为真正的内层管道（`calc_sma_* | calc_bb | calc_kdj`）。
>   本文 §"依赖结构"表里 `compute_bar` / `sma_series` 的行号（`indicator.gleam:75-100`、
>   `sma.gleam:135-185`）**均已失效**。
> - 推荐的**方案 A（局部值收口 + 一次构造）已不需要**：管道每步本就"读裸值 → 调纯函数 →
>   timeframe 侧 update"，且实测证明这不是瓶颈（见上）。**不得**据此重做一次收口重构。
> - 方案 C（`@external` 调 Erlang `update_record`）、方案 D（等编译器）、方案 E（拆 DataBar）
>   **一律冻结在第 3–6 级**，不进入。
> - §"官方有没有"一节的**事实部分仍有效**（Gleam v1.7 无 record update 的 BEAM 原生优化；
>   `update_record` 不适用），但**其推论已作废**——因为不需要优化了。
>
> **保留什么**：本文是"当时如何在错误前提下做决策"的档案（owner 明确要求保留取证过程）。
> **不得再作为任何设计判断的输入**。当前活的结论只有一条：
> **五级阶梯第 1 级已满足（代码已是老实的 Gleam 管道），第 2 级判定成立 → 优化是伪问题。**
>
> 下一步不是执行本文任何方案，而是**保持现状**。

---

## （以下为 2026-12-08 原文，已作废，仅作历史档案）

## 问题（已实测确认，证据见 ISSUE-2026-12-08-record-update-beam-optimization.md）—— ⚠ 该证据已作废

`compute_bar` 每根 bar 做 **8 次** `DataBar(..bar, f: v)`（`indicator.gleam:75-100`）。
Gleam 每次都构造完整 26 字段 tuple（官方源码 `build_record`），OTP 的 `update_record`
优化不适用。真实跨函数形态实测 **91–107 ms / 200k bar**，一次组装 **~10 ms**，差 **9–11×**。
dict 装结果再组装（DataBarPlus）2026-12-06 已被 owner 否决（慢 + 调用要拆 Result）。

owner 问：除了"dict 组装"这个鲁莽粗浅的尝试，还有什么方案？官方有没有？

## 依赖结构（源码取证，决定哪些方案可行）

| 计算 | 读什么 | 写什么 | 相互依赖 |
|---|---|---|---|
| 5× SMA (`sma.gleam:135-185`) | `close`、`dict[idx-1]`、`dict[idx-size]` | 各自 `sma_*` 字段 | **彼此独立**：每个只读原始 close 与 dict，不读别的 bar 的 sma 结果 |
| σ (`bollinger.gleam:44-88`) | `close`、`dict[idx-1]`、`dict[idx-window]` | 返回 `#(sigma, state)`，不写 bar | 独立 |
| band (`bollinger.gleam:135`) | `bb_m`、σ、`bb_multiplier` | 7 条带 + 3 σ 字段 | 依赖 SMA（选中的那条，经 `bb_m`）+ σ |
| KDJ K/D/J (`kdj.gleam:46-59`) | `close`、缓存极值、`dict[idx-1]` 的 k/d | k/d/j | 独立 |
| KDJ M (`kdj.gleam:63-71`) | **本 bar 新算的 k**、`dict[idx-1]` 的 m | m | **依赖同 bar 的 K**，需局部传递或一次写 |
| 缓存极值 idx (`kdj.gleam:85-178`) | 窗口，`dict` | kdj_h/l + idx | 独立 |

关键：**唯一的 bar 内写入依赖是 KDJ 的 M 读本 bar 的 K**。其余都是"读原始 bar + dict →
产出值"。这正是"局部值收口、一次写回"能成立的结构基础，且不需要 dict 存结果。

## 方案空间（按"改什么层"分类）

### 类别一：减少 record 写入次数（不动编译器，纯 Gleam）

**方案 A — 局部值收口 + 一次构造**（我推荐，先做 GDLTDD 空框架验证）
- 指标函数从"读 DataBar → 写 DataBar"改成"读 DataBar → 返回值"：
  - `sma_series` 系列返回 `Float`（5 个值）；σ 已返回值；band 返回 7 值 tuple；KDJ 返回 tuple。
  - KDJ 的 M 读本 bar 的 k → 用局部变量 k 直接传给 `sma_stream` 的 `raw_of`，
    不再需要先写进 bar 再读回（`kdj.gleam:60-71` 的注释正是这个原因才先写 k/d/j）。
- `compute_bar` 用**局部变量**收集所有值（不是 dict！），最后一次构造：
  `DataBar(..databar, sma_tiny: v1, ..., bb_l3: ..., ..., k: ..., ...)`
- 过程状态（KDJ 缓存极值）仍按 R92 走 `state_dict_for_indicators`，与本方案正交。
- 预期：8 次 tuple 构造 → **1 次**，对齐实测的 "combined ~10ms"。
- 风险：KDJ 的 M 依赖本 bar 的 K，需要确认 `sma_stream` 的 `raw_of`/`read_mean` 能纯用局部值
  + dict 表达（`read_mean` 读 `dict[idx-1].m`，仍可从 dict 拿，不依赖本 bar 写回）。
- 代价：改动 `sma.gleam` / `bollinger.gleam` / `kdj.gleam` / `indicator.gleam` 的签名；
  测试要同步。风险中等，收益 9–11×。

**方案 B — 保持接口，只合并 `compute_bar` 的写入**
- 指数函数仍写 DataBar，但 `compute_bar` 不再逐步接收返回值；改为各函数返回"值"，
  由 compute_bar 一次写。与 A 实质相同，只是改动范围更小（先改一个指标试点）。
- 可作 A 的第一步（GDLTDD：先 `set_sma_of` 试点，验证端到端）。

### 类别二：加速每次写入（需 FFI / 编译器层，官方路径有限）

**方案 C — `@external` 调 Erlang 原生 record update**
- 实测：原生 `R#b{f=V}` 8 次连续 → OTP 29 一条 `update_record`，1.0×。
- Gleam 支持 `@external(erlang, mod, fn)` 调 Erlang 函数（官方 FFI 是标准机制）。
- 但要写 `.erl` 辅助模块 —— 违反项目 **R14（src Gleam only）** 与 "no hand-written .erl"。
- 且只是把 8 次变 1 条，若配合方案 A 本就是 1 次构造，收益归零。**不推荐**。

**方案 D — 等 Gleam 编译器发 `setelement` / 原生 record**
- 官方证据：v1.7.0 只做 "monomorphise → construct"，`erlang.rs` 明确 `build_record`；
  GitHub issues 745/3783/5195 全是类型/正确性，无性能路线；OTP 29 native record 是实验性。
- **没有官方现成方案，也没有时间表。不可依赖。**

### 类别三：改变数据表示（更大动作，需 owner 裁决）

**方案 E — 拆分 DataBar**（把 26 字段切成"价格/指标结果/过程状态"多个 record）
- 每次更新只重建小 record，成本下降；但牵动 R39（源数据→working→dict 全链）、R50/R80、全仓读写。
- 收益不确定（字段少但次数不变），风险最高。**仅在前两方案不够时考虑。**

**方案 F — dict 装结果（DataBarPlus）**
- 已否决。列在此仅为完整。

## 官方有没有？——结论

- **有**：Gleam FFI（`@external`）是官方机制，但走它要写 `.erl`，与项目 R14 冲突。
- **没有**：Gleam 官方**没有** record update 的 BEAM 原生优化方案；v1.7 的 "Faster" 是
  构造路径自身的优化，与 `update_record` 正交；OTP 29 native record 实验性且不针对 Gleam。

## 推荐与下一步

1. **方案 A**（局部值收口 + 一次构造）为首选：不动编译器、不写 .erl、不违反 R14，收益 9–11×。
   按 GDLTDD 先做空框架实验：把 `set_sma_of` 改成返回值版本，验证 `compute_bar` 端到端
   能一次构造出完全相同的 DataBar（逐字段对拍 old/new）。
2. 若 A 的 KDJ-M 依赖在无写回时表达困难，再评估是否局部例外（KDJ 内部一次写回）。
3. 方案 C/E 仅在 owner 明确要改边界时再开。
4. 本决策文档只定方向；实现按 GDLTDD 另开 task，测试 commit 在前。

*状态：待 owner 就"选 A 试点"给方向；本文零 `src/` 改动。*
