# ISSUE — "中间 dict 计算 + 流末组装 Databar" 的效率实测（2026-12-06）

## owner 判断

> 根据这个中间用 dict 计算，最后组装 Databar 新思路，可能计算效率会有非常大的提升。

owner 要求验证（延续 R92 实测的严谨：不口头附和、用编译器与计时取证）。本 issue 只实测，
**不改 `src/`**。

## 当前实现的成本来源（源码取证）

`DataBar` 是 **26 字段**的大 record（`databar.gleam:76-170`）。当前 `compute_bar`
（`indicator.gleam:77-113`）每根 bar 做 **8 次 record 复制**：

| # | 位置 | 操作 |
|---|---|---|
| 1–5 | `sma.gleam:91-95` | 5 次 `DataBar(..bar, sma_*: value)` |
| 6 | `bollinger.gleam:135` | `write_band` 写 7 条带 + 3 个 σ 字段 |
| 7 | `kdj.gleam:64` | 写 k/d/j |
| 8 | `kdj.gleam:70` | 写 m（经 `sma_stream`） |

每次 `DataBar(..b, f: v)` 在 BEAM 上复制整个 26-word tuple。owner 说的"反复去弄 Databar
很浪费"指的就是这个。

## 实测方法

纯 Erlang 计时（`erlang:monotonic_time(microsecond)`，绕过 gleam escript 的包装开销），
26 元素 tuple 模拟 `DataBar`。**公平对照**：两边做完全相同的 float 运算，唯一差异是
- OLD = 每轮 8 次 `setelement`（= 8 次 record copy）
- NEW = 8 个值留在局部变量，循环末 `assemble` 一次构造（1 次 copy）

各样本量跑 3 轮，预热 1000 次。

## 实测结果

**隔离 record copy（公平对照）**：

| N | OLD 8×copy | NEW 1×assemble | 比值 |
|---|---|---|---|
| 20,000 | 4774 / 4531 / 4885 µs | 164 / 155 / 156 µs | **29.1 / 29.2 / 31.3×** |
| 200,000 | 48064 / 46218 / 47754 µs | 1577 / 1719 / 1698 µs | **30.5 / 26.9 / 28.1×** |

比值稳定在 **27–31×**，与样本量无关（线性）。

**附带发现（非公平对照，仅作方向指示）**：把状态从"不断膨胀的 `databar_dict`"（每轮
`dict:store` 让 dict 增长）换成"每指标一个固定 key 的小 dict"，即使 NEW 每轮多做 16 次
dict 操作，仍快约 **38–48×**。这不是严格对照（两个 dict 大小不同），但揭示了一个真实
的成本：**用承载全部历史的大 dict 去存过程状态，dict 操作本身随规模变贵**；每指标一个小
dict（R92 方案）规避了这一点。

## 结论

1. **owner 判断成立**：流末一次性组装带来的提升是**数量级级**的（隔离测试 27–31×），
   确属"非常大"。根源是 BEAM 上 record update = 整 tuple 复制，26 字段 × 8 次 = 每 bar
   208 个 word 的复制+GC 压力，全部省掉。
2. **与 R92 叠加**：R92 的"每指标一个 dict"再省掉大 dict 的状态存取成本。两者方向一致、
   可叠加，都是把"逐 bar 反复碰大结构"改成"碰小结构 + 末次组装"。
3. **边界诚实声明**：27–31× 是**隔离 record copy** 的理论上限；真实 `databar_processing`
   还含 leaf/branch/strategy 等步骤，整管线的端到端加速比会低于此数。要在真实管线
   上量化，需在实现完成后用 `desk_ingest` 真实数据做 A/B。
4. **不落码**：本 issue 只实测；重构按 GDLTDD 另开任务（与 R92 的实现是同一个任务）。

*状态：实测完成，零 `src/` 改动。*
