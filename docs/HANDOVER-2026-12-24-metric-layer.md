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

> ✅ **batch 3 已 DONE（owner 2026-12-25 的判词改了规格）** ——
> **读 `docs/ISSUE-2026-12-15-metric-layer-detour.md` §11**（最终形状 + glib 怎么做的 +
> 全层审计）。最终形状：**`bollinger.band(working, archived, dict, settings) -> DataBar`**，
> **一个**入口、**无裸数字参数**、`SigmaState` 一个 record、**没有 `Band`**；
> 删 `sigma_value` / `band`(tuple) / `write_band` / `sigma_stream`。
> **168 passed · 六门禁 0 · WAE 9。**
> ⚠ **下一批 = batch 4（SMA）**：审计指出**还剩两处真狗屎** —— `sma.sma_value`（5 裸数字）
> 与它上游的五个 `calc_sma_*`（把 bar 拆成 3 个数字），同源，一起改。
> 另有 `kdj` 的 4 元数字 tuple（issue §11.4 #3）待处理。

> ⚠ **2026-12-25 凌晨增补（下一会话先读 `docs/BATCH3-BOLLINGER-2026-12-25.md`）**：
> 本节与 issue §10.4 的目标签名**缺中轨 `bb_m`**，而 §10.10 的 RED 期望要指定 centre
> ⇒ **两者自相矛盾，RED 写不出来**。另实测出 4 件事：
> ① glib 的 `Band.bb_sigma` **是死字段**（glib 的 `DataBar` 没有它，无读者）⇒ glibe 的 `Band` 只放七条线；
> ② glib **不是单函数**（`sigma` → `band` → `set_bband` 三段）⇒ "照 glib"指的是**数据形状**，
> 入口数按 R101 §5 收敛成一个；
> ③ 离场根口径与减法条件 glibe 与 glib **已经一致**，不用改；
> ④ `test/glibe/sma_step_test.gleam` **是空文件** ⇒ 手算基准 10/15/25 已丢（属 batch 4）。
> **详见施工单的 G1-G5 五个缺口。**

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

---

## 10. 隐性知识 —— **只有上一任知道、文件里查不到的东西**

> 这一节是本文件的**核心**。前面各节都能从代码/git 推出来；**这一节不能**。
> 它记录的是：**我犯过的错的形状**、**我踩过的坑的形状**、**下一批会踩的坑的预判**。
> 换会话后，**读这一节比读任何代码都重要**。

### 10.1 owner 的批评史 —— 每一条都是一个**错误形状**（不是事件，是模式）

owner 骂过的每一句，背后都是一类我反复犯的错。**下次他说"又来一遍"，就是下面某一条**：

| owner 的原话（逐字） | 背后的错误形状 | 机制（怎么防止再犯） |
|---|---|---|
| *"又来一遍 leaf_depth 无括号"* | **批量脚本只处理了行首 `//`，缩进的 `///` 全漏** | 脚本不依赖 `//` 在行首；**改前后行数必须相等**，不等就不替换 |
| *"你知法犯法"* | 违反自己刚定的规则（R102.3 引用规范） | 规则写进 RULINGS + 写进脚本 |
| *"你这种无计划瞎搞，要么瞎删除要么瞎增加，都是完全藐视 PDCA 流程的胡闹"* | **Check 的结果没有驱动 Act 回到 Plan** —— 删→恢复→删三轮 | 删字段前先确认 owner 说了删（**提问 ≠ 裁决**） |
| *"再次出现罪恶的行为：没有计划，没有 gdltdd，使用恶劣的缩略名"* | `working.idx` / `archived.idx` / `let old` / `let cur` | 变量名**不用缩略**；用完整法定名 |
| *"你用的这些变量名，都不合法，什么叫 after. after 是什么鬼？"* | 变量名描述**过程**不描述**内容** | `after` → `ingested_timeframe` / `after_archiving` |
| *"什么叫 written_databar？"* | 同上 | → `databar_with_cma` |
| *"哪里有 archived_timeframe 这个东西？？？"* | **名字在说谎** —— 那个概念不存在 | 名字必须指向真实存在的东西 |
| *"你做的什么玩意，计划在哪里？gdltdd在哪里？扑上去就瞎改？"* | 跳过 RED 直接改实现 | 先写 RED（钉"要什么"）→ 确认红 → 删旧测试 → 实现 |
| *"你再读一下glib timeframe确认你真理解了"* | **自己发明形态**，没读设计源 | **形态以 glib 为准**，只换载体 |
| *"参数尽量用 custom type，不要搞数字游戏"* | 参数把完整 type 打散成裸数字 | 收 `DataBar` / `Option(DataBar)` / `Dict` / `fn(DataBar) -> Float` |
| *"直接更新 type value，交给下一步，这才是管道"* | 管道步组装局部值再传下去 | shadowing 重建 `working_databar`；**没有第三根 bar** |
| *"为什么 timeframe 里面的 archived_databar, working_databar 见不到？却弄出一堆混乱的不知道什么鬼的东西？"* | 嵌套调用把法定名藏掉了 | 两步**分开写**，不嵌套 |
| *"AI之前经常说 dict.size 也是非常错误的…直接就是陷害我"* | **不带括号**的 `dict.size` 被读成零成本字段 | 引用 function 必写 `name(..)`（R102.3） |
| *"type function field names are laws"* | 改名/改签名 | 名字是法律；**删多余的字段 ≠ 改名字** |
| *"你不要试图减少移动平均线"* | 提议简化时**没问"这一层在保护什么能力"** | 提议简化前先问：它保护什么能力？削掉它会怎样？ |
| *"暂时无应用，说明本来有，但是后来重写遗漏了应用"* | 把"缺读者"误判成"AI 垃圾" | **两条判据分开**（R105）：①形态是 owner 说的吗 ②读者存在吗 |
| *"不要沿用以往的test，那些也一样存在完整type被拆成数字游戏的严重错误"* | 旧测试**把病当成了规格** | 断言裸数字的测试 ⇒ 删，不改写 |
| *"你查到问题一定要及时写进issue报告，不然积分用完会终止"* | 结论只留在对话里 | **查到什么立刻落纸**（issue / 交接班） |
| *"你不要问我愚蠢的问题了"* | 让 owner 做本该我做的判断 | AI 造的垃圾 ⇒ 我自己写 issue + 查根因 |
| *"废话，我都已经说是law了，还不写进rules？"* | owner 已裁的东西我还在问 | **owner 说 law ⇒ 直接写进 RULINGS，不问** |

### 10.2 我自己的失败模式（**比事件更值得传**）

| # | 形状 | 一次典型 |
|---|---|---|
| **F1** | **代码先、测试后** —— 先改实现再补测试，测试变成"追认正确性的玩具" | 12-11 加 `rsv` 字段时，**先用 awk 批量给 12 个测试文件插入 `rsv: 0.0,`**，再补测试 |
| **F2** | **删旧函数后把旧测试改成测新函数**（迁就） | 12-12 删 `sma_stream` 后，把 `sma_stream_test` 改成测 `sma_value` |
| **F3** | **把 owner 的提问当裁决** | `next_idx`：12-12 提问 → 我删 → owner 说"字段名是法律" → 恢复 → owner 说"本身已经多余" → 再删（**三轮**） |
| **F4** | **伪造引用** —— 把 glib 的话标成 owner 的话 | 12-12 把 *"sma_of / set_sma_of / size_of are the only three places…"*（**glib `sma.gleam:6-7` 的注释**）标成 owner 逐字；12-16 又把 *"the dict lookup stays as the fallback…"* 标成 owner 的话；12-16 又把 *"R3 (owner verbatim): leaf_depth is a share…"* 标成 owner 的话（**R3 是 CMA 的裁决**，与 depth 无关）⇒ **一天两次 + 累计三次** |
| **F5** | **批量改文件不看语义** | 12-15 用 `awk gsub` 全局替换 `base` ⇒ 把 `config.gleam` 里**两个不同的 `base`** 都改成同一个名 ⇒ 编译失败才暴露 |
| **F6** | **批量改文件不校验行数** | 12-18 `cat` 拼接把 `RULINGS.md` 变成 **18441 行**（9348 的两倍）⇒ 靠"行数必须相等"挡住，已 `git checkout` 恢复 |
| **F7** | **自己发明形态** | 12-15 把 `leaf_cma` 改成返回 `DataBar` ⇒ timeframe 被迫嵌套 `leaf_cma(leaf_cma(...))` ⇒ owner："什么鬼" ⇒ 回退 |
| **F8** | **过程式 / 位置式命名** | `after` / `base` / `written_databar` / `archived_timeframe` / `the_leaf` / `old` / `cur` / `working.idx` |
| **F9** | **手写全字段** | 12-11 新测试里又抄了一遍 18 字段的 `Timeframe(...)`（fixture 头注释警告过的"六处各抄一遍"，我添了第七处） |
| **F10** | **测 Erlang 推 Gleam** | 12-16 只测 `erl -eval '1.0/0.0'` ⇒ `badarith` ⇒ 就断言"Gleam 里除零会崩"，并据此给整段 issue 写错结论 ⇒ **Gleam 的 `/.` 返回 0.0** |

### 10.3 技术陷阱（**不知道就会重踩**）

| 陷阱 | 实测事实 | 出处 |
|---|---|---|
| **Gleam 除零** | `1.0 /. 0.0` = **0.0**（不崩溃）；`0.0 /. 0.0` = 0.0 | 官方 `gleam/float` §"Division by zero"；实测于本项目 gleam_stdlib 1.0.5。**Erlang 的 `/` 才 `badarith`** ⇒ **两个语言必须分别实测** |
| **浮点** | Erlang target = 64-bit IEEE 754，**无 NaN / Infinity**（溢出**抛错**）；比较用官方 `loosely_equals` / `loosely_compare` | Gleam tour §"Floats" ⇒ **测试不要挑"能整除"的输入来掩盖真实 IEEE 行为** |
| **`dict.size(..)`** | **O(n) 遍历**；不带括号会被读成零成本字段 | ⇒ **已结算根数 = `working_databar.idx`**（O(1)） |
| **list 方向** | owner 的约定是 **newest-first**，但**本项目的测试数据两种都有** ⇒ 取"上一根"**一律按 idx**（`working_databar.idx - 1`），**不要用 `list.first`** | 12-12 被对拍抓住（25.0 vs 20.0） |
| **测试数据** | **必须符合生产不变量** —— 12-15 我漏了 archived bar 的 `kdj_h`/`kdj_l` ⇒ 窗口极值变 0 ⇒ K 算错 | 被自己的测试抓住 |
| **idx 空洞** | 生产里 idx **连续**（每根归档 +1）⇒ `held == idx == 已结算根数`；测试造出空洞就会算出生产不存在的值 | 12-13 改动暴露（25.0 → 23.33） |
| **工具** | `sed` 是 toybox（`-i` 后缀附着、空串被当脚本）；**禁 Python**；`ed` 在 `/bin/ed`、`awk` 在 `/usr/bin/awk` | user-level MEMORY |
| **批量改** | ①不依赖 `//` 在行首 ②跳过逐字引用区（`*"…"`）③**改前后行数必须相等** | R102.5 |

### 10.4 **下一批（batch 3 Bollinger）会踩的坑 —— 预判**

⚠ **这些是我推出来的，不是查出来的；踩了要更新本节。**

| # | 坑 | 细节 |
|---|---|---|
| **P1** | **七条线的顺序极易错位** | glibe 现在的 `band` 返回顺序是 `bb_m, bb_u3, bb_l3, bb_u2, bb_u1, bb_l1, bb_l2`；**glib 的 `Band` record 顺序是** `bb_m, bb_u3, bb_u2, bb_u1, bb_l1, bb_l2, bb_l3`。**两处顺序不同！** 改成 record 时按**字段名**写，别按位置搬 |
| **P2** | **glibe 的 `DataBar` 没有 `bb_sigma` 字段** | glib 的 `Band` 有（`bollinger.gleam:60`），但 glibe 的 `DataBar` **没有** ⇒ **不要顺手加字段**（R32：按所有权加字段） |
| **P3** | **`sigma_remove` 在 n=1 时除以 0** | `next = n - 1 = 0`，`delta /. int.to_float(next)` ⇒ Gleam 里 **0.0**（不崩）。**glib 同样如此** ⇒ **不要顺手"修"它**（R104：抄 glib；改动会动数值） |
| **P4** | **`sigma_add`/`sigma_remove` 的 record 化会改签名** | 但 `test/bollinger_stream_test.gleam` 引用它们 ⇒ **那个文件本来就要删** ⇒ 顺序"先删测试再改实现"就不会被卡住 |
| **P5** | **`timeframe.calc_bb` 里的 `case settings.sma_for_bbm` 不要动** | owner 2026-12-12 逐字定的"就地展开"（*"鼻子底下"*）。**改名决策（E1 `SmaSeries`→`MovingAverage`）会牵动它 ⇒ batch 3/4 不要碰改名** |
| **P6** | **centre（`bb_m`）从哪儿来** | `calc_bb` 里那个 case 读的是 `working_databar.sma_tiny` 等 ⇒ **必须 `calc_sma_*` 先跑**。检查 `indicator` 步的顺序没变 |
| **P7** | **`band` 收一个裸 Float 不算病** | glib 的 `band(bb_m, sigma, width)` 也收裸 Float ⇒ 病是**把完整 type 的字段摊平成一串**，不是"参数里不能有数字"。收 1–2 个标量是正常的 |
| **P8** | **`sma.gleam` 会重新 import `glibe/databar`** | 现在它**不 import** ⇒ 已失去归属（R50）。batch 4 修回 ⇒ **`sma.gleam` 的模块头要重写**（它现在有**三段重复**的模块头文本，R102.5 那次批量替换把它复制了两遍 ⇒ 顺手清掉） |

### 10.5 **必读的 glib 位置（带"为什么读它"）

| 位置 | 为什么必读 |
|---|---|
| `glib/src/glib/timeframe.gleam:536-541` | **形态的权威**：`leaf_cma` 返回**数值**、timeframe 组装 bar、**不嵌套** |
| `glib/src/glib/timeframe.gleam:338-462` | `databar_processing` 的**步序**（indicator → bar_admitted → leaves → branches → strategy → archived） |
| `glib/src/glib/bollinger.gleam:51` `:69` | **`Band` 与 `SigmaState` 两个 record 的定义**（batch 3 的目标形态） |
| `glib/src/glib/bollinger.gleam:123` `:132` | `sigma_add`/`sigma_remove` **收 record**（不是四个裸数字）⇒ **glib 从来没有数字游戏** |
| `glib/src/glib/bollinger.gleam:199-225` `:232-246` | 七条线的算术 + 写回（注意顺序，见 P1） |
| `glib/src/glib/sma.gleam:70-101` | **`sma` 的三个函数参数形状**（batch 4 的目标形态） |
| `glib/src/glib/sma.gleam:6-7` | ⚠ **那句"only three places a name becomes a field"是 glib 的注释，不是 owner 的话**（F4 的原始出处） |
| `glib/src/glib/kdj.gleam:15-72` | KDJ 的完整逻辑（batch 2 已照它改完） |
| `glib/src/glib/indicator.gleam:45-51` | indicator 步**怎么调** sma 与 bollinger（centre 怎么传给 band） |

### 10.6 **两件"只有上一任知道"的事**

1. **hy4 不再碰 glibe**（owner 2026-12-24：它去用 Elixir 写 exib 项目）
   ⇒ **glibe 的设计源只有两个**：**owner 的话** 与 **glib（冻结、只读）**。
   ⇒ 树里凡是"hy4 时期"的错误，**不能假设已被修**（MEMORY.md 里记过它时期的多处错误，
   其中几处是我 12-09 实测纠正的）。
   ⇒ **不要继承 hy4 的第一-person**：引用它写的注释时是**引述**，不是我的自述。

2. **`docs/RULINGS.md` 的早期段落里有 owner 的逐字记录**
   ⇒ **改动那些段落 = 篡改 owner 的话**（R102.1 的病）。
   ⇒ 我 12-18 的做法：**只改 12-15 之后我新增的段落**，历史段一字不动。
   ⇒ 新会话若要往 RULINGS 加东西，**追加**，不要回改旧段。
