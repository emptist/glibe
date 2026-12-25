# Batch 3（Bollinger）施工单 —— 2026-12-25 凌晨

> ⚠ **本施工单的 G1-G5 已被 owner 2026-12-25 下午的判词取代 ⇒ 以
> `docs/ISSUE-2026-12-15-metric-layer-detour.md` **§11** 为准。**
> owner 说：*"records 不整个拿来用，去拆分掉，才会导致这一堆狗屎"* ⇒
> **`sigma_stream` 不改名加参数，而是整个重写成 `bollinger.band(working, archived, dict, settings)`；
> `Band` 不建（建了就要立刻拆进 bar）；`settings` 整个传进来（不是拆成三个标量）。**
> 本文件保留作"那天的核实记录"（F1-F12 的实测与 G4 仍然有用）。

> **给下一个会话的 space-bunny**：这一份是 **batch 3 的开工单**，不是历史。
> 上游：`docs/HANDOVER-2026-12-24-metric-layer.md` §4（照它执行）+
> `docs/ISSUE-2026-12-15-metric-layer-detour.md` §10.10（RED 该钉什么）。
> **本轮（2026-12-25 01:37-01:50）没有改任何生产代码**，只做了核实 + 落纸。
> 权威顺序不变：**owner 的话 > `docs/RULINGS.md` > 本文件 > 我的推断**。

---

## 0. 一句话现状

**batch 3 的规格有 5 个缺口，其中 G1（目标签名少一个参数）不解决就写不出 RED。**
G1-G3 是本轮实测出来的（都带行号，可核）；G4 是**别处已经丢了一样东西**，
G5 是**别处把一句话说过头了**。**下一个动作：裁决 G1，然后写 RED。**

---

## 1. 本轮实测到的事实（全部可核，行号是 2026-12-25 的）

| # | 事实 | 出处 |
|---|---|---|
| **F1** | glib 的 `Band` = `Band(bb_m, bb_u3, bb_u2, bb_u1, bb_l1, bb_l2, bb_l3, bb_sigma)` —— **8 个字段** | `glib/src/glib/bollinger.gleam:51-62` |
| **F2** | glib 的 `SigmaState` = `SigmaState(n: Int, mean: Float, m2: Float)` | 同上 `:69-71` |
| **F3** | glib 的 `sigma_add(s: SigmaState, x: Float) -> SigmaState` / `sigma_remove(s, x)` —— **收 record，不是 4 个裸数字** | 同上 `:123` / `:132` |
| **F4** | glib 的 `sigma(working, databar_list, settings) -> #(Float, SigmaState)`；`band(bb_m, sigma, width) -> Band`；`set_bband(working, band, state) -> DataBar` —— **三段**，不是一个函数 | 同上 `:160` / `:199` / `:232` |
| **F5** | glib 的 `DataBar` **没有** `bb_sigma` 字段；`set_bband` 也不写它 —— **`Band.bb_sigma` 在 glib 里是死字段**（全仓 grep 只有 `bollinger.gleam:60` 定义与 `:223` 赋值两处） | `glib/src/glib/databar.gleam:46-57`（无 bb_sigma）+ grep |
| **F6** | glib 的离场根 = `list.drop(databar_list, size - 1) |> list.first`（newest-first 往回数第 `size` 根）≡ glibe 的 `dict.get(dict, working.idx - window_size)` —— **两者口径一致，不用改** | glib `:173` / glibe `bollinger.gleam:60` |
| **F7** | glib 的减法条件是 **`prev.n >= size`**（用**加之前**的 n），glibe 的 `sigma_value` 同样用旧 `sigma_n` —— **一致** | glib `:171` / glibe `:102` |
| **F8** | glibe 现有 `band()` 的返回顺序 = `(bb_m, bb_u3, bb_l3, bb_u2, bb_u1, bb_l1, bb_l2)`；`write_band` 按位置取 `.2→bb_l3, .3→bb_u2, .4→bb_u1, .5→bb_l1, .6→bb_l2` —— 与 glib 的**字段名**语义一致（u2=0.618u3+0.382m，u1=0.382u3+0.618m，l1=0.382l3+0.618m，l2=0.618l3+0.382m） | `src/glibe/bollinger.gleam:141-167` / `:171-189` |
| **F9** | glibe `DataBar` 已有 `sigma_n` / `sigma_mean` / `sigma_m2` 三个字段 ⇒ **`SigmaState` 的读者就是 bollinger 模块自己**（状态落在 bar 上），它只是"算术中间态" | `src/glibe/databar.gleam:135-139` |
| **F10** | glib 的 `sma` 是**一个**函数，签名 `(working, databar_list, size, raw_of, mean_of, set_mean) -> DataBar` —— 三个函数参数；glib `sma.gleam:6-7` 那句 "only three places a name becomes a field" 是**glib 的注释，不是 owner 的话**（F4 的原始出处，别再挂 owner 的名字） | `glib/src/glib/sma.gleam:60-67` / `:6-7` |
| **F11** | `test/glibe/bollinger_step_test.gleam` **已存在**，形态正确（端到端走 `timeframe.calc_bb`，断言 bar 字段），有可复用的 `bar_with_five_smas` / `settings_using` | `test/glibe/bollinger_step_test.gleam` |
| **F12** | 基线：**166 passed · 五门禁 0 · WAE 9**（本轮实测 `gleam test` = 166 passed, no failures） | 实测 |

---

## 2. 五个规格缺口（**下一个会话要处理的就是这些**）

### G1 —— ⚠ **最要紧**：目标签名缺 `bb_m`，与 §10.10 的 RED 期望**自相矛盾**

- `HANDOVER §4.3` 给的目标签名：
  `sigma_stream(working_databar, archived_databar, databar_dict, window_size, width) -> DataBar`
  —— **没有中轨 `bb_m`**。
- 但 `ISSUE §10.10` 的 RED 期望写着 *"centre=10, σ=0, width=2"*、*"centre=1.0, σ=2.0, width=1.0"* ——
  **测试要指定 centre，而 centre 不在签名里 ⇒ 写不出来。**
- 根因：**中轨是 `timeframe.calc_bb` 里就地展开的 `case settings.sma_for_bbm` 的结果**
  （owner 2026-12-12 逐字定的"鼻子底下"，R100 §3），它**必须**以某种方式进到
  写七条线的那一步。

**我的倾向（不是裁决，是建议）**：
`sigma_stream` **收 `bb_m: Float` 参数**，签名变成

```gleam
pub fn sigma_stream(
  working_databar: DataBar,
  archived_databar: Option(DataBar),
  databar_dict: Dict(Int, DataBar),
  window_size: Int,
  bb_m: Float,
  width: Float,
) -> DataBar
```

理由：
1. **单一入口**：七条线 + σ 状态**都在**这一个入口上被钉住，测试只调一个函数。
2. **`calc_bb` 的 case 不动**（owner 定死的就地展开照旧），case 的结果 `(bb_m, bb_window)`
   直接传进去 —— case 仍在 timeframe 层，**没有**翻译层回到 bollinger。
3. **P7 已裁决**：收 1–2 个裸 Float 不算病（glib 的 `band(bb_m, sigma, width)` 同样收三个裸 Float）。
   病是"把完整 type 的字段摊平成一串"，不是"参数里不能有数字"。
4. 另一条路（**不推荐**）：`sigma_stream` 只管 σ 状态、七条线留在 `calc_bb` 里写 ⇒
   两个入口、两个 bar 重建 ⇒ **正是 owner 骂过的"绕"**，且违背 R101 §5"一个指标 = 一个函数"。

⚠ **若 owner 否掉这个参数**：那就必须改成"σ 与 band 两段"，
并把 `Band` 做成模块内的中间态（不外露）—— **代价：七条线的 RED 要走 `calc_bb` 而不是 `sigma_stream`**。

### G2 —— `Band` 要不要 `bb_sigma`？**我实测的结论：不要**

F5：`Band.bb_sigma` 在 **glib 里也是死字段**（glib 的 `DataBar` 没有它，`set_bband` 也不写，
全仓无读者）。R105 的两条判据分开用：
① 形态是 owner 说的吗？—— glib 的形状是（抄 glib = R42）；
② **这个读者存在吗？—— 不存在**（glib 自己都没有）。
⇒ **glibe 的 `Band` 只放写回 bar 的七条线**：`Band(bb_m, bb_u3, bb_u2, bb_u1, bb_l1, bb_l2, bb_l3)`。
（字段**顺序照 glib**，但**按名字写**、不按位置搬 —— 见 P1。）

### G3 —— ISSUE §10.3 把 `Band` 的字段顺序**抄错了**

- ISSUE `:460` 写的是 `Band(bb_m, bb_u3, bb_l2, bb_l1, bb_u1, bb_u2, bb_l3, bb_sigma)`；
- **glib 实况（F1）** 是 `bb_m, bb_u3, bb_u2, bb_u1, bb_l1, bb_l2, bb_l3, bb_sigma`。
- `HANDOVER §4.3` 与 `P1` **是对的**，**ISSUE §10.3 那行是笔误** ⇒ 下一轮顺手改正 ISSUE 那一行
  （它是 12-24 我自己写的段落，不是 owner 的逐字，改它不违 R102.1）。
- ⇒ **P1 这个坑是真的**（两处顺序不同），按字段名写就绕开了。

### G4 —— ⚠ **别处已经丢了一样东西**：`test/glibe/sma_step_test.gleam` 现在是**空文件**

- 该文件**实测只有 1 行（一个换行）** ⇒ **手算基准 10/15/25 不在里面了**。
- 丢在 commit `387ffd8`（"refactor(21-03): retire the sma black-box chain"）——
  它的 diff 把 162 行删成 1 行**空文件**，而**它自己的 commit message 写着**
  *"the baseline is now the HAND-COMPUTED mean (10 / 15 / 25), written out in the test's own comment"*
  ⇒ **commit message 与实际不符**：不是"换成手算基准"，是**把文件清空了**。
- 后果：`test/sma_stream_test.gleam:15` 的注释仍在指
  *"the INDEPENDENT check is `test/glibe/sma_step_test.gleam`, which pins … HAND-COMPUTED means (10 / 15 / 25)"*
  ⇒ **它指向一个空文件**。
- ⇒ **独立的数值基准在 glibe 里现在不存在了**（`test/timeframe_steps_test.gleam` 的 25.0 / 30.0 那些
  是端到端 `indicator` 的断言，不是"手算 vs 递推"的双层对照）。
- **处置**：batch 4（SMA）**必须重建**这个手算基准文件
  （形状照 `test/kdj_step_test.gleam`：只调入口、断言 bar 字段、基准手算）。
  **本轮不修**（不混进 batch 3 的 commit）—— 但**不许再让注释指向空文件**。

### G5 —— `HANDOVER §4.3` 说"照 glib"时，**glib 其实不是那样**

F4：glib 是**三段**（`sigma` → `band` → `set_bband`），**不是一个函数**。
"一个入口"来自 **R101 §5**（"一个指标 = 一个函数"），**不是** glib 的函数划分。
⇒ 下一会话别把"照 glib"当成"照 glib 的函数个数"：
**照 glib 的是数据形状**（`SigmaState` / `Band` 两个 record + `sigma_add`/`sigma_remove` 收 record），
**入口数按 R101 §5 收敛成一个**。
（这一条建议也补进 HANDOVER §4.3，省得下个会话又去"对齐 glib 的三段"。）

---

## 3. 目标形态（**G1 采纳后**；`SigmaState` / `Band` 字段名照 glib，值照 glib 的算术）

```gleam
// glibe/src/glibe/bollinger.gleam
pub type SigmaState {
  SigmaState(sigma_n: Int, sigma_mean: Float, sigma_m2: Float)
}

pub type Band {
  Band(bb_m: Float, bb_u3: Float, bb_u2: Float, bb_u1: Float,
       bb_l1: Float, bb_l2: Float, bb_l3: Float)
}

/// ONE entrance: takes the bar, the previous bar, the settled bars, the
/// window, the centre and the width — hands back the FINISHED bar.
pub fn sigma_stream(
  working_databar: DataBar,
  archived_databar: Option(DataBar),
  databar_dict: Dict(Int, DataBar),
  window_size: Int,
  bb_m: Float,
  width: Float,
) -> DataBar
```

**要删的**（glibe 现状 → glib 的形状）：

| 现状 | 处置 |
|---|---|
| `bollinger.gleam:92` `sigma_value(close, sigma_n, sigma_mean, sigma_m2, leaving_close, window_size)` | **删**（6 个裸数字），算术内联进 `sigma_stream` |
| `bollinger.gleam:141` `band(bb_m, sigma, width) -> #(Float × 7)` | **删**（7 元 tuple），改 `Band` record |
| `bollinger.gleam:171` `write_band(databar, lines: tuple, sigma_state: tuple)` | **删**（收两个数字 tuple），写回并进 `sigma_stream` |
| `bollinger.gleam:192/207` `sigma_add(n, mean, m2, x)` / `sigma_remove(...)` | **改收 `SigmaState` record**（glib `:123`/`:132`） |

**保留不动的**：`band_floor_ratio`（`:135`，glib `:121` 同值同义）· 离场根索引（F6 一致）·
减法条件（F7 一致）· `sigma_remove` 在 n=1 时除以 0（Gleam 得 0.0，**glib 同样，不许顺手修** —— P3）。

**`timeframe.calc_bb`（`timeframe.gleam:447-480`）只改调用点**：
case 就地展开的结果 `(bb_m, bb_window)` 直接传进 `bollinger.sigma_stream(..)`，
**case 本身一个字都不动**（owner 2026-12-12 / R100 §3）。

---

## 4. RED 该钉什么（**§10.10 的期望已按本轮实测补全**）

新文件 `test/glibe/bollinger_step_test.gleam`（**扩写现有的同名文件**，F11 已有可复用的
`bar_with_five_smas` / `settings_using`）。四条纪律照 `test/kdj_step_test.gleam`：
① 只调入口 ② bar 用生产构造器 `sourcebar.to_databar` 造 ③ 断言 bar 字段 ④ **测试数据符合生产不变量**。

| 测试 | 钉什么 | 手算期望（本轮已复核） |
|---|---|---|
| `the_welford_state_lands_on_the_bar_test` | σ 的三件写回 bar | 连续三根 close = 2.0 / 4.0 / 6.0，window=3 ⇒ 第三根 `sigma_n=3` `sigma_mean=4.0` `sigma_m2=8.0`（手算 m2 = (2−4)²+(4−4)²+(6−4)² = 8） |
| `adding_then_removing_returns_to_the_original_state_test` | Welford 可逆（端到端版） | window=1、两根 close 都是 10.0 ⇒ 第二根 `sigma_n=1` `sigma_mean=10.0` `sigma_m2=0.0`（回到原点） |
| `the_seven_lines_land_on_the_bar_test` | 七条线落 bar | centre=10、σ=0、width=2 ⇒ 七条线**全部 10.0**（σ=0 ⇒ u3=l3=m，内插线全塌到 m） |
| `the_lower_edge_is_floored_test` | 下轨地板 | centre=1.0、σ=2.0、width=1.0 ⇒ raw_l3 = 1.0 − 2.0 = **−1** ⇒ `bb_l3 = 1.0 × 1e−6`（`band_floor_ratio`） |
| `the_inner_lines_blend_at_382_and_618_test` | 两条内插线 | centre=10、σ=2、width=1 ⇒ u3=12、l3=8 ⇒ `bb_u2 = .618×12+.382×10 = 11.236`、`bb_l1 = .382×8+.618×10 = 9.236` |

**怎么造出这些 σ**（本轮算过，测试数据要满足生产不变量）：

| 要的 σ | 数据 | 依据 |
|---|---|---|
| σ = 0 | 一根 bar（m2=0，n=1） | σ = √(m2/n) = 0 |
| σ = 2 | 两根 close = 8.0 / 12.0 | mean=10、m2=(8−10)²+(12−10)²=8、n=2 ⇒ σ=√(8/2)=2 |
| σ = 2（另一个场景） | 两根 close = 10.0 / 14.0 | mean=12、m2=8、n=2 ⇒ σ=2 |
| 可逆 | window=1、close 都是 10.0 | 加 10 再减离场根 ⇒ 回到 (1, 10.0, 0.0) |

⚠ **两条硬约束**：
- **archived bar 必须带它自己的 `sigma_n`/`sigma_mean`/`sigma_m2`**（生产里 `calc_bb` 写了才归档）
  —— 漏了就像 batch 2 漏 `kdj_h`/`kdj_l` 一样，窗口变 0 ⇒ K 算错。**每个中间状态字段都要问：
  "生产里它在这里是什么值？"**
- **浮点用 `float.loosely_equals`**（R104.1）：`0.618*12` 这类不是二进制精确值；
  **不要挑"能整除"的输入来掩盖 IEEE 行为**。

**编译级 RED**：签名必须是"收 bar + 上一根 + dict + 窗口 + **中轨** + 宽度 → 返回 `DataBar`"
（G1 采纳后是 6 个参数）。写一条 `let _sigma: fn(...) -> DataBar = bollinger.sigma_stream` 的绑定断言。

---

## 5. 旧测试的处置（照 ISSUE §10.8 的判据：**断言裸数字 = 追认数字游戏 ⇒ 删，不改写**）

| 文件 | 处置 |
|---|---|
| `test/bollinger_stream_test.gleam`（41 行） | **整个删**；它的内容（Welford 加了又减回到原点 / 与朴素均值一致）**搬进新测试**（上表第 1、2 条） |
| `test/glibe/pure_functions_take_values_test.gleam` 里的 `sigma_takes_values_not_a_dict_test` | **删**（断言 `sigma_value` 的裸数字签名）—— 这条随 `sigma_value` 一起消失 |
| `test/glibe/pure_functions_take_values_test.gleam` 里的 `sigma_takes_the_previous_bar_test` | **改**：它的**形状**（收 `Option(DataBar)` + `Dict`）是对的 ⇒ **搬进新测试文件**（绑定断言改成新签名），再从旧文件删掉 |
| `test/glibe/pure_functions_take_values_test.gleam` 整个文件 | **本批不动**（它还有 sma 的四条断言，属 batch 4；**只有**上面两条与 batch 3 有关） |
| `test/glibe/bollinger_step_test.gleam`（F11） | **保留并扩写**（形态正确：端到端 + 断言 bar 字段） |
| `test/glibe/sma_step_test.gleam` | ⚠ **空文件**（G4）—— 本批不动，**batch 4 必须重建** |

⚠ **别学 F5/F6**：批量删改**改前后行数必须相等**，不等就不替换（R102.5）。

---

## 6. 下一个会话的顺序（**照 R19，不可跳**）

1. **裁决 G1**（`sigma_stream` 收不收 `bb_m`）—— owner 一句话，或按 §2 的倾向走并落纸。
2. **写 RED**：扩写 `test/glibe/bollinger_step_test.gleam`（上表五个 + 编译级绑定断言）。
   ⇒ **确认它红**（编译不过 = 签名不对）。
3. **删旧测试**：`test/bollinger_stream_test.gleam` 整个删；旧文件里那两条 sigma 测试删掉
   （形状对的那条先搬进新文件）。
4. **GREEN**：重写 `src/glibe/bollinger.gleam`（`SigmaState` + `Band` + 一个 `sigma_stream`）。
5. **改调用点**：`timeframe.calc_bb` 传 `(bb_m, bb_window)` + `settings.bb_multiplier`。
   ⚠ `src/glibe/databar.gleam:111` 与 `:131` 的注释写着 `via bollinger.write_band(..)` ⇒ **要改**
   （`write_band` 要没了；按 R102.3 写成 `bollinger.sigma_stream(..)`）。
6. **六门禁**：`gleam format --check src test` / `gleam check` / `gleam docs build` /
   `gleam export package-interface` / `gleam test` / `gleam build --warnings-as-errors`
   （**基线 WAE 9 条**，不是 0）。
7. **落纸**：ISSUE §10.3 顺序笔误（G3）· HANDOVER §4.3 补 G1/G5 · 本文件更新 ·
   ROADMAP 批次表 · `.workbuddy/memory/2026-12-24.md`。
8. **提交**：一个 commit 一件事；**只 `git add` 自己碰的文件**（owner 自己的改动
   `gleam.toml` / `manifest.toml` / `docs/AI-GLEAM-BEAM-WORKFLOW.md` / `.vscode/` **不许提交**）。

---

## 7. 本轮**没有**做的事（留给后续，别开新战场）

- `SmaSeries` → `MovingAverage` 改名（决策 E1，仍未决）· `per_interval` 的 `#(SmaSeries, Int)`
- KDJ 算法层的 4 元 tuple（窗口极值 + idx，与"把 type 拆成数字"不同类）
- `leaf` / `branch` / `ib.sourcebar` 的 2 元 tuple（内含完整 type，合法）
- G4 那个空文件（属 batch 4）
- **owner 自己的 4 处工作树改动**
