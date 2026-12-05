# ISSUE — 过程状态用 dict 的可行性实测（2026-12-06）

> **定案入口**：`docs/RULINGS.md` R92「定案汇总」是本 issue 的结论权威。本文件保留实测取证
> 与逐指标推导；下方「追加更正」段含已被 owner 推翻的旧猜测，均标作废，仅作历史。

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

## 追加更正（2026-12-06 同日，owner 逐字）

owner 原话：*"IndicatorKey is only needed when you want to put all indicators in one dict,
as the AI wanted; if you do use fields such as `working_kdj = Dict.from_list(...)` then you
don't need that. However I still don't know why you would need a next_idx in your
Dict(int, tuple) while tuple may be all middle values of the kdj."*

1. **本 issue 的 `Dict(Int, tuple)` 是我带错的**：第 18-19 行的 `Dict(Int, #(...))` 以 bar idx
   为 key，来源是当前实现 `sma.gleam:144` / `kdj.gleam:92` / `bollinger.gleam:50` 的
   `dict.get(databar_dict, idx - 1)`。那正是 R92 要替换的形态，我把它当成新容器的 key 抄了进来。
   tuple 装的是一个指标的全部中间值（一份状态），**没有按 idx 存多份的理由**。
2. **`IndicatorKey` 被我写成无条件要件，错了**：它只在「所有指标塞进一个 dict」时才有活
   （取代 `"kdj"` / `"macd"`）。用 `working_kdj` 这类命名字段时，字段名就是名字，
   **不需要 `IndicatorKey`**。上文第 47-48 行「`IndicatorKey` 与 state 载体正交」的表述
   只在单 dict 路线下成立，须带条件读。
3. **实测结论不受影响**：两个不同 value 类型的容器能共存、无需 wrapper ADT —— 这条编译事实
   仍然成立。被更正的是「容器必须按 idx 取 key」和「`IndicatorKey` 必建」这两个我的推断。

## 定案（2026-12-06 owner 逐字，覆盖上面的「追加更正」）

> *"Dict(IndicatorKey, #(....)) the tuple here is for the state, so you put each indicator
> state tuple into this dict using the indicatorkey as key"*
>
> *"Kdj -> #(idx, ....), here you will need to read the actual kdj code to understand, and
> you never need those values in the tuple, since you only need their indices, so you can
> look at databar_dict for that bar, and then that value"*

- 上面「追加更正」里我写的「每指标命名字段、不需要 `IndicatorKey`」**是错的**。
  owner 要的是**一个 dict**：`Dict(IndicatorKey, state_tuple)`，`IndicatorKey` 作 key。
- **state tuple 只放 idx，不放值**。本 issue 第 18-19 行的 `Dict(Int, #(Float, Int, Float, Int))`
  两处都错：key 不该是 bar idx（应是 `IndicatorKey`），value 不该内嵌缓存值（应只存 idx 回查）。
- 取证 `kdj.gleam`：`:53` 读上一根 K/D、`:65-71` 读 M，经 `dict.get(databar_dict,
  working_databar.idx - 1)` —— 这两处的 `idx - 1` 由当前 bar 直接得出，**不入 state tuple**。
  `:91-99` 读缓存极值，取的是 `kdj_h_idx` / `kdj_l_idx`：**持有极值的 bar 编号，可为窗口内
  任意一根**（非 `idx - 1`）。值按该 idx 回查 `databar_dict` 的 `high`/`low`。
- **2026-12-06 owner 纠正我上一段**：我说「缓存极值也从 `idx - 1` 读、state 只需记住是哪根
  bar」——错，把三处读法混为一谈。极值的 idx 有两个用途：①回查值；②glib UC-64 的摊销判定
  （`leaving_idx = working.idx - w` 等于极值 idx 时才 `batch_window` 重扫窗口一次）。
  沿用的改进见 `glib/docs/RULINGS.md:424` UC-64、DESIGN §14.6、31-04-PLAN §2；
  不得退化为每根 bar 全窗重扫（Qn2 禁令）。
- **owner 补充：dict 下取一段 index 区间的值更省时，按 index 逐根取、逐根比较，故可递归。**
  已落码于 `glibe/src/glibe/kdj.gleam:140-178`：`batch_window` 定起止 index，
  `fold_window` 尾递归逐根 `dict.get` + 折进极值。R92 实现沿用此递归形态；
  但「便宜」仅指稀有路径的区间扫描，摊销触发仍必须保留（Qn2 禁令不变）。
- 我前一条回复提的「7 槽 tuple、空槽填 0」也作废：值回查后无 Float/Int 混装，无需 padding、
  无需 wrapper ADT。

## 逐指标判定（owner 2026-12-06：*"when a state_dict_for_indicators is needed, it depends.
when a tuple should hold the value instead of idx, it still depends. You solve the real problem,
not a stupid slogan."*）

我此前把「state tuple 只放 idx」当成通用规则 —— 错。规则由**每个指标的递推形态**决定：

**判据：下一根需要的量，能否从 `databar_dict` 在某个可算出的 idx 上读到？**
1. idx 可由当前 bar 的 idx 直接算出（`idx - 1` / `idx - size`）→ **不需要 state 条目**。
2. idx 依赖数据、算不出来（如「窗口极值在哪根」）→ tuple 放 **idx**，值回查 `databar_dict[该 idx]`。
3. 量是无限记忆递推量，没有任何 bar  carrying 它、按 idx 也读不回来 → tuple 放**值**。

逐指标（取证）：

| 指标 | 下一根需要什么 | 能否按可算 idx 回查 | 结论 |
|---|---|---|---|
| **SMA**（`sma.gleam:144-181`） | 前均值 = `databar_dict[idx-1]` 的 `sma_*`；离开值 = `databar_dict[idx-size]` 的 close | 能，两个 idx 都由当前 idx 减常数 | **无需 state 条目**（owner 举的例子） |
| **KDJ 的 K/D/M**（`kdj.gleam:53,65-71`） | 前 K/D、前 M = `databar_dict[idx-1]` 的 `k`/`d`/`m` | 能 | **无需 state 条目** |
| **KDJ 的 RSV 极值**（`kdj.gleam:91-99,140-178`） | 极值**值** = `databar_dict[极值idx].high/.low`；但极值 idx 取决于数据，无法由当前 idx 算出 | 值能、idx 不能 | tuple 放**两个 idx**；glib UC-64 摊销判定也靠这两个 idx |
| **Bollinger / Welford**（`bollinger.gleam:49-74`） | `sigma_n`/`sigma_mean`/`sigma_m2` 现写在 bar 上，`idx-1` 可读；离开 close 在 `idx-size` | 若保留 bar 上的 sigma 字段则能 | **若 sigma 字段留在 DataBar：无需条目**；若从 DataBar 移走，则 m2 按 idx 读不回，tuple 必须放**值** `#(n, mean, m2)` |
| **MACD**（对话 L1453-1525，glibe 尚无） | **不需要窗口**：`ema(prev, value, period)` 的 alpha = 2/(period+1)，只需 prev EMA + 新 close。所需的 `ema_fast`/`ema_slow`/`dea` 都可在 `idx-1` 的 bar 上读到——**前提是像 glibe 的 `sigma_*`/`kdj_h_idx` 那样把它们作为字段写在 bar 上** | 能（若字段在 bar 上） | **无需 state 条目**，与 SMA 同类。对话里 `MacdState` 存在只因那段代码选择只写 dif/dea/hist 到 bar、把 ema 留在 state，是设计选择不是数学必需 |
| **RSI**（对话 L3930-3970，glibe 尚无） | 同理，Wilder 只需 `avg_gain`/`avg_loss`/`prev_close`/`count` 四个 prev 值；作为字段写在 `idx-1` 的 bar 上即可 | 能（若字段在 bar 上） | **无需 state 条目**；值放 bar 字段，不放 tuple |

**owner 2026-12-06 再纠正的落点**：*"MACD may also don't need a state, just like sma, they just need
a window and previous value which you also know the idx from next_idx - 1, I don't know if I'm right"*

- **你是对的，而且比你说的更强**：MACD 连窗口都不需要。EMA 是 O(1) 递推（alpha = 2/(period+1)），
  `DIF = EMA_fast − EMA_slow`、`DEA = EMA(DIF, signal)` 各自只吃「上一根的 EMA 值 + 这一根的 close/DIF」。
  上一根的 idx 就是 `next_idx - 1`（`timeframe.gleam:657` 归档时写 `next_idx = working.idx + 1`），
  与 `working_databar.idx - 1` 是同一个数。
- **前提 = 状态字段放在哪**：glibe 现行已把内部状态当字段挂在 DataBar 上
  （`sigma_n`/`sigma_mean`/`sigma_m2`、`kdj_h`/`kdj_h_idx`，注释「Born neutral; never read by the chart」，
  `databar.gleam:131,153`）。若 MACD 也照此加 `ema_fast`/`ema_slow` 字段，则**所有指标都不需要
  state dict**：值全在 `databar_dict[idx-1]`，流末一次组装 DataBar。
- **于是 R92 的 state dict 不再是数学必需，而是设计选择**：只有当决定「不把内部递推值放进 DataBar
  字段」时，才需要把它们收进 `Dict(IndicatorKey, tuple)`。这个取舍要 owner 裁定，本 issue 不代决。

**owner 2026-12-06 最后裁定：state dict 是加速工具，无使用限制**
逐字：*"but if you can speed it up, a stat_dict_for_indicators is there for your indicator to use,
no limitation"*

- 上一段「SMA/MACD 不需要 state 条目」说的只是**数学上不需要**，不是**禁止使用**。
  `state_dict_for_indicators` 为**任何**指标开放，没有「只有某些指标能放」的限制。
- **唯一判据是速度**：如果某指标把 carry 放进这个 dict 能让计算更快（少一次 `dict.get` 回查、
  少一次 DataBar record copy、避免为流末组装把内部值塞进宽 record 等），就该用，即便该值也可从
  `databar_dict[idx-1]` 读到。
- 因此上表「无需 state 条目」应读作：**没有数学强制条目**，但如果实测 dict 更快，SMA / KDJ 的
  K/D/M / MACD / RSI 同样可以占用各自的 `IndicatorKey` 槽。放 idx 还是放值仍由该指标递推形态决定。
- 本 issue 不替 owner 定「哪个指标实际入 dict」；实现时按 GDLTDD + 实测速度决定。

**结论**：没有统一规则。SMA（与 KDJ 的 K/D/M）数学上不需要 state 条目；需要条目时，放 idx 还是放值
取决于「该量是否挂在某个可按 idx 寻址的 bar 上」。同一张 dict 里若既有 `Kdj -> #(Int, Int)`
又有 `Macd -> #(Float, Float)`，Gleam 单 dict 要求 value 同型 —— 这正是「每指标一个 dict」
（owner L1668 原话）避开的问题；是否保留单 dict 形态仍待实现时按 GDLTDD 定，本 issue 不替 owner 裁定。

*状态：实测的编译事实（异构 tuple 共存、无需 wrapper）仍成立；逐指标判据如上，
零 `src/` 改动，实现按 GDLTDD 另开任务。*
