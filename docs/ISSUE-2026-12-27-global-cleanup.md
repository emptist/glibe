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

---

## 8. **复查**（2026-12-27 05:45，owner："先复查计划的完整性和准确性，完善后实施 GDLTDD"）

**逐条对代码核了一遍**（不是重读自己的笔记）⇒ 计划 **4 处说错、3 处漏扫、1 处自相矛盾**。
下面是**核出来的**（每条都有行号可核）。

### 8.1 计划说对的部分（可核）

| 声明 | 核实 |
|---|---|
| A1/A2/A3/B1/B2 五处拆骨 | **全部仍在原位**：`binance/history.gleam:346` · `ib/sourcebar.gleam:507` · `kdj.gleam:179/234/256/273/275` · `config.gleam:184` |
| 两个机制 | `check-split-types.sh` exit 0（38 个已登记）· `check-dead-code.sh` exit 0（42 个已登记） |
| WAE 基线 9 条 | ✓ 确实 9 条（但**分解写错了**，见 8.2-P2） |

### 8.2 计划**说错**的四处

| # | 计划写的 | 实测 | 改法 |
|---|---|---|---|
| **P1** | §2.2 标题：**"真死（3 组，24 个函数）"** | 表里 D1=9 + D2=5 + D3=1 = **15**，而 D2/D3 自己标着"欠账不删" ⇒ **真死 = 0** | 改成 **42 = 入口 3 + 骨架 6 + 应用层欠账 24 + 孤儿包装 9 + 真死 0** |
| **P2** | §2.4：9 条 = **4 todo + 4 unused + 1 条别的** | 实测 = **4 todo + 5 unused argument**（`ib/sourcebar.gleam:804/805/814/872/873`）⇒ **没有"别的"那条** | 改正分解 |
| **P3** | §4 批次表 `21-07-2` 行：`accumulate` → `fn(IbSourceBar) -> IbSourceBar` | §7.1 已更正为**三参**（growing / arriving / target_interval）⇒ **表与更正自相矛盾** | 表改成三参 |
| **P4** | §2.3：**"G3 0 处失效引用 ✓"** | **错**。扫描只查了 src/test 里的 `` `name(..)` ``，漏了 ①**不带 `(..)` 的裸名** ②**模块限定名** ③**docs/** ⇒ 实测命中 4 处（见 8.4） | 补扫，结论改写 |

### 8.3 计划**漏扫**的三项

| # | 漏了什么 | 实测结果 |
|---|---|---|
| **M1** | **G2 没查 record 的字段**（只查了函数） | **DataBar 的 29 个字段全部有读者且有写者** ✓（中心类型无死字段）；其它 record 未逐个扫 |
| **M2** | **G5（复制残渣）从没扫过**（§2.5 明说"本轮未扫"） | 扫了「同文件 5 行以上重复块」⇒ **4 个候选**（见 8.5） |
| **M3** | 没有**整批完成**的验收口径（只有逐批） | §9 加"整批收尾"一栏 |

### 8.4 G3 实测命中（**Plan 说"0 处"是错的**）

| # | 位置 | 内容 | 性质 |
|---|---|---|---|
| **G3-1** | `src/glibe/databar.gleam:161` | 引用**已删**的 `sma_stream` | 失效引用 |
| **G3-2** | `src/glibe/kdj.gleam:49-52` · `test/kdj_step_test.gleam:4-5` | 描述**已不存在的八层结构**（`kdj_stream_with` / `previous_kdj` / `kdj_value` / `sma_value` 全删了） | **注释在撒谎**（R83） |
| **G3-3** | `src/glibe/timeframe.gleam:315` | 引用 `sourcebar_export.accumulate(..)` —— **该模块没有这个函数**（实际是 `append_each`） | 失效引用 |
| **G3-4** | `src/glibe/bollinger.gleam:19-20` | 引用已删的 `sigma_value` / `write_band` | 按 R83「活动文档只正面陈述，被否概念禁用」⇒ **违规**，但它是"我们删了什么"的说明 ⇒ **待 owner 一句话**：改写还是留作历史 |

### 8.5 G5 实测命中（4 个候选，**判定规则要写死**）

| # | 位置 | 重复内容 | 判定 |
|---|---|---|---|
| **G5-1** | `timeframe.gleam:448/465/489/500` | `calc_bb` / `calc_kdj` / `calc_sma_series` **三个薄适配器同一形状**（`case working_databar → Timeframe(..timeframe, working_databar: Some(f(..)))`） | **真候选** —— 同一形状抄三遍；改法须走 R107（收 record，不加数字） |
| **G5-2** | `branch.gleam:105/113` | `YinBranch` / `YangBranch` **两变体字段全同**（形状同、语义相反） | **不是垃圾** —— 极性对是设计（glib 同款） |
| **G5-3** | `branch.gleam:258/309` | `next_yang_branch` / `next_yin_branch` **镜像函数** | **不是垃圾** —— glib `branch.gleam:396-423` 同款，是刻意镜像 |
| **G5-4** | `api/sourcebar.gleam:125/130` | 待看 | **未判定** |

⚠ **G5 的判定规则（新增，写进 Plan）**：
- **同一段文字出现两次以上** ⇒ 候选；
- **但"极性对 / 镜像函数 / 同形变体"不是复制残渣** —— 那是设计（glib 冻结源同款）⇒ 只登记、不动；
- 只有**同一逻辑抄多处、改一处会漏一处**才算残渣。

### 8.6 复查里发现的**工具坑**（记进 memory）

- **zsh 不对参数展开分词**：`for f in $VAR` **不分词**（只有 `$(...)` 命令替换才分）⇒ 我用它扫 DataBar 字段时拿到**假结果**（全 0），改用管道 `| while read` 才对。
- **`path` 是 zsh 特殊变量**（绑到 `PATH`）⇒ 在 zsh 循环里给 `path` 赋值会**清空 `$PATH`** ⇒ 后续命令 "command not found"（我踩了一次）。

---

## 9. **修正后的批次表**（取代 §4；编号统一为 **21-08**）

| 批 | 内容 | 规模 | 风险 | 验收 | 状态 |
|---|---|---|---|---|---|
| **21-08-1** | **机制**：`check-dead-code.sh` + `DEBT-REGISTER.md` + 允许清单 | S | 低 | 脚本绿；**新写的死函数会红**（探针自证过） | ✅ **已完成** |
| **21-08-2** | **A2 + A3**（IB）：`accumulate` 改**三参**（growing / arriving / target_interval），变体选择收进内部 case（九分支），聚合一处 ⇒ **删九个 `five_second_to_*`** + 删那个**八参数函数类型** | M | 中 | **RED：九个周期各一个测试**，钉手算的 high=max / low=min / close=最新 / volume=sum；六门禁 0 · WAE 9 | ✅ **已完成**（见 §11 / 21-08-2 提交） |
| **21-08-3** | **A1**（binance）：**删掉 `build_binance_kline`**（原计划"12 个参数 ⇒ 共享字段 record"**被复查推翻**，见 §12.1；实际做法：解码处按 interval 取**构造子**，字段名只写一遍） | M | 中 | RED：R107 机制报红 · 端到端解码 · **变体映射钉死** | ✅ |
| **21-08-4** | **G3**：4 处失效引用/撒谎注释（G3-1/2/3/4） | S | 低 | 每处改完后**重新扫描为 0**；G3-4 待 owner 一句话 | ✅ **已完成**（见 §13，G3-4 结论见 §13） |
| **21-08-5** | **B1**（KDJ）：`#(Float, Int, Float, Int)` → 一个 record（四处） | S | 低 | RED：KDJ 端到端；WAE 不涨 | ⬜ |
| **21-08-6** | **G5-1**（timeframe 三个薄适配器）⇒ 只在能**收 record 不加数字**的前提下改 | M | 中 | RED：三条 pipeline 的结果不变 | ⬜ |
| **21-08-7** | **B2**（config `per_interval -> #(SmaSeries, Int)`） | S | 低 | **待 owner 一句话**（与 `SmaSeries`→`MovingAverage` 改名一起） | ⬜ 待裁决 |
| **21-08-8** | **G5 机制**：`scripts/check-doc-refs.sh`（含裸名 / 限定名 / `(..)` 三种形态）+ 重复块扫描 | S | 低 | 脚本绿；**塞一个假引用 ⇒ 红** | ⬜ |

### 9.1 每批纪律（**不可跳**）

1. **先 RED**（端到端、断言 bar 字段）⇒ **确认它红**；
2. **再删旧**（被取代的测试**删掉，不改写**）；
3. **再 GREEN**；
4. **六门禁**：`format --check` / `check` / `docs build` / `export package-interface` / `test` /
   `build --warnings-as-errors`（**基线 9 条 = 4 todo + 5 unused argument**，不是 0）；
5. **两个机制脚本必须绿**（`check-split-types.sh` · `check-dead-code.sh`）⇒ 候选清单随之更新；
6. **落纸**：本文件 + ROADMAP + 日志；7. **提交**：一个 commit 一件事，**只 add 自己碰的文件**。

### 9.2 明天的**第一步**（照此开工即可）

**batch 21-08-2（IB）**，按这个顺序：

1. 读 `src/glibe/ib/sourcebar.gleam` 的 `accumulate(..)` 与九个 `five_second_to_*` 全文；
2. 查清**谁在调 `accumulate`**（生产代码里有没有读者？若有 ⇒ 那九个 wrapper 是"备好但没接" ⇒ 要问 owner
   还是照接上？**这一条是开工前必须先答的问题**）；
3. 写 **RED**：九个周期各一个测试，断言聚合后的字段（手算的 high=max / low=min / close=最新 / volume=sum）；
4. 确认红 ⇒ GREEN ⇒ 六门禁 ⇒ 落纸 ⇒ 提交。

### 9.3 复查时答掉的"开工前必答问题"（§9.2 第 2 步）

**问题**：`accumulate` 在生产代码里**有没有读者**？若有 ⇒ 九个 wrapper 是"备好没接"。

**实测答案（2026-12-27 05:45）**：**没有读者，而且整条链都没有**。

- `accumulate` 的调用点**只有九个 `five_second_to_*`**（`ib/sourcebar.gleam:566/580/594/608/622/…`）；
- 那九个 wrapper **在生产代码里也没有读者**（`check-dead-code.sh` 判它们"孤儿包装"）；
- 其它模块（`timeframe.gleam` / `api/sourcebar.gleam`）只**在注释里**提到 `accumulate`。

⇒ **IB 的聚合链整体没接上** —— 根因是 **IB provider 未接线**（`fetch_historical_bars` /
`subscribe_realtime_bars` 同样是骨架）⇒ 这是 **R105 判据② 的"欠账"，不是"垃圾"**。

⇒ **batch 21-08-2 的定位因此改写**：
- **改形状**（三参 + 内部 case + 删九个 wrapper + 删八参数函数类型）—— 这三件
  **无论有没有读者都该做**（前者是 G5 复制残渣，后两者是 R107 拆骨）；
- **不改接线** —— 接线是"补应用层"，是另一个使命（Q2 已定：本轮不补）；
- ⇒ **不删整条链**：IB 聚合是 glib 有、glibe 按 R42 该抄的能力 ⇒ 删它是**删功能**，不是清垃圾。

---

## 10. **自上而下**（owner 2026-12-27 15:35：*"避免自下而上整理，逆 GDLTDD 流程顺序而走会混乱不堪。自上而下整理，从宏观到微观，设计命名，概念体系，清清楚楚"*）

⚠ **这一节推翻本文件 §8/§9 的部分结论** —— 上一轮我在**自下而上**地改函数（先看见 `time` 就改 `time`），
方向错了 ⇒ 先把**概念体系与命名**定下来，函数与测试才是它的结果。

### 10.1 这一层的三级概念（宏观 → 微观）

| 级 | 概念 | type | 变体 = 周期？ |
|---|---|---|---|
| **0** | 系统的周期词汇 | `Interval`（**9** 个闭集） | —— |
| **1** | **系统的 bar**（管道唯一入口） | `SourceBar`（**9** 变体） | ✅ 与 `Interval` **一一对应** |
| **2** | **provider 自己的 bar** | `IbSourceBar`（**21** 变体 = IB 官方 21 个 barSize） | ✅（owner 12-01 要求补齐） |
| **3** | provider → 系统 | ① `to_sourcebar(..)`（IB 的 bar 本来就是系统周期）② **合成**（IB 五秒 bar ⇒ 目标周期） | —— |

⇒ **两条路径的终点都是系统的 bar** ⇒ **provider 的产物永远是系统的 bar** ✓ 概念自洽。
⇒ **合成的归属确定在 IB 模块**：系统的 9 个周期里**没有五秒** ⇒ 五秒 bar 过不了 `to_sourcebar`
⇒ 合成必须发生在门**之前** ⇒ 归 IB 模块（这也回答了待决 **D（provider 侧小周期合成归属）** 的这一半）。

### 10.2 命名（**一个概念一个名字，名字全部来自 type 定义**）

| 概念 | 名字 | 依据 |
|---|---|---|
| 系统的周期 | `Interval` | type 名 |
| 系统的 bar | `SourceBar` | type 名 |
| IB 自己的 bar | `IbSourceBar` | type 名 |
| IB 的五秒 bar | `IbSourceBarFiveSecond` | **变体名**（合成链的源周期） |
| bar 的时刻 | **各 type 各用各的**：`IbSourceBar.time`（**IB 的真名**）· `SourceBar.timestamp` / `DataBar.timestamp`（系统侧） | **R108**（owner 12-27）：provider 的 type 反映 provider 的实际 ⇒ 不强行对齐；两个名字在**门**那里相遇 |
| 合成 | `accumulate` | 模块既有词汇（模块头第 78 行："合成 = …accumulate arriving"） |
| 合成后的 bar | `merged_ib_sourcebar` | type 名 + 动作 |

⚠ **删掉的九个名字**：`five_second_to_one_minute` … `five_second_to_one_month`
—— 它们是 `Interval` 的 9 个变体**手工抄成的九个函数名** ⇒ **同一套事实三份名字**
（`Interval` 变体 / `IbSourceBar` 变体 / 九个函数名）⇒ **正是 owner 说的"好几套"** ⇒ 删，
一个 `accumulate(.., target_interval)` 顶掉。

### 10.3 本批（21-08-2）要改的四件事

1. **type**：`IbSourceBar.time` ⇒ `IbSourceBar.timestamp`（21 变体，同一概念一个名字）。
2. **函数**：九个 `five_second_to_*` ⇒ **一个** `accumulate(growing_ib_sourcebar, arriving_ib_sourcebar, target_interval)`；
   内部按 `target_interval` 取变体 ⇒ **删掉那个八参数函数类型**（R107 拆骨）。
3. **网格**：`sourcebar_closed(IntervalOneMinute, _)` 现在是 `True` ⇒ IB 五秒流**每根就闭合**
   （一分钟的合成会产出 12 根一分钟 bar）⇒ 该改成 `seconds % 60 == 0`。
   ⚠ **日/周/月仍是已登记的欠账**（R29 / plan 04-02，`True`）⇒ 本批**不动**。
4. **文档**：`api/interval.gleam` 的注释写着读者是"九个 `five_second_to_*`" ⇒ 随 2 一起改。

### 10.4 **不做**的事（避免绕进去）

- **不删整条 IB 链**（§9.3 已定：改形状、不改接线、不删能力）；
- **不动 `Interval` 的 9 个变体**、**不动 21 个 IB 变体**（owner 定的）；
- **不碰 `SourceBar` 的 9 变体**（管道入口）；
- **不把日/周/月的网格欠账混进本批**（R29 的账在 R29 里还）；
- **不改 `closed` 字段的语义**。

---

## 11. **batch 21-08-2（IB 合成）—— 执行记录**

### 11.1 改了什么（六件）

| # | 改 | 为什么 |
|---|---|---|
| 1 | 九个 `five_second_to_*` ⇒ **一个** `accumulate(growing_ib_sourcebar, arriving_ib_sourcebar, target_interval)` | 那九个名字 = `Interval` 的九个变体**手工抄成的九个函数名** ⇒ 同一套事实三份名字 ⇒ **R102「一个概念一个名字」** |
| 2 | 删掉 `accumulate` 的第四参 `fn(Timestamp, Float×4, Int, Float, Int) -> IbSourceBar` | **R107 拆骨**：把 `IbSourceBar` 的 8 个字段摊平成一个函数类型 |
| 3 | 变体选择收进两个私有助手 `first_ib_sourcebar` / `merged_ib_sourcebar` | **Gleam 不能泛型构造变体**（构造子逐字段收）⇒ 这是语言的事实 ⇒ 代价只付一次，不摊到九个函数里 |
| 4 | **`sourcebar_closed(IntervalOneMinute, _)`：`True` ⇒ `seconds % 60 == 0`** | **缺陷**：唯一读者是 IB 五秒合成 ⇒ `True` 让**每根五秒 bar 都闭合一根一分钟 bar**（一分钟产出 12 根）。原注释那句"one-minute bar's every arrival closes it at the source"说的是**标准门**，不是这个函数的读者 |
| 5 | 8 处文档引用已删的 `five_second_to_*` ⇒ 改 | **G3**（活动文档不能撒谎）；⚠ **owner 逐字引用区不动**（`api/sourcebar.gleam:16` 的引文） |
| 6 | `IbSourceBar.time` **不改** | **R108**：IB 的字段就叫 `time`；系统的 `SourceBar.timestamp` 是另一侧的名字 ⇒ 两个名字**在门那里相遇**（我今天一度要统一命名，**已撤回**） |

### 11.2 门禁

**172 passed · 六门禁 0 · WAE 9（基线 = 4 todo + 5 unused argument）**。
两个机制脚本**都响了**（各有一个新候选）⇒ 理由已登记：
- `merged_ib_sourcebar`（3 参）⇒ R107 清单；三个参数是**三样不同的东西**（长着的 bar / 到达的 bar / 目标周期），不是同一 record 的零件；
- `accumulate`（无生产读者）⇒ G2 清单，判为**欠账**（IB provider 未接线）。

### 11.3 留着的欠账（**本批不做**）

- **日/周/月的网格仍是 `True`**（R29 / plan 04-02 已登记的账）⇒ **日/周/月的合成目前攒不起来**（每根五秒 bar 就闭合）⇒ 本批**不动已登记的账**；
  ⇒ **后果**：§9 批次表里"九个周期各一个测试"**被修正为六个**（1m / 3m / 15m / 30m / 1h / 4h —— 日内可算的）**+ 一分钟网格 + 边界 + 形状**；
- **`accumulate` 没有生产读者** ⇒ IB provider 未接线 ⇒ 欠账（登记不删）。

---

## 12. **batch 21-08-3（binance：拆掉摊平函数）—— 执行记录**

### 12.1 **原计划被复查推翻**：不是"共享字段 record"，是**删掉那个函数**

§9 批次表原写：*"`build_binance_kline` 的 12 个参数 ⇒ 一个**共享字段 record**（按 interval 选变体）"*。
**复查后否决**，理由已补进 RULINGS（R107 推论 4）：

- 那 12 个值**本来就不是某个 record 的零件** —— 它们是**从 wire 的十二个 cell 解出来的**；
- 造一个"共享字段 record"装它们 ⇒ 这个 record **立刻被拆开装进 9 个变体**
  ⇒ 字段名照样抄 9 遍 ⇒ **"拆了装"**（R103 的载体病），只是多了一层中间物；
- ⇒ 正确做法：**删掉那个摊平的函数**，让解码**直接构造变体**。

**实际做法（Gleam 1.19.2 实测）**：**构造子是一等值** ⇒

```gleam
let kline_constructor = case interval {
  interval.IntervalOneMinute -> kline.BinanceKlineOneMinute
  …九行…
}
Ok(kline_constructor(open_time, open, high, …, ignore))
```

⇒ **解码处**的 12 个字段名只写一遍（type 自己仍然 9 个变体各一遍 —— 那是 type 的形状，R13）。

**代价**：构造子当值后**不能再用标签调用**（编译器："Unexpected labelled argument"）
⇒ 填充只能**按位置**（位置 = type 的字段序 = Binance 的 wire 序，R28）
⇒ **错位编译器抓不到** ⇒ 靠"逐字段钉真实值"的既有测试挡住。

### 12.2 改了什么

| # | 改 | 为什么 |
|---|---|---|
| 1 | **删掉 `build_binance_kline`**（13 个参数） | **R107 拆骨**（A1）：`BinanceKline` 的 12 个字段被摊平成 12 个参数 |
| 2 | 解码处按 interval 取**构造子**再填充 | 字段名只写一遍（构造子是一等值，Gleam 实测） |
| 3 | `docs/SPLIT-TYPE-ALLOWED.txt` 划掉它 | 机制从"登记在案的违规"变成"不许再出现"（30 → **29**） |
| 4 | **新增** `decode_picks_the_variant_of_the_interval_test` | **九个周期的 interval→变体映射从前无人钉**（旧测试只覆盖 1m）⇒ 错映会一直绿 |
| 5 | 文档同步 | R102.3（函数引用写 `(..)`）· R83（活动文档不撒谎） |

### 12.3 RED / GREEN 与门禁

- **RED（本批 RED 的形态 = 机制报红）**：先把 `build_binance_kline` 从
  `docs/SPLIT-TYPE-ALLOWED.txt` 划掉 ⇒ `scripts/check-split-types.sh` **exit 1**
  （报"新的拆骨候选"）⇒ **红**。
  （结构性重构没有"新行为"可写 RED ⇒ **RED 落在机制上**，不落在测试上。）
- **验证新测试有牙齿**：把 `IntervalOneHour` 故意错映成 `BinanceKlineFourHour`
  ⇒ 新测试**恰好失败**（172 passed / 1 failures）⇒ 改回。
- **GREEN**：**173 passed, no failures**。
- **门禁**：format --check ✔ · check 0 error ✔ · docs build ✔ · export package-interface ✔ ·
  test 173 ✔ · **WAE 9（基线未变：4 todo + 5 unused argument）** ✔；
  机制：R107 **29**（原 30）✔ · G2 34 ✔。

### 12.4 留着的欠账 / 下一步的判断

- **type 自己的 9× 字段抄写还在**（`BinanceKline` 九个变体各写一遍 12 个字段）——
  这是 **type 的形状**（R13：周期是闭集 ⇒ 由变体承载），不是"拆骨"；要动它就是**改 type 的形状**
  （变体持有共享 record）⇒ **影响读法**（`k.close` 要先解包）⇒ **另立一批，等 owner 一句话**；
- **WS 路径同一个洞**：`BinanceRealtimeKline` 的变体映射**也没有钉**（WS 解码器未接线 ⇒ 欠账），
  接线时**照本批的做法**（构造子当值）；
- `BinanceRealtimeKline` 目前**无人构造** ⇒ 欠账（不是垃圾，R102.2）。

## 13. **batch 21-08-4（注释引用正确性）—— 执行记录**

判据：**R83 第 4 条** —— *"每句话落盘前先问「这句话说的是系统里真实发生的事吗」。答不出就删掉重写成正面陈述"*。
凡引用已删符号、或描述已不存在的结构 ⇒ 改正；**owner 逐字引用区不动**（R83 第 2 条 + 本仓实践）。

### 13.1 本批修的 8 处

| # | 位置 | 原来的说法 | 改成 |
|---|---|---|---|
| 1 | `src/glibe/databar.gleam:161` | 引用**已删**的 `sma_stream` | `sma.sma(..)`（KDJ 的 M 现在真的走它 —— `kdj.gleam:153`） |
| 2 | `src/glibe/kdj.gleam:48-53` | 描述已不存在的**八层结构** | 正面陈述：ONE entrance 的形状 |
| 3 | `test/kdj_step_test.gleam:3-7` | 同上 | 同上（**owner 逐字保留**） |
| 4 | `src/glibe/bollinger.gleam:18-25` | 「WHAT CAME BEFORE」整段列举已删函数 | 保留 owner 逐字 + 正面陈述 |
| 5-7 | `src/glibe/binance/kline.gleam:251/377/552` | 混引 `R23 / R37` | `R13` |
| 8 | `src/glibe/ib/sourcebar.gleam:370` | 混引 `R23 / R37` | `R13` |

### 13.2 更正 §8.4：**G3-3 是误判**

`src/glibe/timeframe.gleam:315` 引用的是 **`glib`'s** `sourcebar_export.accumulate(..)` ——
那个函数**真实存在**（`glib/src/glib/sourcebar_export.gleam:41`，
`accumulate(buffer, sourcebar) -> List(SourceBar)`，正是"一次 cons、newest-first"）
⇒ **不是失效引用，代码不动**。
错在哪：扫描把**glib 的引用**当成了**glibe 的引用**（glibe 侧叫 `append_each`）。
⇒ **扫描失效引用时必须先分清"引的是谁"**（glib 是冻结的设计源，它的函数名同样算"真实存在"）。

### 13.3 R23/R37 的正确判据（混引即错）

`R23`（`Timeframe` 不自带 `symbol`/`interval`/`market_type`）与 `R37`（身份在持有者的
Dict key）讲的都是**身份**；"**周期由变体承载**"是 **R13（闭集才是类型）**。
⇒ 全仓逐处判过：说"身份/key"的用法**正确保留**（`desk.gleam` · `id.gleam` ·
`instrument.gleam` · `timeframe.gleam` · `databar.gleam` · `api/sourcebar.gleam` ·
`api/interval.gleam`）；说"周期是变体"的用法**改正**（上表 5-8）。

### 13.4 扫整个类的发现（⇒ 下一批 21-08-5）

按 owner 2026-12-01 的补课铁律（*"所有发现 = 隐藏到策略出错才爆的潜在缺陷 ⇒ 扫整个类"*），
把 §8.4 的 4 处扩到**全仓**，命中两大群**已删符号的残留引用**：

- **`Timeframe.next_idx`（R87 删掉的字段）—— 12 处**：
  `api/sourcebar.gleam:103/145/292/296` · `ib/sourcebar.gleam:374` ·
  `binance/kline.gleam:260/560` · `databar.gleam:27` · `timeframe.gleam:95/319`（owner 逐字）·
  `test/glibe_test.gleam:306/920` · `test/desk_ingest_test.gleam:62` ·
  `test/glibe/sourcebar_handover_test.gleam:85/165`；
- **`cma_value`（21-06 batch 1 删掉的函数）—— 6 处**：`leaf.gleam:25/34/45/153/154/175`；
- 另有 `sma_value`（`sma.gleam:13` · `test/glibe/sma_step_test.gleam:7/22`）·
  `five_second_to_*`（`test/ib_sourcebar_test.gleam:83` · `binance/history.gleam:264`）。

⇒ **下一批 = 21-08-5**：逐处判定"是 owner 逐字（保留）还是撒谎（改正）"，
并顺手把 `scripts/check-doc-refs.sh`（21-07-6 / 21-08-8 的既定机制）写出来，
让这类残留**下次自己叫出来**。

## 14. **batch 21-08-5（已删符号的残留 + 新机制）—— 执行记录**

### 14.1 逐处判定：20 处改正

按 §13.4 的清单逐处判"是 owner 逐字（保留）还是撒谎（改正）"：

| 已删符号 | 保留（合法命中） | 改正 |
|---|---|---|
| `Timeframe.next_idx` | `timeframe.gleam:95/319`（owner 逐字）· `databar.gleam:27`（明说字段已删）· `api/sourcebar.gleam:103` · `handover_test:165`（明说不是它） | `api/sourcebar.gleam:103/145/292/296` · `ib/sourcebar.gleam:374` · `binance/kline.gleam:260/560` · `glibe_test.gleam:306/920` · `desk_ingest_test.gleam:62` · `handover_test.gleam:85` |
| `cma_value` | — | `leaf.gleam:25/34/45/153/154/175`（6 处：3 处说它**还存在** ⇒ 撒谎；3 处是历史叙述 ⇒ 改正面） |
| `sma_value` / `sma_stream` / `kdj_value` / `kdj_stream_with` / `sigma_value` / `write_band` / `bars_listed` / `cma_recurrence` / `five_second_to_*` / `build_binance_kline` / `indicator_state` | `api/sourcebar.gleam:16`（owner 逐字） | `sma.gleam:12-16` · `sma_step_test.gleam:7/20-23` · `timeframe.gleam:98/853` · `databar.gleam:29` · `kdj_step_test.gleam:15` · `glibe_test.gleam:20` · `binance/history.gleam:264` · `ib_sourcebar_test.gleam:83` · `leaf_cma_write_test.gleam:7-11` · `handover_test.gleam:24-25` |

**idx 的真身**（改正的依据）：`archived_databar.idx + 1`（`timeframe.gleam:325-328`），第一根为 0。
⇒ `api/sourcebar.gleam:292-296` 原来说"caller 是 `desk_ingest.feed(..)`、它读 `Timeframe.next_idx`"
是**双重撒谎**：`desk_ingest.feed(..)` **不碰 idx**（它自己写明"the conversion step numbers the bar"），
真正的 caller 是 `timeframe.sourcebar_to_databar(..)`。

### 14.2 新机制：`scripts/check-dead-symbols.sh` + `docs/DELETED-SYMBOLS.txt`

- **判据**：R83 第 4 条 —— 活动文档只写系统里真实发生的事；
- **清单**：15 个已删符号 + allow 规则（owner 逐字 / 明说"已删"的行）；
- **范围**：`src/` 与 `test/` —— `docs/` 下的文件全是**历史档案**（设计记录、对话摘录、
  批次报告、STATE 快照），它们的工作就是记住历史，**包括**被删的符号；
- **会大声响**：注释里再写一个已删符号 ⇒ 报 `file:line` ⇒ exit 1。

### 14.3 这个机制差点是假的（三次修 + 一次变异测试）

1. **计数丢失**：`while read < <(grep …)` 在**子 shell** 里跑 ⇒ `hits` 加不上去
   ⇒ **命中了也报"干净"** ⇒ 改成数组；
2. **正则恒空**：清单按 `——` 分隔而脚本按"两个空格"切 ⇒ 符号里装的是整行文本
   ⇒ 合并正则匹配不到任何东西 ⇒ **恒绿**；
3. **`${!arr[@]+…}` 在 bash 3.2 不合法**（`!arr[@]` 不是变量名，展开恒为空）
   ⇒ **allow 规则从未执行** ⇒ owner 逐字区被误报 ⇒ 改下标计数 while；
4. **性能即机制**：这台机器上**每个进程启动约 0.2 秒** ⇒ "每符号 × 每文件各跑一次 grep"
   = 600 个进程 = **2 分半** ⇒ 改成**一次 grep + 合并正则** = **0.6 秒**。

⇒ **变异测试**（把 `sma_value` 故意写回注释）⇒ **报红到 file:line、exit 1**；
还原 ⇒ 绿。⇒ 这条已写进 **R109**。

### 14.4 留着的欠账 / 下一步

- `docs/` 下的活动文档**还没被机制覆盖**（只扫了 src/ test/）⇒ 那批历史档案要人工分
  "活动 vs 存档"（`docs/STATE.md` / `docs/DESIGN-*.md` / `docs/COMPARE-*.md` /
  `docs/conversation_wechat.md` / `docs/TEST-AUDIT-*.md` …）⇒ **下一批**；
- 机制只查**已删符号**；"引用了**不存在**的符号"（从没存在过的笔误）还查不到
  ⇒ issue §9 的 **21-08-8**（`check-doc-refs.sh`：裸名 / 限定名 / `(..)` 三形态）仍是原计划；
- `BinanceKline` 九个变体各抄一遍 12 个字段（type 的形状）⇒ 仍等 owner 一句话。

## 15. **batch 21-09-1：R110 —— record 取代数字 ⇒ 查表一起消失**（owner 2026-12-29）

### 15.1 owner 的话（逐字，两条）

> *"next_idx 是AI最先提出来的，但是我觉得他考虑不周，因为如果你保存 archived_databar,
> 那么不仅idx有了，而且很多其他信息也不用去查询dict（map here in Elixir）了。
> 所以实际上是用一个type record 取代一个数字，再次证明这个原则的优越性"*

> *"archived_databar 就是刚刚已经存入 databar_dict 的那个原来的 working_databar,
> and in working_datobar_archived() you have: let archived_databar = working_databar;
> let working_databar = ....."*

> *"and when you need the previous databar indicators when the next working_databar is
> working, you just use archived_databar to get it with 0 cost."*

⇒ 落成 **R110**（`docs/RULINGS.md`）。

### 15.2 事实核验（本批全部依据，无一处是我的推理）

**`archived_databar` 与 dict 里那一项是同一个值** ——
`src/glibe/timeframe.gleam:844-849`（`working_databar_archived(..)`）**一次更新**同写：

```gleam
archived_databar: Some(working_databar),
databar_dict: dict.insert(timeframe.databar_dict, working_databar.idx, working_databar),
```

⇒ **手里握着 record ＝ 握着 dict 里那一项** ⇒ 按 idx 再查一遍是纯浪费。

**上一根 bar 的指标全在那条 record 上**（0 成本）：
`sma_tiny/small/medium/large/huge` · `k/d/j/m/rsv` · `kdj_h/kdj_l`（+idx）·
`sigma_n/sigma_mean/sigma_m2` · `yin_leaf_cma/yang_leaf_cma`
⇒ `sma` / `bollinger` / `kdj` / `leaf` **已经**用 `archived_databar` 参数取它们
（`sma.gleam:118` · `bollinger.gleam:108` · `kdj.gleam:110/120` · `leaf.gleam:186`）。

**idx 的真身**（R97 已核）：`archived_databar.idx + 1`（`timeframe.gleam:325-328`），
第一根为 0 ⇒ **`working_databar.idx − 1` 那根就是 `archived_databar` 本身**
⇒ **凡"按 idx−1 查表"的代码，都是在绕路取手里已有的 record**。

### 15.3 全仓扫查表（src/ 6 处 `dict.get` 逐处判定）

| 位置 | 查什么 | 判定 |
|---|---|---|
| `desk_ingest.gleam:65` | `databar_dict[archived_databar.idx]` | **删**（本批已做）：手里就是它 |
| `sma.gleam:121` | `databar_dict[idx − 1]`（fallback） | **待删**（下一批）：上一根 ＝ `archived_databar` |
| `timeframe.gleam:538` | `databar_dict[idx − 1]`（fallback） | **待删**（下一批）：同上 |
| `bollinger.gleam:116` | `databar_dict[idx − window_size]`（**离场 bar**） | **留**：比上一根更早，窗口定义需要它（R93 §3.1.1 class B） |
| `sma.gleam:134` | `databar_dict[idx − window]`（**离场 bar**） | **留**：同上（class B） |
| `kdj.gleam:259` | `databar_dict[idx]`（**窗口重扫整段**） | **留**：算法本身需要那一段（class C） |
| `desk.gleam:65/80` · `broker.gleam:76/83/111/136` · `instrument.gleam:92` · `config.gleam:276/289/314` | 按 **id / symbol / interval** 取容器里的**另一个**对象 | **留**：键是身份，不是"手里这条 record 的副本" |

⇒ **R110 命中 3 处**（1 处本批已删，2 处下一批）；**不命中 12 处**（键不是那条 record）。

### 15.4 本批已做

1. `src/glibe/desk_ingest.gleam`：`feed(..)` 拿到 `archived_databar` 后**不再**查 dict，
   直接返回手里的 record ⇒ `gleam/dict` import 随之删除；
2. `test/desk_ingest_test.gleam` ⇒ 新增
   `the_returned_bar_is_the_one_the_archive_step_held_test`
   （钉住承诺：**返回的 bar ＝ 归档步 HELD 的那根** —— field 与 dict entry 是同一根）；
3. `docs/RULINGS.md` ⇒ 新增 **R110**（owner 逐字 + 三条判据 + 与 R107/R93/R97 的关系）；
4. 六门禁 + WAE：**174 passed · 0 失败**。

### 15.5 下一批（21-09-2）—— 完整规格，明天照做

**目标**：删掉 `sma.gleam:121` 与 `timeframe.gleam:538` 两条 **idx−1 fallback**
⇒ "上一根 bar 只有一个来源：`archived_databar`"。

**先改 fixture（否则测试会红 —— 那是缺口暴露，不是回归）**：

`test/fixture.gleam` 的 `timeframe_with(working_databar, settled_databars)` 现在
**只**把 settled 放进 `databar_dict`、`archived_databar: None`
⇒ **与生产不符**：生产里 `working_databar.idx − 1` 那根**就是** `archived_databar`。
⇒ fixture 要改成**忠实于生产**：`archived_databar` ＝ settled 里 idx 为
`working_databar.idx − 1` 的那根（没有则 `None`）。

**注意（不要凭猜测改）**：`timeframe_with` 的调用点里 idx 关系各不相同 ——
- `test/timeframe_steps_test.gleam:100` `with_working(w, [prev])`：`prev.idx = w.idx − 1` ✔
- `test/glibe/archived_databar_test.gleam:87` `with_working(second, [first])`：`first.idx = 0`, `second.idx = 1` ✔
  （但该文件 promise (b) 断言的是 `working_databar_archived` **之后**的字段 ⇒ 改 fixture 不影响它）
- `test/glibe/settings_ownership_test.gleam:117` `timeframe_with(Some(w), [bar_at(0,20.0)])`：`w.idx = 1` ✔
- `test/glibe/bollinger_step_test.gleam:93` `timeframe_with(Some(bar), [])`：`bar.idx = 0` ⇒ 无上一根 ⇒ `None` ✔
⇒ **多数调用点 idx 关系已经是"上一根"**，只有 `domain_steps_test` 三条 leaves 测试
（`working.idx = 3` · settled `[idx 2]`）需要新 fixture 提供 `archived_databar`。

**执行顺序（GDLTDD）**：
1. **RED**：先改 `test/fixture.gleam`（`archived_databar` ＝ 上一根）⇒
   跑测试 ⇒ `sma.gleam` / `timeframe.gleam` 两条 fallback **变成死代码**，
   而 `domain_steps_test` 三条 leaves 测试**仍绿**（因为 fixture 现在忠实了）；
   再写一条 RED 钉住新承诺：
   *"给一个 `archived_databar`，`sma` 不查 dict 也能算出同一根均值"*
   （把 `dict` 传空 → 结果不变 ⇒ 证明它没查）。
2. **GREEN**：删 `sma.gleam:121` 的 fallback 分支、`timeframe.gleam:538` 的 fallback 分支；
   `sma(..)` 的 `databar_dict` 参数**保留**（离场 bar 还要用，class B）。
3. **落纸**：issue §16 + RULINGS §R110 的"已落地"清单 + ROADMAP + MEMORY。
4. 六门禁 + WAE。

**不要误删的三处**（下一批的钉子）：
`bollinger.gleam:116`（离场 bar）· `sma.gleam:134`（离场 bar）· `kdj.gleam:259`（窗口重扫）。

### 15.6 本批的教训（我自己）

**我今天 looping 了**：owner 两次点出同一个事实（"archived_databar 就是刚存进 dict 的那个
working_databar"），我还在继续核别人的文件 ⇒ **owner 已经给出答案时，先把答案变成判据，
再去找命中点**，不要重新论证。
⇒ 记进 `MEMORY.md` 的失败模式表（新增一条：**owner 已给判据后仍继续核验 ＝ 浪费预算**）。

---

## 16. batch 21-09-2 执行记录（R110 判据①②收尾，2026-12-29 晚）

- **顺序**：先改 `test/fixture.gleam` 的 `timeframe_with(..)`（`archived_databar` ＝ settled 中
  `idx == working_databar.idx - 1` 的那根，无则 `None`）⇒ 旧测试 **174 passed 不变** ⇒
  写两条 RED（`test/glibe/sma_step_test.gleam` · `test/domain_steps_test.gleam`）⇒ 实测
  **`174 passed, 2 failures`**（`sma` 实得 `40.0` 应 `100.0`；`leaves` 实得结算 `Some` 应 `None`）⇒ 提交 RED commit `77ff0a5`。
- **GREEN**：删 `sma.sma(..)` 的 `previous_mean` idx−1 fallback 与 `timeframe.leaves(..)` 的
  idx−1 fallback（同时清掉两处"fallback 保留"的撒谎注释）⇒ `176 passed, no failures` ⇒
  六门禁全过、WAE 9（基线未变）、三机制绿 ⇒ 提交 GREEN commit `73ffb3d`。
- **纪律**：测试与实现分开 commit、测试在前（GDLTDD / R56 §3）。
- **21-08 系列未完成的局部批次（B1 KDJ 四元 tuple、G5-1 薄适配器、B2 config 元组、G5 文档机制、batch 5 命名）**
  自 2026-12-29 晚起**并入 Phase 22 自上而下统一处置**，不再按自下而上的批次表逐条做。
  总纲：`.planning/phases/22-top-down-rebuild/22-00-MASTER-PLAN.md`；交接：`docs/HANDOVER-2026-12-29-top-down.md`。
