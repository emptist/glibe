# ISSUE — 全局扫除垃圾代码（owner 2026-12-27 指令）

> owner 逐字（2026-12-27）：*"全局扫除垃圾代码是你的使命，按照 PDCA 流程去做即可。
> Plan，然后 GDLTDD"*
>
> 权威顺序不变：**owner 的话 > `docs/RULINGS.md` > 本文件 > 我的推断**。
> 上游：`docs/ISSUE-2026-12-15-metric-layer-detour.md` §11-13（指标层的病根与两批）·
> `docs/RULINGS.md` **R107**（type 是最小单元）。
> 本文件是**计划**（PDCA 的 Plan 阶段）；执行按 §4 的批次表，**每批先 RED**。

---

## 1. 什么叫"垃圾"（**五条判据，来自 RULINGS，不是我发明的**）

| # | 判据 | 出处 |
|---|---|---|
| **G1** | **拆骨**：把一个 record 的字段摊平成参数 / 返回 tuple | R107（owner 12-25）· R103（严禁数字 tuple） |
| **G2** | **无读者**：定义了却无人调用，且**不是** owner 说过的、也不是"应用层欠账" | R105 判据②（"暂时无应用，说明本来有，但是后来重写遗漏了应用"）· R43 |
| **G3** | **矛盾**：注释/文档说的与代码做的不是一回事 | R83 · R102.1（引用必须能核到出处） |
| **G4** | **骨架**：`todo` 占位（**owner 的待办，不是垃圾**） | R19 · R48（WAE 基线含 todo） |
| **G5** | **复制残渣**：同一段文本被复制到多处，改一处就漏一处 | P8（实测：`sma.gleam` 曾有三段重复模块头） |

⚠ **G2 的两半必须分开（R105）**：**"没人用"≠"垃圾"**。
- ① 形态是 owner 说的吗？② 读者存在吗？
- **缺读者 ⇒ 先判"欠账"（重写遗漏了应用层），不是判垃圾** ⇒ 欠账**登记**、**不删**。
  本文件 §3 列出了全部欠账项。

---

## 2. 扫描结果（2026-12-27 实测，命令与产物都在仓里）

### 2.1 G1 拆骨 —— 机制已建

`scripts/check-split-types.sh` + `docs/SPLIT-TYPE-ALLOWED.txt`（**38 个已登记**）：
新增「参数≥3 或返回 tuple」的函数 ⇒ **门禁红**，必须先登记理由。

**确诊未处理的五处**（issue §12.2）：

| # | 位置 | 摊平了什么 |
|---|---|---|
| **A1** | `binance/history.gleam:346` `build_binance_kline` | **BinanceKline 的 12 个字段**摊平成 12 个参数 |
| **A2** | `ib/sourcebar.gleam:505` `accumulate` | **IbSourceBar 的 8 个字段**摊平成**一个函数类型** `fn(Timestamp, Float, Float, Float, Float, Int, Float, Int) -> IbSourceBar` |
| **A3** | `ib/sourcebar.gleam` 九个 `five_second_to_*` | 同上（那九个就是那 8 个参数的 compose 实现）⇒ **而且它们完全无读者**（见 §2.2） |
| **B1** | `kdj.gleam` 四处 | `#(Float, Int, Float, Int)` 数字 tuple |
| **B2** | `config.gleam:184` `per_interval` | `#(SmaSeries, Int)` |

### 2.2 G2 无读者 —— 本轮新扫（**排除注释、排除管道调用**）

**机制**：无（**本批要建** `scripts/check-dead-code.sh`）。

**真死（3 组，24 个函数）**：

| 组 | 函数 | 判定 |
|---|---|---|
| **D1** | `ib/sourcebar.gleam` 的九个 `five_second_to_*`（one_minute / three_minute / fifteen_minute / thirty_minute / one_hour / four_hour / one_day / one_week / one_month） | **A2 拆骨的化石**：它们是为"8 个参数"造的 compose 实现，改成函数参数后就**再没被接上** ⇒ 真死 ⇒ 随 A2 一起删 |
| **D2** | `ib/sourcebar.gleam` 的 `fetch_historical_bars` · `subscribe_realtime_bars` · `request_bar_size_wire` · `get_ib_account` · `put_ib_account` | **G4 骨架**（IB 未实现，owner 的待办）⇒ **登记为欠账，不删** |
| **D3** | `binance/history.gleam` 的 `fetch_klines` | 同上（provider 未接线）⇒ 欠账 |

**应用层欠账（≈ 25 个，登记不删）**：
`get_broker` · `get_instrument` · `get_binance_account` · `put_binance_account` ·
`string_to_symbol` · `string_to_broker_id` · `string_to_account_id` · `from_string` ·
`account_id_to_string` · `broker_id_to_string` · `leaf_depth` · `start_end_move` ·
`enter_exit_move` · `branch_size` · `lower_case_type_name` · `recognised_start_idx` ·
`for_interval_default` · `kline_limit` · `binance_stream_update_interval_ms` ·
`ib_download_limits` · `ib_realtime_what_to_show_wire` · `realtime_kline_to_sourcebar` ·
`bar_error_text` · `describe_error`
⇒ 这些正是 issue §8.7 记的"**重写遗漏了应用**"（owner 2026-12-16 逐字）⇒ **不是垃圾**。

**入口类（保留）**：`main` · `read` · `export`。

### 2.3 G3 矛盾 —— 本轮扫描

注释里 `` `name(..)` `` 形式的函数引用**全部存在** ⇒ **0 处失效引用** ✓
（机制待建，见 §4 批次 5）。

### 2.4 G4 骨架 —— 已在 WAE 基线里

`gleam build --warnings-as-errors` 的 **9 条基线** = 4 条 todo（`desk.gleam:82`、
`ib/sourcebar.gleam:807/816/875`）+ 4 条 unused argument + 1 条别的 ⇒
**骨架是 owner 的待办，不是垃圾** ⇒ 只登记，不动。

### 2.5 G5 复制残渣 —— **本轮未扫，列入批次 6**

已知实例：`sma.gleam` 曾有三段重复的模块头（12-18 那次批量替换的产物）。
⚠ **判定要小心**：模块头**长得像**不算复制残渣；**同一段文字出现两次以上**才算。

---

## 3. 欠账清单（**不是垃圾，别删** —— owner 12-16 逐字：*"暂时无应用，说明本来有，但是后来重写遗漏了应用"*）

| 归属 | 欠账 |
|---|---|
| 应用层 | `leaf_depth` · `branch.lower_case_type_name` · `branch.enter_exit_move` · `branch.start_end_move` · `DataBar.signal` |
| provider | binance fetch/stream 未接线 · IB 全部（骨架）· `realtime_kline_to_sourcebar` |
| 读取器 | `get_broker` / `get_instrument` / `get_*_account` / `string_to_*` / `from_string` |

⇒ **本轮不做它们**（那是"补应用层"，不是"扫垃圾"）⇒ 但**全部登记在
`docs/DEBT-REGISTER.md`**（本批建）⇒ 免得下次又当成"垃圾"删掉。

---

## 4. 批次表（**PDCA：Plan → 每批 Do（先 RED）→ Check（六门禁）→ Act（落纸 + 提交）**）

| 批 | 内容 | 规模 | 风险 | 验收 |
|---|---|---|---|---|
| **21-07-1** | **机制**：`scripts/check-dead-code.sh`（生产无读者的 `pub fn`）+ `docs/DEBT-REGISTER.md`（欠账登记）+ 允许清单 | S | 低 | 脚本绿；**新写的死函数会红** |
| **21-07-2** | **A2 + A3 + D1**（IB）：`accumulate` 的 8 参数函数类型 → `fn(IbSourceBar) -> IbSourceBar`；删九个死 `five_second_to_*` | M | 中 | RED：端到端断言 IB bar 字段；六门禁 0 |
| **21-07-3** | **A1**（binance）：`build_binance_kline` 的 12 个参数 → 一个共享字段 record | M | 中 | RED：kline 解码端到端 |
| **21-07-4** | **B1**（KDJ）：`#(Float, Int, Float, Int)` → 一个 record | S | 低 | RED：KDJ 端到端；WAE 不涨 |
| **21-07-5** | **B2**（config）：`per_interval -> #(SmaSeries, Int)` | S | 低 | **待 owner 一句话**（与 `SmaSeries`→`MovingAverage` 改名一起） |
| **21-07-6** | **G3 + G5 机制**：`scripts/check-doc-refs.sh`（注释里的失效引用）+ 重复文本块扫描 | S | 低 | 脚本绿 |
| **21-07-7** | **G5 清理**：按扫描结果删/合并复制残渣（先扫后动） | S | 低 | 逐个复核 |

### 每批的执行纪律（**不可跳**）

1. **先 RED**：写测试钉"要什么"（端到端、断言 bar 字段），**确认它红**；
2. **再删旧**：被取代的测试**删掉，不改写**（owner 12-24：*"不要沿用以往的 test"*）；
3. **再 GREEN**：改实现；
4. **六门禁**：`gleam format --check src test` / `gleam check` / `gleam docs build` /
   `gleam export package-interface` / `gleam test` / `gleam build --warnings-as-errors`
   （**WAE 基线 9 条，不是 0**）；
5. **R107 检查**：`scripts/check-split-types.sh` 必须绿；
6. **落纸**：本文件 + `.planning/ROADMAP.md` + `.workbuddy/memory/YYYY-MM-DD.md`；
7. **提交**：一个 commit 一件事；**只 add 自己碰的文件**（owner 自己的改动不许带）。

---

## 5. 风险与对策

| 风险 | 影响 | 对策 |
|---|---|---|
| **把欠账当垃圾删** | 应用层无法再接 | **每一处删除都要过 R105 两条判据**；欠账登记在 `DEBT-REGISTER.md` |
| **改动 wire format**（binance kline 的 record） | 线上数据不兼容 | record 只在**内存里**组装，不改 JSON 字段 |
| **IB 的 compose 语义**（8 字段 → 整个 bar） | 聚合算错 | RED 里钉住**手算的聚合结果**（high=max、low=min、volume=sum） |
| WAE 涨 | 门禁红 | 每批跑 `--warnings-as-errors` 并对比基线 9 |

---

## 6. 开放问题（**不自己拍**）

| # | 问题 | 我的倾向 |
|---|---|---|
| **Q1** | `per_interval -> #(SmaSeries, Int)`（B2）怎么处理 | 与 `SmaSeries` → `MovingAverage` 改名一起决定；**先不动** |
| **Q2** | 欠账清单要不要现在就补应用层 | **不补** —— 那是另一个使命（"补应用层"≠"扫垃圾"） |

---

## 7. **更正**（2026-12-27 执行 21-08-2 时实测）：§2.2 的 A3/D1 判定**错了**

我在 §2.2 写"九个 `five_second_to_*` 是**真死**（A2 拆骨的化石）⇒ 随 A2 一起删"。
**实测推翻**：那九个函数**调用** `accumulate(.., interval.IntervalXxx, IbSourceBarXxx)` ——
它们**是活的**（有调用者），只是**没有任何生产代码调用它们** ⇒
**准确判定是"孤儿包装"，不是"死代码"**。

⇒ **为什么会看错**：我数的是"函数名在 src/ 里出现几次"，
而 `IbSourceBarOneMinute` 是**构造子** —— **Gleam 里 record 构造子就是函数值**
（`fn(Timestamp, Float, …) -> IbSourceBar`）⇒ `accumulate` 的第四个参数
**就是构造子**，那九个函数把构造子传进去 ⇒ **它们出现在调用点上**。
⇒ **教训**：数"名字出现次数"会被**构造子**骗 ⇒ 死代码判定要看**调用点**。

### 7.1 更正后的 A2 目标形状

**病**（不变）：`accumulate` 的第四参是
`fn(Timestamp, Float, Float, Float, Float, Int, Float, Int) -> IbSourceBar`
—— **八个字段的列表**（R107：这就是"把 record 摊平成零件"）。

**但疗法不是"删掉那九个"**（它们不是化石，是九份**重复包装**）⇒ **治法两条**：

1. **变体选择收进 `accumulate`**：第四参改成 `target_interval`，
   `accumulate` 内部按 interval `case` 出目标变体 ⇒ **九份包装全删**（G5 复制残渣）
   ⇒ 且不再有"八个字段的函数类型"（G1 治）。
2. **聚合与变体转换分开**：
   - 聚合（high=max、low=min、close=最新、volume=sum）**一处**，
     产出一根**源变体**的 bar；
   - 变体转换（源变体 bar → 目标变体 bar）**一处 case**（九个分支）。

⚠ **逐字段构造是 Gleam 的语言事实，不是设计缺陷**：跨变体不能 record update
（`IbSourceBarFiveSecond(..x)` 不存在）⇒ 九个分支各要列八个字段。
⇒ **这不是"拆骨"**（R107 判的是"函数同时需要同一 record 的两个以上字段"，
而这里是**构造器**要全字段）⇒ 但**必须钉住**：每个变体的聚合结果都要有 RED。

### 7.2 21-08-2 的修正版验收标准

- **RED**：九个周期**各一个**测试，断言聚合后的 bar 字段（open/high/low/close/volume/wap/count）
  —— 手算的期望值（high=max、low=min、close=最新、volume=sum、wap/count=最新）；
- **GREEN**：`accumulate(growing, arriving, target_interval)`（三参）·
  删九个 `five_second_to_*` · 删那个八参数函数类型；
- **门禁**：六门禁 0 · WAE 9 · 两个 R107/G2 脚本绿（候选清单随之更新）。
