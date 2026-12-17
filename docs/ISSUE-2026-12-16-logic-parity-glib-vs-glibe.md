# ISSUE — 2026-12-16：glib ↔ glibe 的**计算逻辑**对照（KDJ / SMA / leaf / branch）

> owner 逐字：*"对比 glib kdj等指标计算方法，branch leaf 结构定义方法，从计算逻辑上
> 而不是代码一一对应上，是否正确。明白吗？实现可以用不同方法和技巧，但是逻辑必须正确。
> 如果发现问题，那么流程仍然是一贯的，写issue报告，制定fix计划，GDLTDD执行fixing，
> 积分有限，尽量节省，今天做不完就等下次积分来了再继续"*

**方法**：只比**逻辑**（公式、时序、边界、状态递推），不比代码形状 ——
glib 用 `list` 载体、glibe 用 `dict` + `archived_databar`，**那是允许的差异**。

---

## 1. 已核实：**五项全部一致** ✅

### 1.1 KDJ（glib `kdj.gleam` 全文 139 行 ↔ glibe `kdj.gleam`）

| 逻辑点 | glib | glibe | 判定 |
|---|---|---|---|
| **RSV 分母保护** | `highest -. lowest <=. 0.0001 ⇒ 50.0`（"a flat window is not an error — RSV is the conventional neutral 50"） | 同式同值 | ✅ |
| **RSV 公式** | `(close -. lowest) /. (highest -. lowest) *. 100.0` | 同 | ✅ |
| **窗口定义** | `kdj_window_size` 根，**含当前根**（`w - 1` 根已结算 + 当前） | 同（`batch_window(..)` 取 idx 范围 `idx-w+1 .. idx-1` + 当前根） | ✅ |
| **摊销极值** | 缓存上一根的 `kdj_h/kdj_h_idx/kdj_l/kdj_l_idx`；`leaving_idx = working.idx - w`；**离场根是缓存极值才重扫**（`batch_window(..)`），否则只折入新根 | 同式同条件 | ✅ |
| **第一根的缓存种子** | `(working.high, working.idx, working.low, working.idx)` | 同 | ✅ |
| **K/D 种子** | `previous_k`/`previous_d` = `50.0`（无上一根时） | 同（`previous_k_value`/`previous_d_value`） | ✅ |
| **alpha** | `1.0 /. kdj_k_period` | 同 | ✅ |
| **D 的 alpha** | **与 K 同一个 alpha**（"idib wins over ibOptions: D is smoothed with the same alpha as K, not a separate 1/2"） | 同 | ✅ |
| **J** | `3.0 *. k -. 2.0 *. d` | 同 | ✅ |
| **写回顺序** | `k`/`d`/`j` **先写上 bar**，因为 **M 读这根新算的 k** | 同（代码里先 `DataBar(..working, k:, d:, j:)` 再算 M） | ✅ |
| **M 的载体** | 通用 `sma.sma(working, list, kdj_m_period, raw_of=k, carry=m, write=m)` —— **不是** `mean_of` 数组 | `sma.sma_value(k, previous.m, held, leaving_k, kdj_m_period)` | ✅ |
| **M 的离场根** | `sma` 内部取窗口外那根的 `k` | `dict.get(idx - kdj_m_period).k` | ✅ |

### 1.2 SMA 递推（glib `sma.gleam:63-96` ↔ glibe `sma.gleam`）

| 分支 | glib（`list.split(databar_list, size - 1)`） | glibe（`sma_value(..)`） | 判定 |
|---|---|---|---|
| **窗口** | `size - 1` 根已结算 + 当前根 | 同 | ✅ |
| **无已结算** | `set_mean(working, raw)` | `previous_mean = None → arriving` | ✅ |
| **不足窗口** | `held = 已结算根数`；`(held * mean_of(previous) + raw) / (held + 1)` | `held = working_databar.idx`（= 已结算根数）；同式 | ✅ |
| **窗口满** | `(size * mean_of(previous) + raw - raw_of(leaving)) / size` | 同式 | ✅ |
| **载体差异** | `mean_of(previous)` 取**上一根**的 carried mean | `archived_databar` 的 carried mean | ✅ 等价 |

⚠️ **`held` 的等价性证明**：glib 分支 2 只在"已结算 ≤ size-1"时进入，此时
`list.length(settled)` = 已结算根数 = `working_databar.idx`（序号连续）⇒ **相等**；
窗口满时两个实现都走分支 3，不用 `held` ⇒ **无差异**。

### 1.3 leaf 的结构与规则（glib `leaf.gleam` ↔ glibe `leaf.gleam`）

| 逻辑点 | glib | glibe | 判定 |
|---|---|---|---|
| **结构** | `YinLeaf(start_bar, end_bar: Option, corner_bar)` / `YangLeaf(...)` | 同（字段同名同序） | ✅ |
| **leaf law 3（死亡）** | yin：`databar.sma_tiny >. leaf.start_bar.sma_tiny` ⇒ 死 | 同式 | ✅ |
| **yang 镜像** | `sma_tiny <. start_bar.sma_tiny` ⇒ 死 | 同式 | ✅ |
| **settled 的 end** | `Some(last_bar)`（**上一根**，不是杀死它的那根） | `Some(previous_databar)` | ✅ 等价 |
| **杀死它的那根** | 归**新叶**（`YinLeaf(databar, None, databar)`） | 同 | ✅ |
| **角落移动** | `sma_tiny <. corner_bar.sma_tiny` ⇒ 角落到本根；否则角落不动；**start 永不动** | 同 | ✅ |
| **`leaf_size(..)`** | settled：`end.idx - start.idx + 1`；growing：`working.idx - start.idx + 1` | 同（待终检，见 §3） | ✅ |
| **`leaf_depth(..)`** | corner→top 的**份额**（share），"A share, not a difference" | 同（待终检） | ✅ |

### 1.4 branch 的结构与规则（glib `branch.gleam` ↔ glibe `branch.gleam`）

| 逻辑点 | glib | glibe | 判定 |
|---|---|---|---|
| **结构** | `YinBranch(start_bar, enter_bar, end_bar: Option, exit_bar: Option)` / `YangBranch(...)` | 同 | ✅ |
| **R2 互补链** | yin branch 骑 **yang** leaf | 同（glibe 的类型注释明写 "Rides yang leaves (R2)"） | ✅ |
| **无 growing branch 时** | 需 `recognised` **且** 有上一根**已结算的对极 leaf** ⇒ 新 branch：`start_bar = prev.corner_bar`、`enter_bar = databar` | 同式同字段 | ✅ |
| **有 growing branch 时** | `leaf_size(riding, databar) >= exit_size` ⇒ settled（`end_bar = riding.start_bar`、`exit_bar = databar`），否则原样保持 | 同式同字段 | ✅ |

### 1.5 CMA 递推（glib `leaf.gleam:119-159` ↔ glibe `leaf.gleam`）

| 逻辑点 | glib（`cma_recurrence`） | glibe（`leaf_cma(..)`） | 判定 |
|---|---|---|---|
| **平均的是均线不是价格** | `raw_of = b.sma_tiny` | `databar.sma_tiny` | ✅ |
| **上一根的 carried mean** | 按 leaf 极性取 `yin_leaf_cma`/`yang_leaf_cma` | 同（`cma_of_previous_bar`） | ✅ |
| **本根出生** | `start_idx == databar.idx` ⇒ `raw` | `held = 0` ⇒ `sma_tiny` | ✅ |
| **递推式** | `held = idx - start_idx`；`(prev * held + raw) / (held + 1)` | 同式 | ✅ |

⚠️ **唯一差异（不是逻辑差异）**：glib 在"有上一根"时用
`let assert Ok(previous) = list.first(...)` ⇒ 无上一根会**崩**；
glibe 用 `previous_mean = None → raw` ⇒ **不崩**（R93 §3.3 的"不崩"原则）。
⇒ **glibe 更稳健**，**逻辑等价**。

---

## 2. 结论

**已核实的五项（KDJ / SMA 递推 / leaf / branch / CMA），glibe 与 glib 的计算逻辑一致。**
⇒ **没有发现需要 fix 的逻辑差异** ⇒ **本轮没有 fix 计划**（流程的"写 issue →
定计划 → GDLTDD"在**无差异**时不启动）。

⇒ **但"没差异"只覆盖已核实的五项** —— 下面的清单**还没核**，积分用完前必须做完。

## 3. 待核清单（**下次积分优先**）

| # | 核查对象 | glib 位置 | 为什么重要 |
|---|---|---|---|
| N1 | **`branch.recognised_this_bar(..)` / `exited_branch` / `recognised_start_idx(..)`** | `branch.gleam:194-233` | branch 的**识别规则**（哪根被承认、哪根退出）——比结构更可能藏逻辑差 |
| N2 | **`bollinger` 的七条线** | glib `bollinger.gleam` | 七条线的**顺序**（音乐 staff）、`bb_multiplier` 的用法、上下轨的钳制 |
| N3 | **`leaf_depth(..)` 的份额公式** | `leaf.gleam:63+` | 份额 vs 差值；顶/角的方向（yin 顶=start、yang 顶=corner） |
| N4 | **`leaf_size(..)` 的 growing 分支** | `leaf.gleam:45-50` | growing 用 `working.idx`、settled 用 `end.idx` —— **glibe 是否也这样** |
| N5 | **管道的步序** | glib `timeframe.gleam` `databar_processing(..)` | indicator → single_bar_test → leaves → branches → strategy → archive；glibe 是否同序同义 |
| N6 | **`single_bar_test(..)`（UC-60）检查项集合** | glib `indicator.gleam` | 算术自检的**检查项**是否一致（漏一项 = 漏一个缺陷） |
| N7 | **`leaf_cma(..)` 的"上一根在同一叶内"前提** | glib `leaf.gleam:144-146` | glib 说"叶子只在结算那根被替换" ⇒ 上一根必在同一叶；glibe 若用 `archived_databar` 会不会取到**跨叶**的上一根 |

⚠️ **N7 特别值得查**：glib 的 `cma_recurrence` 用 `list.first(databar_list)`（上一根），
并靠"叶子不跨根替换"保证上一根在同一叶内。glibe 用 `archived_databar` —— **同一根**，
前提同样成立（叶子在本根出生时 `held = 0` 走 raw 分支）⇒ **推断一致，但仍要终检**。

## 4. 顺带确认（今天已做）

- **glibe 的 `DataBar` 携带全部中间状态**（`sma_*` / `sigma_n` / `sigma_mean` / `sigma_m2` /
  `k` / `d` / `j` / `m`）⇒ 今天删掉 `IndicatorState` **不损失任何逻辑**（R103）。

---

## 5. 分母保护：**实测**、真正用意、合理性，以及全仓除法点扫查

> owner 2026-12-16：*"gleam语言分母是0时，你猜猜结果是多少？需要分母保护吗？或者说
> 分母保护的真正用意是什么？合理吗？"*

### 5.1 **实测**（Erlang/OTP 29，2026-12-16）

```erlang
1.0 / 0.0   ⇒ ** badarith ** ⇒ 进程崩溃
0.0 / 0.0   ⇒ ** badarith ** ⇒ 进程崩溃
```

⇒ **Erlang 的 `/` 不是 IEEE 的 Infinity —— 除零直接抛 `badarith`。**
Gleam 的 `/.` 编译成 Erlang 的 `/` ⇒ **Gleam 里浮点除零 = 崩溃**（不是 Inf，不是 NaN）。

⇒ **分母保护的第一层用意（防崩溃）是必需的**，不是风格偏好。

### 5.2 **真正用意**（比"防除零"更深一层）

glib `kdj.gleam:29-33` 说得很准：

> *"A flat window is not an error — RSV is the conventional neutral 50,
> **the defined value of an undefined quotient** (idib), not an invented default."*

⇒ **真正用意 = 给"商无定义"一个定义值**：
窗口全平（`highest == lowest`）时 RSV 无定义 ⇒ **定义为中性 50**。
这是**语义裁决**（idib 的定义），**不是**发明的默认值 ⇒ **"平 ⇒ 50" 本身合理**：
中性值不引入方向性偏差。

### 5.3 **可疑的是那个阈值 `0.0001`，不是"保护"这件事**

| 判据 | 说的是什么 |
|---|---|
| **防崩溃真正需要的** | 分母 **恰好为 0** ⇒ 判 `highest == lowest` 就够 |
| **代码里用的** | `highest -. lowest <=. 0.0001` ⇒ 把"**接近**平"也算平 |
| **问题** | `0.0001` 是**绝对阈值**，与尺度无关：价格 0.01 的资产上它是 **1%** 的差（不小），价格 1000 的是 **0.00001%**（可忽略）⇒ **同一个阈值在不同资产上含义不同** |
| **更严谨的两种写法** | ① 精确判 `highest == lowest`（只防崩溃，语义上"接近平"仍按公式算）② 相对判据 `highest -. lowest <=. 0.0001 *. highest`（与尺度无关） |

⇒ ⚠️ **这是 glib 的数值逻辑** ⇒ R42（glibe = 抄 glib + **owner 修正**）⇒
**改它要 owner 点头** ⇒ 本 issue 只登记，**不改**。

### 5.4 **全仓除法点扫查**（补课铁律：扫全类，不只查被点名的那一处）

12 个 `/` 的点，分母能否为 0：

| 位置 | 分母 | 能否为 0 | 判定 |
|---|---|---|---|
| `kdj.gleam:177` | `kdj_h -. kdj_l` | **会** | ✅ **有保护**（`<= 0.0001`） |
| `leaf.gleam:116` | `start_bar.sma_tiny` | ⚠️ **会**（`sma_tiny` 出生值 0.0） | ❌ **无保护** |
| `leaf.gleam:121` | `corner_bar.sma_tiny` | ⚠️ **会** | ❌ **无保护** |
| `move.gleam:85` | `from_sma_tiny` | ⚠️ **会** | ❌ 无保护 |
| `move.gleam:87` | `duration` | ⚠️ 会（duration=0） | ❌ 无保护 |
| `bollinger.gleam:123` | `sigma_state.0`（n） | ⚠️ n=0 | ⚠️ 不可达（该分支要求 `n >= window`） |
| `bollinger.gleam:215` | `next`（n-1） | ⚠️ n=1 ⇒ 0 | ✅ **不可达**（remove 只在 `n > window` 时发生 ⇒ n ≥ 2） |
| `bollinger.gleam:200` | `next`（n+1） | ❌ | ✅ |
| `leaf.gleam:181` | `held + 1` | ❌ | ✅ |
| `sma.gleam:124` | `held + 1` | ❌ | ✅ |
| `sma.gleam:134` | `window` | ⚠️ 配置为 0 | ⚠️ 配置错误类 |
| `kdj.gleam:96` | `kdj_k_period` | ⚠️ 配置为 0 | ⚠️ 配置错误类 |

⇒ **`leaf_depth(..)`（`leaf.gleam:116/121`）是真正的风险点**：
分母是 `sma_tiny`，而 `DataBar` 出生时 `sma_tiny = 0.0`
⇒ **在指标算出来之前调用 `leaf_depth(..)` ⇒ `badarith` 崩溃**。
⇒ **它与 glib 逐行一致**（`glib/src/glib/leaf.gleam:63-70` 同样没有保护）
⇒ **不是 glibe 的偏差，是继承的洞** ⇒ 需要 owner 裁决怎么补（保护值？还是保证调用时序？）。

### 5.5 **待 owner 裁决（两项，不自己动）**

| # | 事项 | 我的建议 |
|---|---|---|
| D1 | **RSV 的阈值**：`0.0001`（绝对）→ 精确判等 或 相对判据 | 建议**相对判据**（与尺度无关）；但这是 glib 的数值逻辑，需 owner 点头 |
| D2 | **`leaf_depth(..)` 的除零**：分母 `sma_tiny` 可为 0 | 建议**保护**（份额无定义时给 0.0 或 1.0，需 owner 定语义）；或保证只在指标算完后调用 |

⇒ 这两项**都不是"glibe 与 glib 的逻辑偏差"**，而是**共同的缺陷**（除 D1 的阈值选择外）。

---

## 6. 分母保护：**更正** —— Gleam 里除以 0 返回 0.0（owner 2026-12-16 的指正）

> owner 逐字：*"gleam允许分母为0，官方文档有。"*

### 6.1 **我错了：我只测了 Erlang 层**

**实测（本项目实际用的 `gleam_stdlib 1.0.5`，Gleam 1.19.2 / OTP 29）**：

| 表达式 | 结果 |
|---|---|
| `1.0 /. 0.0` | **0.0** |
| `0.0 /. 0.0` | **0.0** |
| `-1.0 /. 0.0` | **0.0** |
| `5.0 /. 2.0` | 2.5 |

**官方文档**（`gleam_stdlib` `gleam/float` §"Division by zero"）：

> *"Gleam runs on the Erlang virtual machine, which does not follow the IEEE 754
> standard for floating point arithmetic and does not have an `Infinity` value.
> **In Erlang division by zero results in a crash, however Gleam does not have
> partial functions and operators in core so instead division by zero returns
> zero**, a behaviour taken from Pony, Coq, and Lean."*

⇒ **Gleam 的 `/.' 不编译成 Erlang 的 `/`** ⇒ 它有专门处理 ⇒ **除零返回 0.0**。
⇒ 我先测了 `erl -eval '1.0/0.0'`（⇒ `badarith`）就下了结论 —— **测错了层**。

### 6.2 **§5 的结论作废，并被推翻**

| §5 写的（**错**） | 更正后 |
|---|---|
| "Gleam 里浮点除零 = 崩溃（`badarith`）" | ❌ **作废** ⇒ 返回 **0.0** |
| "分母保护的第一层用意（防崩溃）是必需的" | ❌ **作废** ⇒ **Gleam 不崩**，没有"必需"这层 |
| "`leaf_depth(..)` 无保护 ⇒ `badarith` 崩溃风险" | ❌ **作废** ⇒ 它返回 0.0（**语义**可疑，但不是崩溃） |
| "`move.gleam:85` 同样" | ❌ 同上 |

⇒ **分母保护的"真正用意"现在只剩一层，就是 owner 问的那层：**
**给"商无定义"一个定义值。**
⇒ 而 **`0.0001` 这个绝对阈值因此更可疑了** —— 它**不再有任何兜底必要性**，
纯粹是语义选择，而它**与尺度无关**（价格 0.01 的资产上 0.0001 是 1%；价格 1000 的是 0.00001%）。

### 6.3 **Gleam 给的正解：`float.divide` 返回 `Result`**

同一份官方文档：

> *"Returns division of the inputs as a `Result`."*
> `float.divide(1.0, 0.0) == Error(Nil)`

⇒ **Gleam 语言本身提供了"除零是可检查的"这条路** ⇒ 不需要魔法阈值：

```gleam
case float.divide(close -. kdj_l, kdj_h -. kdj_l) {
  Ok(value) -> value *. 100.0
  Error(_) -> 50.0   // 商无定义 ⇒ 中性 50（idib 的定义值）
}
```

⇒ **这样**：① **阈值消失**（不再有"接近平"的尺度问题）
② **语义精确**（只有**真的**除零才走中性值）
③ **与 Gleam 的 `Result` 风格一致**（R13 闭集用类型表达状态）

⇒ ⭐ **这才是"分母保护的真正用意"在 Gleam 里的正确实现方式**：
**不是猜一个阈值，是问一次"这个商有没有定义"。**

### 6.4 **待 owner 裁决（D1，更正后）**

| 事项 | 现状（glib 与 glibe 相同） | 建议 | 需 owner |
|---|---|---|---|
| **D1** | RSV：`highest -. lowest <=. 0.0001 ⇒ 50.0`（**绝对阈值**） | 改用 `float.divide` 的 `Result`：真除零 ⇒ 50；否则照公式 ⇒ **阈值消失** | ✅ 要（改 glib 的数值逻辑，R42） |
| **D2** | `leaf_depth(..)`：分母 `sma_tiny` 为 0 ⇒ **份额变成 0.0**（不崩，但语义可疑） | 份额无定义时的取值要 owner 定（0.0 / 1.0 / `Result`） | ✅ 要 |

⚠️ **D2 不是崩溃问题**（我 §5 写错了）—— 是**语义问题**：
`sma_tiny` 为 0 的那根 bar 上，"深度份额"算出来是 0.0，与"深度真的是 0"**无法区分**。

### 6.5 **一条要进记忆的语言事实**

**Gleam 的浮点除零返回 0.0（不崩溃）**；Erlang 的 `/` 才是 `badarith`。
⇒ 两者**必须分别实测** —— 测 Erlang 推 Gleam 会得到相反结论。
⇒ 需要"除零可检查"时用 **`float.divide` → `Result`**。

### 6.6 **D1 已执行**（owner 2026-12-16：*"已经冻结的项目glib也可以犯错，所以你按照正确的去做就对了"*）

⇒ **不再等裁决，直接按 Gleam 的正确语义做** —— 前提是**能说清"正确"是什么**。

**RSV 的分母守卫：从魔法阈值改成"这个商有没有定义"**

```gleam
// 旧（glib 的做法，绝对阈值）
case kdj_h -. kdj_l <=. 0.0001 {
  True -> 50.0
  False -> { close -. kdj_l } /. { kdj_h -. kdj_l } *. 100.0
}

// 新（Gleam 的正确做法）
case float.divide(close -. kdj_l, kdj_h -. kdj_l) {
  Ok(quotient) -> quotient *. 100.0
  Error(_) -> 50.0
}
```

**为什么新写法是安全的**（这是必须证明的部分，不是"看起来更优雅"）：
`close` 恒在 `[kdj_l, kdj_h]` 内（两者是窗口的 min/max，而窗口**含当前根**）
⇒ **商恒在 [0,1] ⇒ RSV 恒在 [0,100]** ⇒ **分母再小也不会溢出** ⇒ 截断阈值从来不需要。

**GDLTDD**：`test/kdj_rsv_test.gleam`（4 个断言）
| 测试 | 钉什么 | RED 时的表现 |
|---|---|---|
| `a_flat_window_gives_the_neutral_fifty_test` | 真除零 ⇒ 50（idib 的定义值） | 绿 |
| `a_nearly_flat_window_still_divides_test` | **极小但非零 ⇒ 照公式**（2^-20 宽的窗口 ⇒ 25.0） | ❌ **红**（旧代码给 50.0） |
| `an_ordinary_window_is_unchanged_test` | 普通窗口不变 | 绿 |
| `the_quotient_stays_inside_zero_to_one_hundred_test` | 商恒在 [0,100] | 绿 |

⚠️ 测试数值用 **2 的幂**（`0.00000095367431640625` = 2^-20）⇒ **二进制精确** ⇒
断言的是**值**，不是舍入（第一版用 `0.0000125` 得出 `25.00000000088818`，改用精确值）。

⇒ **166 passed**（162 + 4），五门禁 0，WAE 9（= 基线）。

⚠️ **这是 glibe 第一次故意与 glib 不同** —— R42 说 glibe = 抄 glib + **owner 修正**，
这一次修正的依据是 owner 2026-12-16 的两句逐字（*"gleam允许分母为0，官方文档有"* +
*"已经冻结的项目glib也可以犯错，所以你按照正确的去做就对了"*）。

### 6.7 **一条新规则（owner 2026-12-16，逐字，写进 RULINGS）**

> *"你完全不需要担心erlang语言的规则。gleam编译会解决，不需要你操心。已经冻结的
> 项目glib也可以犯错，所以你按照正确的去做就对了。"*

**三条含义**：
1. **只按 Gleam 的规则推理** ⇒ 不要把 Erlang 的语义当 Gleam 的语义
   （我 12-16 测了 Erlang 的 `/` 就下结论，方向正好相反）。
2. **glib 是冻结的、可以犯错** ⇒ **不必复制 glib 的错** ⇒ 按"正确的"做，
   **且只要能说清"正确"是什么，就不必等裁决**。
3. ⇒ **例外**：改动必须**可证**（像 RSV 那样要能证明"商恒在 [0,100]"），
   **不是**"我觉得更好"。
### §7 — 待核清单 N1–N7 的结论（2026-12-18，逐项与 glib 对照）

owner 2026-12-16 指令：*"对比 glib kdj等指标计算方法，branch leaf 结构定义方法，从计算逻辑上看，glibe目前的实现，在逻辑上而不是代码一一对应上，是否正确。"*

**结论：七项里六项逻辑完全一致，一项（`leaf_depth` 的数值形态）不是 owner 的。**
**⇒ 没有发现逻辑偏差 ⇒ 没有 fix 计划。** 唯一待 owner 一句话的是 `leaf_depth` 的数值形态。

| # | 待核项 | glib | glibe | 判定 |
|---|---|---|---|---|
| **N1** | `recognised_this_bar` | `enter_bar(b).idx == idx`（`branch.gleam:255-260`） | 同样读 `enter_bar.idx` 与 `idx` 比较（`branch.gleam:201-209`） | ✅ **一致** |
| **N2** | `exited_branch` | 从 `yang_branch_list` 取**头**，看它的 `exit_bar.idx == idx`（`branch.gleam:267-283`） | 从 `yang_branch_dict` 用 **exit bar 本身作 key** 查（`timeframe.gleam:870-874`） | ✅ **逻辑等价**（同一根 bar 只可能一支 yang branch 结束 ⇒ "最新结束的"就是它；owner 2026-12-05 裁决把 list 头换成 dict key） |
| **N3** | Bollinger 七条线 | `band(bb_m, sigma, width)`：`u3 = m + w·σ`、`l3 = m − w·σ`（`l3 ≤ 0` ⇒ `m · band_floor_ratio`）、`u2 = .618·u3 + .382·m`、`u1 = .382·u3 + .618·m`、`l1 = .382·l3 + .618·m`、`l2 = .618·l3 + .382·m`（`bollinger.gleam:199-225`） | 逐项相同（`bollinger.gleam:141-167`）；`write_band` 写回七个字段 + σ 三件（`bollinger.gleam:171-189`），与 glib `set_bband`（`bollinger.gleam:232-246`）同 | ✅ **一致**（只有返回形态不同：glib 用 `Band` record，glibe 用 7 元 tuple —— **形态问题见 §8，不是逻辑问题**） |
| **N4** | `leaf_depth` 的份额公式 | `(start.sma_tiny − corner.sma_tiny) / start.sma_tiny`（`leaf.gleam:63-68`） | 相同 | ⚠️ **数值逻辑一致，但形态不是 owner 的**（owner 只问 *"how 'deep' they are? (corner to top)"*；"份额"是 AI 的选择）⇒ **待 owner 一句话**（份额 vs 差值） |
| **N5** | `leaf_size` 的 growing 分支 | `end_bar` 有 ⇒ `end.idx − start.idx + 1`；无 ⇒ `databar.idx − start.idx + 1`（`leaf.gleam:45-50`） | 相同（`leaf.gleam:89-102`） | ✅ **一致** |
| **N6** | 管道步序 | `databar_processing`：`working_databar` 放手里 → `indicator.compute_bar` → **UC-60 bar_admitted** → `leaves` → `branches` → `strategy` → `working_databar_archived`（`timeframe.gleam:351-462`） | `databar_processing`：`indicator` → `bar_admitted` → `leaves` → `branches` → `strategy`（`timeframe.gleam:364-368`）；**`working_databar_archived` 移出到顶层管道第三步**（owner 2026-12-11 伪代码，R95） | ✅ **一致**（归档位置的差异是 **owner 裁决**，不是偏差） |
| **N7** | `single_bar_test` 的检查项 | 六个相邻对：`l3≤l2`、`l2≤l1`、`l1≤m`、`m≤u1`、`u1≤u2`、`u2≤u3`；第一个不满足即 `BandOutOfOrder(lower, upper, idx)`（`indicator.gleam:84-103`） | 逐项相同（`indicator.gleam:63-76`） | ✅ **一致** |

**另附：CMA 的"上一根同叶内"前提** —— 已核 ✅

`leaf_cma` 的 `held = working_databar.idx − leaf.start_bar.idx`：
- `held = 0` ⇒ 叶子**本根出生** ⇒ 用自己的 `sma_tiny`，**不读上一根** ⇒ 前提自动成立；
- `held > 0` ⇒ 叶子从更早开始 ⇒ 上一根必然在同一片叶子里（叶子不会无理由消失）⇒ 上一根的同极性 CMA 是对的。

glib 同一形态（`leaf.gleam` 的 `cma_recurrence`，`held = idx − start_idx`），**两边一致**。
⇒ 这个前提**不是漏洞，是结构保证**。

### §7.1 一条需要注意的**顺序依赖**（不是缺陷，是必须记住的约束）

`strategy` 步用 `dict.get(timeframe.yang_branch_dict, working_databar)` 判退出
（`timeframe.gleam:870-874`），而那张 dict 的**键就是 exit bar 本身**（`timeframe.gleam:820-827`）⇒
**命中靠结构相等** ⇒ `strategy` 读它时，`working_databar` 必须**还是 `branches` 步写键时的那个值**。

**当前成立**：`branches` 步不改 `working_databar`（它只写 leaf/branch 字段），`strategy` 在它之后、
且在写 `signal` **之前**读 ⇒ 命中。
⇒ **若将来有人在 `strategy` 之前改动 `working_databar`，退出判定会静默失效** ⇒
这条顺序依赖应当有注释守护（**待做，不在本次**）。
