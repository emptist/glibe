# ISSUE — `DataBarPlus` 把指标折进 `Dict(IndicatorKey, Float)` 的实测（2026-12-06）

## owner 的问题（原话）

> 如果采用这种组装方法，还是效率很低，计算很慢，那么我们再走一步，修改 Databar 这个type，
> 技术指标不平摊开了，而是就直接用Dict来装所有指标，
> `pub type DataBarPlus { Databar(date:..., open: Float, ...close:Float, indicator: Dict(IndicatorKey, Float), signal:Signal}`
> 组装这一步不就更简单了？调用的时候也不复杂，`databar.indicator.Sma_tiny`,
> 就是用类型名首字母大写看起来有点特别

补充澄清（同轮）：**这两个 type 都来自那段对话**，不是 owner 自创、也不是我的设计：

> the two types are all from the conversation, while
> `pub type IndicatorKey { Sma_tiny K D ... }`

本 issue 只实测与记录，**不改 `src/`**。所有结论标注来源：编译器 / 计时 / 裁决条款。

## 一、调用写法：`bar.indicator.Sma_tiny` 在 Gleam 不成立

隔离工程 `/tmp/dictbar-probe`（Gleam 1.19.2 / OTP 29），把对话里的 shape 原样搬进去：

```gleam
pub type IndicatorKey { SmaTiny SmaSmall }
pub type DataBarPlus { DataBarPlus(open: Float, close: Float, indicator: Dict(IndicatorKey, Float)) }
pub fn read_via_dot(bar: DataBarPlus) -> Float { bar.indicator.SmaTiny }
```

`gleam check` 实测：

```
error: Unknown record field
   ┌─ src/dictbar_probe.gleam:26:17
26 │   bar.indicator.SmaTiny
   │                 ^^^^^^^ This field does not exist
The value being accessed has this type: Dict(IndicatorKey, Float)
It does not have any fields.
```

原因（core §3，`docs/gleam-thinking-core-to-memory.md:118`）：**`Dict` 没有字面量、不能模式匹配、没有字段**。`record.field` 只对 custom type 生效。
字段访问 `bar.indicator` 合法（它确实是记录字段），但 `.SmaTiny` 不是字段 —— 那是 key。

正确的读法是 `dict.get(bar.indicator, IndicatorKeySmaTiny)`，返回 **`Result(Float, Nil)`**。
所以每次调用都要 `case` 拆 Result，或用 `let assert Ok(v)`（core §7：libraries 里 `let assert` = panic，禁止）。
**dict 方案没有让调用变简单，反而把「字段直读」变成「可选读取 + 拆 Result」。**

## 二、构造子命名：`Sma_tiny` 编译不过

把对话里的 `IndicatorKey` 原样搬进去：

```gleam
pub type IndicatorKey { Sma_tiny K D }
```

`gleam check` 实测：

```
error: Invalid type variant name
3 │   Sma_tiny
  │   ^^^^^^^^ This is not a valid type variant name
Hint: Type variant names start with an uppercase letter and contain only
lowercase letters, numbers, and uppercase letters. Try: SmaTiny
```

- **`Sma_tiny`（下划线）在 Gleam 里是硬编译错误**，不存在「首字母大写看起来有点特别」的取舍余地 —— 只能是 `SmaTiny`。
- `K` / `D` 单独看语法合法（一个大写字母），但按 **R21**（`docs/RULINGS.md`：「构造子 = 类型名前缀 + 用英文写全的值」，`D1`/`H1` 这类被明令禁止）应写成 `IndicatorKeySmaTiny` / `IndicatorKeyK` / `IndicatorKeyD`。裸 `K` / `D` 违反 R21，正是当年 `D1`/`H1` 的同一类错误。

## 三、组装与读取成本实测

 Gleam 的 `Dict` 在 Erlang 上就是 `maps`（stdlib `dict.gleam:184-195` 的 `insert` → `@external(erlang,"maps","put")`），
 所以对照是 **18× `maps:put` + 小 record** vs **一次 26-word tuple 构造**，读侧是 **`maps:get`** vs **`element/2`**。

纯 Erlang 计时 `erlang:monotonic_time(microsecond)`，预热 1000 次，键表在计时外预建（第一版探针把 `lists:seq` 放在计时内，不公平，已废弃重测）：

| N | 流末组装 平摊 26-tuple | 流末组装 dict(18)+小record | 读 18 项 element/2 | 读 18 项 maps:get |
|---|---|---|---|---|
| 20,000 | 3,770 µs | 18,032 µs (**4.78× 慢**) | 1,028 µs | 6,703 µs (**6.52× 慢**) |
| 100,000 | 18,666 µs | 85,648 µs (**4.59× 慢**) | 6,166 µs | 36,469 µs (**5.91× 慢**) |

比值与样本量无关（线性）。**dict 方案在组装和读取两端都更慢，不是更快。**

## 四、为什么不解决原问题

`ISSUE-2026-12-06-perf-state-dict.md` 已实测：原瓶颈是 `compute_bar` 每 bar **8 次 26-field record copy**，
流末一次性组装把它降到 **1 次**，隔离对照提升 **27–31×**。
R92 的「每指标一个 dict」再省掉大 `databar_dict` 的过程状态存取成本。

`DataBarPlus` 方案：
- 不改这 8 次 copy 的根本 —— 它改的是**结果的存放容器**，而 8 次 copy 发生在**计算过程中**；
- 在流末额外增加 18 次 `maps:put`（组装 4.6–4.8× 变慢）；
- 在下游额外增加 `Result` 拆包（读 5.9–6.5× 变慢，全仓 37 处字段直读要改）。

所以它**不是** R92 的加速版，而是把 R92 省下的再花掉一部分。

## 五、它唯一成立的地方（诚实记录）

owner 的判断里正确的部分：**18 个指标结果值全是 `Float`** —— 5 SMA + 7 BB + 4 KDJ（k/d/j/m）
+ 2 leaf CMA，见 `databar.gleam:86-169`；这正是本实测用的 18 个 key。
（过程状态 `sigma_n` / `kdj_h_idx` / `kdj_l_idx` 是 `Int`，按 R92 留在各自的 dict 里，不进结果 dict。）
所以 `Dict(IndicatorKey, Float)` **类型上合法**，不像过程状态那样含 `Int`。
若需求是「指标集合在运行时开放可扩展」或「要泛型遍历全部指标」，dict 才有结构性优势 ——
但 glib 的指标是所有者冻结的闭集（core §0 / R13：闭集用 custom type），且所有消费者都按名字直读具体字段。
闭集 + 具名消费 = record 字段胜出。

## 六、结论 / owner 裁定（2026-12-06）

**owner 原话（同轮后续）：** *"perhaps it's not good: gleam dict has to use get,
dict.get(Sma_tiny), so it is not as good as flatten type Databar, which looks
better in code"* —— owner 据此否定 `DataBarPlus`，维持平摊 `DataBar`。
其给出的理由是 `get` vs 字段直读的代码观感；机制层面对应 core §2：
**字段直读是 total（编译期保证存在），`dict.get` 是 partial（`Result` 要拆包）** ——
平摊可让「指标缺失」不可构造，dict 可以构造出来，于是每个读者都要兜底。

1. **调用 `bar.indicator.Sma_tiny` 不可编译**（Dict 无字段）；正确写法是 `dict.get(...) -> Result`，调用更麻烦。
2. **`Sma_tiny` 不可编译**（构造子禁下划线）；按 R21 应为 `IndicatorKeySmaTiny`。对话里的 type 原样不能用。
3. **组装 4.6–4.8× 慢、读取 5.9–6.5× 慢**，实测数据如上。
4. **不建议**以 `DataBarPlus` 取代 R92 的流末组装。R92 方向不变。
5. 本 issue 只实测，零 `src/` 改动。owner 已裁定否定本方案（见本节开头原话），`DataBar` 保持平摊。

*状态：实测完成，owner 已裁定否决，零 `src/` 改动。*
