# 交接班 — glibe 指标层重构（2026-12-24）

> **给下一个会话的 space-bunny**：读完这一份就能开工，不必重读全部历史。
> 权威文档顺序：**owner 的话 > `docs/RULINGS.md` > 本文件 > 我的推断**。
> 本文件里凡是标 **owner 逐字** 的，是原话；其余是我的分析与计划。

---

## 0. 一句话现状

**指标层还在"把完整 type 拆成裸数字再装回去"的病里**（owner 2026-12-24 的判词），
**已修完 2/4 批**（Leaf、KDJ），**剩 Bollinger 与 SMA 两批**。
所有检查结论、目标形态、RED 该钉什么，**已经全部写进
`docs/ISSUE-2026-12-15-metric-layer-detour.md` §10**（654 行，commit `74016a0` + 本次追加）。
**下一步就是照 §10.10 / §10.11 执行，不需要再分析。**

---

## 1. owner 2026-12-24 的三条指令（逐字）

1. **病根**：*"主要问题是因为**参数设计错误**，导致 type 拆了装装了拆反复做无用功，
   并且令代码极度混乱无法辨认理解，一旦这些问题解决之后，**很多废代码的引用方自动消失**，
   那些函数即可删除。"*
2. **测试**：*"注意不要沿用以往的 test，那些也一样存在完整 type 被拆成数字游戏的严重错误。"*
3. **落纸**：*"你查到问题一定要及时写进 issue 报告，不然积分用完会终止，什么都留不下来。"*

owner 另说了 **hy4 不再碰 glibe**（去用 Elixir 写 exib）⇒ **glibe 的设计源是
owner 的话 + glib（冻结、只读）**，没有第三来源。

---

## 2. 仓库状态（实测，随时可核）

- 分支 `some-list-to-dict`；HEAD = `1249238`（ROADMAP 批次表）
- **166 passed · 五门禁 0 · WAE 9（= 基线）**
- ⚠ **工作树有 owner 自己的改动，不要提交**：
  `gleam.toml`（加了 `gsh`）、`manifest.toml`、`docs/AI-GLEAM-BEAM-WORKFLOW.md`、`.vscode/`
  —— **owner 逐字："gsh是我加上的，用来做完repl手工验证一些gleam代码的"**
  ⇒ 提交时**只 `git add` 自己碰的文件**，不要 `git add -A`。

---

## 3. 已完成（不要重做）

| 批 | 内容 | commit |
|---|---|---|
| batch 1 | **Leaf**：`cma_value`（3 个裸数字）删；参数改 `archived_databar` | `17446a2` |
| batch 2 | **KDJ**：**8 层 → 5 个函数**（1 入口 `kdj_stream` + 4 个算法函数）；删 `kdj_value`（6 裸数字）/ `kdj_stream_with`（转发层）/ `previous_kdj` | `19c1361` |
| — | RSV 守卫：魔法阈值 `0.0001` → `float.divide` 的 `Result` | `f1cb02a` |
| — | `indicator_state`（13 槽无名 tuple）**整个模块删除** | `c1ac800` |
| — | `Timeframe.next_idx` 字段删除（编号改 `archived_databar.idx + 1`） | `34bc954` |
| — | 注释里函数引用补 `(..)`：232 处 + 91 处（**第二次补的是缩进的 `///`**） | `024fde3` `c02c8f4` |
| — | N1–N7 与 glib 的逻辑对照：**六项一致，一项待裁决** | `7641faa` |

---

## 4. 下一步：**batch 3 — Bollinger**（照 issue §10.10 执行）

### 4.1 目标形态（**glib 的形状，不是我的发明**）

glib `src/glib/bollinger.gleam` 有两个 record，且**它的 `sigma_add` / `sigma_remove`
收的是 record 而非四个裸数字**：

```gleam
pub type Band { Band(bb_m, bb_u3, bb_u2, bb_u1, bb_l1, bb_l2, bb_l3, bb_sigma) }   // :51
pub type SigmaState { SigmaState(n: Int, mean: Float, m2: Float) }                 // :69
fn sigma_add(s: SigmaState, x: Float) -> SigmaState                               // :123
fn sigma_remove(s: SigmaState, x: Float) -> SigmaState                            // :132
```

⇒ **glib 从来没有数字游戏** —— 是 glibe 在 2026-12-09「纯函数只收值」那一步
把 record 拆成了裸数字 ⇒ **那是回归，不是设计**（R104：glib 冻结了可以犯错，
但这里 **glib 是对的，是我们抄错了**）。

### 4.2 要删的（glibe 现状）

| 位置 | 形态 |
|---|---|
| `bollinger.gleam:92` `sigma_value(close, sigma_n, sigma_mean, sigma_m2, leaving_close, window_size)` | 6 裸数字进 → `#(Float, #(Int,Float,Float))` 出 |
| `bollinger.gleam:141` `band(bb_m, sigma, width)` | 返回 **7 元 tuple** |
| `bollinger.gleam:171` `write_band(databar, lines: tuple, sigma_state: tuple)` | 收两个数字 tuple |
| `bollinger.gleam:192/207` `sigma_add` / `sigma_remove` | 4 裸数字进 → 3 元 tuple 出 |

### 4.3 要建的（照 glib）

```gleam
pub type SigmaState { SigmaState(sigma_n: Int, sigma_mean: Float, sigma_m2: Float) }
pub type Band { Band(bb_m: Float, bb_u3: Float, bb_u2: Float, bb_u1: Float,
                     bb_l1: Float, bb_l2: Float, bb_l3: Float, bb_sigma: Float) }

// 一个入口：收 bar + 上一根 + dict + 窗口 + 宽度 → 返回写好的 bar
pub fn sigma_stream(
  working_databar: DataBar,
  archived_databar: Option(DataBar),
  databar_dict: Dict(Int, DataBar),
  window_size: Int,
  width: Float,
) -> DataBar
```

⚠ **`bb_m`（中轨）不在 `sigma_stream` 里算** —— owner 2026-12-12 逐字定过
*"其实不就是 config里面用enum设置了bbm用什么吗？… 就地展开"*，
`timeframe.calc_bb` 里那个 `case settings.sma_for_bbm { … }` **就地展开**就是正解
（现在已在 `timeframe.gleam` 的 `calc_bb` 里，**不要动它**）。

### 4.4 执行顺序（R19 / issue §6 的纪律，不可跳）

1. **RED**：写 `test/glibe/bollinger_step_test.gleam`（钉 §10.10 的五个测试，
   **断言 bar 字段**，不断言裸数字）⇒ 编译级：签名必须是收 bar 返 bar。
2. **删旧测试**（owner: 旧的先删）：`test/bollinger_stream_test.gleam`（48 行，
   断言裸数字三元组）**整个删**；其内容（Welford 可逆 / 与朴素均值一致）
   **搬进新测试**。
   `test/glibe/pure_functions_take_values_test.gleam` 里的
   `sigma_takes_values_not_a_dict_test`（断言 `sigma_value` 的裸数字签名）**删**。
3. **GREEN**：`bollinger.gleam` 重写；`timeframe.calc_bb` 改调用点。
4. **门禁**：format --check / check / docs build / export package-interface / test / WAE。
5. **提交**（一个 commit 一件事）。

---

## 5. 接着做：**batch 4 — SMA**（照 issue §10.11）

- 现状：`sma.gleam` 只有 `sma_value(arriving, previous_mean, held, leaving, window)`
  —— **5 个裸数字**，且**不 import `glibe/databar`** ⇒ 已失去归属（R50）。
- 目标形态（**glib `sma.gleam:70-101` 的形状**，载体换 dict）：

```gleam
pub fn sma_stream(
  working_databar: DataBar,
  archived_databar: Option(DataBar),
  databar_dict: Dict(Int, DataBar),
  window: Int,
  raw_of: fn(DataBar) -> Float,
  mean_of: fn(DataBar) -> Float,
  set_mean: fn(DataBar, Float) -> DataBar,
) -> DataBar
```

- **为什么是三个函数参数**：owner 2026-12-15 逐字*"参数尽量用 custom type，
  不要搞数字游戏"* —— `fn(DataBar) -> Float` **就是 custom type**；
  而"按名字 case 出一个 field"是 R88 禁的**字段包装访问器**，
  也是 owner 12-12 骂过的 `sma_of`/`set_sma_of`/`size_of` 那一层。
- **要删的测试**：`test/sma_stream_test.gleam`（44 行，断言裸数字）**整个删**；
  `pure_functions_take_values_test.gleam` 里的 `sma_value_takes_only_raw_values_test`
  与 `sma_value_numbers_are_unchanged_test` **删**。
- ⚠ `test/glibe/sma_step_test.gleam` 的**手算基准（10/15/25）必须保留**
  —— 它是**独立**验证（batch 2 里我删掉对照实现后换成的）。

---

## 6. 待 owner 一句话（**不自己拍**）

| # | 问题 | 我的倾向 |
|---|---|---|
| **D-1** | `SigmaState` / `Band` 的 record 名 | 用 **glib 的名字**（它们是 glib 的既有形状，抄 glib 是 R42）；owner 的 `XxxHelper` 规则是为"挂在真实 type 上的 helper"定的，这两个是独立值 ⇒ 规则可能不适用 |
| **D-2** | `sma_stream` 三个函数参数的名 | `raw_of` / `mean_of` / `set_mean`（glib 的名字；owner 骂的是**字段包装**那一类，不是**泛型参数**） |
| **D-3** | `SmaSeries` → `MovingAverage` 改名（决策 E1） | 改 |
| **D-4** | `leaf_depth` 的**数值形态**（份额 vs 差值） | 差值最贴 owner 字面 *"how 'deep' they are? (corner to top)"*；但 owner 只问了问题，形态是 AI 的 |

---

## 7. 不可再犯的四条（本轮都犯过）

1. **参数把 type 打散** ⇒ 一律收 `DataBar` / `Option(DataBar)` / `Dict` /
   `fn(DataBar) -> Float`，**不收裸数字**。
2. **旧测试先删** —— 测的是被取代的机制的测试**删掉，不要改写来迁就新代码**。
3. **先 RED 再改代码**；RED 钉的是**要什么**（端到端、断言 bar 字段），
   不是"现在是什么"。
4. **引用必须能核到出处**：引用前先确认那个编号说的是不是这件事；
   核不到写"未知来源"，**不许挂 owner 的名字**（我 2026-12-16 一天犯两次）。

---

## 8. 关键参考（都已落纸，不必重查）

| 要知道的 | 去哪 |
|---|---|
| 参数设计病根 + 剩余数字游戏全清单 | `docs/ISSUE-2026-12-15-metric-layer-detour.md` §10（654 行） |
| 批次 3 / 4 的 RED 具体钉什么 | 同上 §10.10 / §10.11 |
| 旧测试逐份核对 | 同上 §10.8 |
| 端到端测试样板（四条纪律） | 同上 §10.9 + `test/kdj_step_test.gleam` |
| 批次执行顺序 | `.planning/ROADMAP.md` 的 21-06 段 |
| 全部裁决 | `docs/RULINGS.md`（R95–R105 是最近的） |
| glib ↔ glibe 逻辑对照 | `docs/ISSUE-2026-12-16-logic-parity-glib-vs-glibe.md` |
| 项目索引 + 约定 | `.workbuddy/memory/MEMORY.md`（10.3 KB，别再让它超限） |

---

## 9. 环境

```sh
export PATH="/opt/homebrew/bin:$PATH"   # gleam 在 /opt/homebrew/bin
gleam test        # 166 passed（当前基线）
gleam build --warnings-as-errors 2>&1 | grep -E "^error:"   # 基线 9 条警告
```

- **sed 不可信**（toybox）⇒ 用编辑工具精确替换 / `ed` / `awk`，**不按行号盲改**。
- **禁 Python**。
- 批量改文件时：**改前后行数必须相等**，不等就不替换（我 2026-12-18 差点把
  `RULINGS.md` 变成两倍长，靠这条挡住）。
