# MEMORY — glibe (index; full authority: docs/RULINGS.md; dated: .workbuddy/memory/YYYY-MM-DD.md)

## Authority
Owner words > spec > legacy code > inference. Every assertion cite source line / owner quote / label 推断. No invented noun. User=emptist; I=space-bunny. glib FROZEN (code + .planning = design source, read-only); glib docs/ = banned prose (R38/R42).

## 补课铁律 (owner 2026-12-01: "这一切都是在补课，我如果没有发现这些问题，就一路隐藏下去，直到系统策略出错，投资失败")
All findings = latent defects hidden until strategy errors → real loss. Sweep the whole class, not just the named item. Do not fake-green while known gaps remain. `rest`=RESTFUL BANNED always (Phase 14 done: split history.gleam HTTP / realtime.gleam WS). Also banned: re- 前缀 (stream 单向), deprecated vocab (R45).

## Direction
Name = gl(gleam)+ib(IB)+b(binance)+be(BEAM)+e(erlang/elixir). Lineage Smalltalk→seib(CoffeeScript)→glib/idib→glibe=ONLY future project; ibOptions=Python side branch (structure NOT ported, R34). Owner 2026-12-08: owner abandoned seib because Electron 4.x was locked (cannot upgrade, "升级就完蛋") and newer Electron dropped tab-independent-process — NOT because seib structure was wrong (R34 still holds: structure right ≠ carrier survives). seib=handwritten, docs messy, "找不到也不用找". BEAM terminal platform, no rewrites. Gleam: simple+strict types+pure FP+zero-cost concurrency. BEAM-native: target=erlang; no JS/webclient/hand-written .erl; @external(erlang,…) normal. Owner 2026-12-07: "glibe和以后所有项目一样，都是单纯erlang target，不存在双重target" — 禁 dual-target（含 glib 的 dual-target plan）。 Root: a type whenever needed, no String+parser+panic shim. Since 2026-11-27 PURE DOMAIN MODEL ONLY (VU layer deleted; ingest=desk_ingest.gleam Desk→Desk). Gleam knowledge: ~/gits/gl-center skill + references/gleam-core.md.

## Process (R19 mandatory)
Before any Gleam judgement load gl-center skill + gleam-core.md IN FULL. Per module: //// naming .planning item → types → /// on every item → todo → tests RED → bodies GREEN. Six gates: format --check / check / docs build / export package-interface / test / WAE(R48). docs/ = 补课笔记; no ruling in /// until code matches. R47: docs name readers/writers of values. R50: one ownership relation per file.

## Rulings index (full: docs/RULINGS.md)
R12 floor · R13 closed sets=types · R14 src Gleam only · R15 IB=stocks/ETFs · R16–18 JS scope · R19 process · R20 Desk▸Broker▸Instrument▸Timeframe; dashboard=VIEW · R21 full ctor names, wire codes only codec · R22 Symbol=name · R23 interval in KEY · R24 Mist+Wisp=AI demo · R25 TPlus1/CPU · R26 Asset/Exchange/Market open · R27 Timestamp · R28 provider shapes+sourcebar_to_databar · R29 closed=UTC grid · R30 web clock=output projection · R31 BEAM facts≠system · R32 add field by ownership · R33 LIVE pure Desk→Desk, no actor/clock/poll · R34 seib=CoffeeScript · R35 SwiftUI in View · R36 Market/Broker not subordinate · R37 two ownership relations · R38 no rewind · R39 SourceBar→working_databar→databar_dict · R40/41 pipe=shape, subject first+returned · R42 glibe=抄glib+owner修正 · R43 推敲=核验空架子 · R44 doc-tdd · R45 no deprecated vocab · R46 TimeframeSettings deleted; config.gleam must · R47 readers/writers · R48 WAE · R49 new/create/make=bug · R50 one module=one Dict · R80 type/module by ownership · R81 functions of one ownership not scattered · R82 unit-green≠window-has-shapes, test end-to-end · R83 词法根因=AI 用词不当; stream 单向禁 re-; 活动文档只正面陈述, 被否概念禁用, 仅 RULINGS owner 逐字引用合法 · R84 Binance pair history(HTTP)/realtime(WS) · R85 Account not generic, attaches to Broker; each provider's account in own file · R86 Broker=provider identity (Binance|IB), current shell needs GDLTDD · R87 idx from Timeframe.next_idx (NOT SourceBar.idx — that was REVERSED); dict key = databar itself; gate reads idx, no compose duty · R88 NO field-wrapper accessors (field directly accessible; opaque only to hide ctor); a function returning a field is 垃圾 · R89 ETF export: per-bar term, zero codec, write ONCE at exit, no reverse; tail-recursive prepend, NO list.map · R90 naming x_to_y/y_to_x, no from(..) · R91 databar_processing settings IS the interval (no signature change) · R92 过程状态每指标一个 dict（value=异构tuple，非裸Float非wrapper ADT）取代 XXXState type; IndicatorKey type 取代 string key; 流末一次性组装 Databar. 实测见 ISSUE-2026-12-06-state-dict-feasibility.md：对方事实对(状态含Int)但方案结论不必对(tuple够用).

## Runtime & resource policy (owner 2026-12-08; full: docs/BEAM-RUNTIME-AND-RESOURCE-POLICY.md)
Parallel unit = BEAM PROCESS, not a slice of one computation; single process is serial, one core. Multi-core needs multiple processes (multi broker × instrument × interval → each its own process). BEAM never schedules GPU (official: register machine + CPU schedulers; only wx touches GPU). Owner "克制的分布式": user-level keeps part of GPU for others; CPU multi-core set to a percentage cap — concurrency must NOT assume exclusive machine. GPU policy affects plushie only; glibe compute is CPU-only.

## Measured
Gleam 1.19.2 / OTP 29. import mod.{type T, Ctor}; no T(..); custom type nominal; module-qualified ctor patterns legal, type-qualified syntax error; @external+Gleam body ok; opaque ctor cross-module private; mutual import cycle ok; fn(of:T) error; fn names can't start _; assert … as "m"; never panic/case Bool; OTP built-ins need no dep; dict key any type (dict.gleam:3-6). stdlib 1.0.5: no list.at; list.drop(xs,1) O(1) vs list.last O(n) — lists newest-first.

## Conventions
- config.gleam = user-settable values only; derived math/wire codes/UTC grid/recursion arithmetic are not settings.
- Doc volume ∝ mistakes; don't imitate glib doc mass.
- module/type placement (R80/R81): one file = one ownership relation; ask "whose reads/writes, which layer owns" before new type; don't over-split (core §11).
- Two .planning/: glib READ-ONLY; glibe archive+rebuild. Load create-plans skill before .planning work.
- "Qn2" = O(n²): banned batch full-window recompute; O(1) stream only.
- Gleam has no enum → custom/closed type; "enum" only in verbatim quotes (R45).
- LEAF = YinLeaf/YangLeaf DataLeaf ctors only; never for Timeframe/dependency末端.
- Pending decisions ONLY docs/PENDING_DECISIONS.md. .gitignore before artifacts; one concern per commit; FF push ok, force/rewrite MUST ask; never rm -rf build. Toolchain: export PATH="/opt/homebrew/bin:$PATH". sed untrustworthy (toybox) — editor exact replace / ed / awk, no blind line numbers; NO Python.

## State (branch some-list-to-dict)
- **2026-12-09 接手（hy4-flash → space-bunny）**：R93 = owner 三项 timeframe 改进
  （databar_dict 已完成 / gate 返回 SourceBar 变体 + 新增 `timeframe.sourcebar_to_databar` /
  `Timeframe.archived_databar`）。**实测纠正 hy4 时期的多处错误**：顶层四层骨架**已在**
  （owner 说的"没做出来"= Desk 之下**分析/交易两部门层**未落地）；owner 五条 human 批注
  **3 已解决 2 仍在**；WAE 实为 **9 条**、test **155**（旧文档写 8 / 145）。
  **真死字段**：`Timeframe.growing_target_sourcebar` 只写不读 → **owner 2026-12-09 已给
  用途**（同一周期未闭合 bar 的反复到达，与 provider 侧小周期合成**是两回事**）→
  Phase 20-01 实现配对；**不得删**（owner 否决过「它是错误设计」）。
  `to_databar` 住在 `api/sourcebar.gleam` 与 R71「转换函数在 timeframe」相反 = 落地遗留。
- **2026-12-09 续（owner 三条追加指令已落码）**：
  ① **历史数据取用**：glibe 已是 dict+递归（KDJ `fold_window` 逐根比较），**比 glib 的
  `list.take`+`list.fold` 优**；全仓无 list.max/min；**不得为此改算法（改=回归 R42）**。
  ② **`archived_databar` 落地**（20-02，165 passed）：A 类（上一根）零成本覆盖；
  B 类（离场 bar）/C 类（KDJ 区间重扫）按算法定义仍须查 dict；**是语义改进非性能优化**。
  ③ **纯函数只收值**（20-05 部分）：新 `leaf.cma_value` / `bollinger.sigma_value` /
  `kdj.kdj_value`；`leaf.gleam` 完全不再 import dict；`sma_stream` 转调纯 `sma_value`。
  **剩余**：退役 `sma.sma_stream`/`sma.sma_series`（生产零调用）。
  **两次读反 owner 原话的错误**（growing_target_sourcebar 是错误设计 / 假「张力」登记成
  待裁决）——教训：拿 owner 一句话当论据前，先确认它指什么，并读完同段里自己的结论。
- **2026-12-09 收尾（glib↔glibe 对比，owner 指令）**：`docs/COMPARE-2026-12-09-glib-vs-glibe.md`
  （8 节逐项，行号可核）。**待决定 3 项**（`docs/PENDING_DECISIONS.md` 决策区）：
  **B** `databar_processing` 形状（glib 接 `databar` 参数有 owner 2026-09-22 逐字 vs
  glibe 管道内转换 R40/R41）· **C** closed 判定（provider 的 `closed` vs 时钟）·
  **D** provider 侧小周期合成的归属。**两处不需要 owner**：Signal 目标态 = **四态**
  （owner 逐字 L5579；**glib 是六态**，多 Call/Put，owner 逐字里没有 → 按 owner 走；
  **owner 2026-12-09 追加：glib 六态源自 ibOptions，那个划分策略信号的方式现在不需要了**
  ⇒ 六态是历史包袱，不追）·
  `Broker` 变体（R86）。
  **重构后必看 WAE 计数**：收尾时发现自己的改动引入 4 条新警告（13 vs 基线 9）——
  `kdj.kdj_value` 的 high/low 是死参数、`leaf.cma_recurrence` 成同义函数已删。
- Phase 09 VU cleanup DONE (2026-11-27): GUI layer zero value, deleted; 23 modules, pure domain model. Phase 07 draft stash deleted — never a design source.
- Phase 10 list→dict DONE (2026-12-05): `908b668` S1 databar_dict · `19fa159` S1-rev+S3 six dicts · `8c6085c` S2 sourcebar_list · `a54501e` remove reverse · `f9c0ff0` S4 ETF export · `f7bcfa3` naming(S4) · `33a3229` R91 docs · `8e5e66c` R92 docs. 137 passed, six gates 0, WAE 8 = IB SKELETON only.
- Long conversation `docs/conversation_wechat.md` (8822 lines) extracted to `docs/CONVERSATION-WECHAT-EXTRACT-2026-12-06.md`: owner 原话 + 对方理解后参考层. Key rulings R90/R91/R92 came from it.
- **OPEN (R92)**: implement 每指标一个 dict + IndicatorKey + 流末组装 Databar; current glibe has typed state fields on Timeframe and no IndicatorKey. Owner ruled this is the target; needs issue + GDLTDD. Do NOT treat as optional.
- **OPEN (extract §4)**: Signal 三态 vs 四态 (conversation converge Buy/Hold/Sell/Watch vs current R13/R15 three); strategy 层 design (module not container / timeframe-local / Action=Signal). Both await owner 裁决.
- Lesson: owner-mandated path (read→compare→analyze→plan→GDLTDD) is the only way to find all bugs; skipping = owner points one, I fake-green another. Also: NEVER misread owner by siding with the other AI's rejected reasoning (R92 incident).
- **2026-12-11 续（owner 批注落地）**：R95 = owner 伪代码裁决决策 B（**转换是顶层管道
  的一步**，不是 databar_processing 内部；`sourcebar_gate` 只接 sourcebar；
  `sourcebar_to_databar(tf, sourcebar)`；**glib 的 `databar_processing(tf,databar,publish)`
  不移植**）→ 20-01 落地。R96 = owner kdj 批注落地：21-01 `DataBar.rsv`（**glib 没有
  这个字段 ⇒ 新要求**）· 21-02 指标接 `archived_databar`（五个函数收
  `previous_databar: Option(DataBar)`）**且 `dict.size` 从指标模块彻底消失**（owner
  12-09 点名处）；剩的 dict 读只有 B/C 类。**21-03 退役 sma 旧链 · 21-04 Signal 四态**
  待做。**教训：`list.first` 只适用 newest-first 列表（owner 约定），但本项目测试数据
  两种都有 —— 取"上一根"一律按 idx**（被对拍抓住 25.0 vs 20.0）。
- **2026-12-12 续**：R97 = owner 判 **`next_idx` 冗余**（唯一读点
  `sourcebar_to_databar`、唯一写点 `working_databar_archived`；
  `archived_databar.idx + 1` 逐拍等价。**关键**：`sourcebar_to_databar` 是管道第一步，
  此刻 `working_databar` 已归档清空 ⇒ **只能用 `archived_databar.idx`，拿不到
  `working_databar.idx`**）。**实施留到下次**（21-05）。
  21-03 已落：退役 `sma.sma_stream`/`sma.sma_series`（`sma.gleam` 现在 4 个函数，
  **不再 import dict**），基准改为**手算期望值**（10/15/25）——*退役的函数不能只为
  让测试绿而留着*。**owner 的流程批评（重要）**：我 12-11 新增测试时**又手写了一遍
  18 字段的 `Timeframe`**（fixture 警告过的"六处各抄一遍"那个病，添了第七处）——
  fixture 实测：必须（对测试）/结构合理/**写法不优化**（7 文件 import 但 ≥13 处仍手写
  全字段⇒形同虚设）/符合 BEAM 纯函数形态。**动手前先答三问**：①存在理由？
  ②实现是否正确合理？③调用点是否在正确的层？
- **2026-12-12 晚（owner 四条指正，R98）**：① **出处纠正** —— *"sma_of / set_sma_of /
  size_of are the only three places a name becomes a field"* 是 **glib 的注释**
  （`glib/src/glib/sma.gleam:6-7`），**不是 owner 的话**；owner：*"我不可能说这种烂名字"*
  ⇒ **R88 早已推翻 glib 三访问器设计**。② **方法论**：owner 逐字指我
  *"不严格执行 gdltdd，旧的测试没有提前删除，并且写新测试，就首先直接更改最终代码，
  造成测试成为追认代码正确性的玩具"* ⇒ **正确顺序：先写 RED → 确认红 → 删旧测试 →
  写实现 → 绿了再提交**；我 12-11/12 的违规：删旧函数后把旧测试**改成测新函数**、
  加 `rsv` 时**先用 awk 批量改测试**再补测试、今天**先删 src 再恢复**（全程无 RED）。
  ③ fixture **已在 `test/fixture.gleam`**；`set_sma_of` 生产零调用但是**"该被生产用、
  没接上"**（非"仅测试"，**不搬**）；**测试里的 list**：多数无妨，**有问题的是
  `fixture.timeframe_with(..., settled: List(DataBar))`** —— 造出"连续 idx 升序"这个
  生产不保证的假设（生产 dict 可缺键、顺序无关）⇒ **修法：fixture 增 dict 版 +
  一个不连续 idx 的测试**。④ **待决 E**（`SmaSeries` 与 R88 的张力）已登记，队列 3 项。
- **2026-12-12 深夜（R99/R99.1）**：owner 三问 ⇒ **R99** 记录实测：命名按「季节=Season」
  规则（类型名=领域实义词单数、构造子不带类型名前缀）⇒ **`MovingAverage`** +
  `Tiny/Small/Medium/Large/Huge` 取代 `SmaSeries`；**`sma_of`/`size_of` 各只有一个
  生产调用点且都只服务 BB 中轨** ⇒ 按 R50 翻译搬进 `bollinger.gleam`，`sma.gleam`
  只留 `sma_value`；`sma.gleam` 167 行 = 91 注释 + 5 空 + **71 实质**（代码不复杂，
  注释是 11-23 的历史沉淀，**不该删**）。**R99.1 = owner 裁决「你不要试图减少移动
  平均线」⇒ 我的方案 B 出局**，枚举保留、五个构造子全留、"任意选一条"必须保住
  ⇒ `SmaLarge/Huge` 生产零读者**更不是删的理由**。**决策 E 收敛为 E1 命名 / E2 归属**。
  **教训：提议简化前先问"这一层在保护什么能力"**（owner 11-23：任意选一条均线）。
- **2026-12-15（R101）**：owner 要求**系统复查**我那个"参数不得传 bar/dict"认知造成的绕：
  *"本来极其简单的计算，弄得非常绕，弄了n个helper function还没计算出来"*。
  **glib timeframe 的四条依据**（读出来的）：`databar_processing` **不含算术** ·
  timeframe = 记录+转移 · **写字段的步骤留在 timeframe**、域规则在拥有域的模块 ·
  `glib/src/glib/timeframe.gleam:536-541` = `leaf_cma` **返回数值**、timeframe 组装 bar、
  **不嵌套**。=> **管道层直接更新字段交给下一步；指标层参数用 custom type；glib->glibe
  只换载体**（list->dict+`archived_databar`）。**我做错三处**：①**数字游戏**
  （`sma_value` 5 个 / `kdj_value` 6 个 / `sigma_value` 6 个裸数字）②**`sma.gleam` 失去
  归属**（病根=12-11 退役 `sma_stream` 时把 owner 要的那层一起退役）③**自己发明形态**
  （`leaf_cma` 返回 DataBar => 被迫嵌套，**已回退**）。**Issue 报告**：
  `docs/ISSUE-2026-12-15-metric-layer-detour.md`；**batch 1 Leaf DONE**；
  待做 batch 2 KDJ（8 层->2）· 3 Bollinger · 4 SMA · 5 命名收尾。
  **方法论（第三次被点名）**：先检查 -> issue -> 计划 -> GDLTDD；**形态以 glib 为准，
  不自己发明**；不要"扑上去就瞎改"。
- **2026-12-15 续（R101.1）**：owner 四条新裁决 —— **管道三句**（custom type 参数 ·
  不搞数字游戏 · **直接更新 type value 交给下一步**，Gleam record 不可变⇒"更新"就是重建）·
  **只有两个 bar**（`working_databar` + `archived_databar`，重建仍叫 `working_databar`
  的 shadowing，**没有 `computed_databar`**）· **字段名是法律**（don't change them）
  **且 `next_idx` 本身已经多余**（授权删）—— ⚠️ **我的错：把 owner 12-12 的提问当裁决
  ⇒ 删→恢复→删三轮反复** · **伪造引用**（*"the dict lookup stays as the fallback…"*
  不是 owner 说的；`core §7` = `gleam-thinking-core-to-memory.md` §7 讲 panic/todo；
  已删该句，树里另外三处 core §7 准确⇒保留）· **PDCA 被藐视**（Check 的结果必须驱动
  Act **回到 Plan**，不是"再改一版看看"）。**教训第三次**：引用必须能核到出处，
  核不到写"未知来源"，**不许挂 owner 的名字**。
- **语言事实（Gleam 除零）**：`1.0 /. 0.0` = **0.0**（**不崩溃**）；`0.0 /. 0.0` = 0.0。官方文档
  `gleam/float` §"Division by zero"：*"Gleam … does not have partial functions … so
  instead division by zero returns zero"*（Pony/Coq/Lean 的行为）。⚠️ **Erlang 的 `/` 才是
  `badarith` 崩溃** ⇒ **测 Erlang 推 Gleam 会得到相反结论**（我 2026-12-16 犯过）。
  要"除零可检查"用 **`float.divide(a,b) -> Result(Float, Nil)`**（`Error(Nil)`）。
  ⇒ 推论：**魔法阈值（如 RSV 的 `<= 0.0001`）没有兜底必要性** ⇒ 用 `Result` 精确表达
  "商无定义"（idib 的 RSV=50 是语义裁决，非防崩溃）。
- **Gleam 浮点（官方文档，2026-12-16）**：Erlang target = **64-bit IEEE 754**，
  **无 NaN/Infinity**（溢出**抛错**），**除零 = 0.0**（Gleam 的定义；Erlang 的 `/` 才
  `badarith`）⇒ **业务代码不需要"防崩溃"守卫**；浮点比较用官方指定的
  **`loosely_equals`/`loosely_compare`** ⇒ **测试不要挑"能整除"的输入来掩盖真实
  IEEE 行为**（我 12-16 用 2^-20 窗口宽度凑精确 25.0，owner: "瞎搞"）⇒
  自然数值 + `loosely_equals` + 注释写明真实舍入结果。
- **第三次伪造引用（2026-12-16，`leaf_depth`）**：glibe 的 `leaf.gleam` 模块头与
  `glibe_test.gleam` 都写 *"R3 (owner verbatim): leaf_depth is a share…"* ⇒
  **R3 = `docs/RULINGS.md:34` = "CMA 当然同样是选定均线的均值呀"（关于 CMA，与 depth 无关）**
  ⇒ 张冠李戴；且 **"份额"形态是 AI 的**（owner 只说 *"how 'deep' they are? (corner to top)"*
  —— 那是**问题**不是规格）⇒ **owner: "他不在我设计之中"** ⇒ 两处标注已改；
  **形态待 owner 一句话**（建议先删函数：形态未裁决 + 生产零引用）；
  **D2（分母 sma_tiny=0）随之解决**。
  ⇒ **引用前先确认那个编号说的是不是这件事**（R101.1 的 M5）。
- **2026-12-16 修正（"重写遗漏了应用"）**：owner 逐字 *"暂时无应用，说明本来有，但是
  后来重写遗漏了应用"* ⇒ 我把"view projection 读取它"判成**幻觉读者**是**方向错误**：
  **glib 本来有 web/dashboard/wisp 应用层**，glibe 重写时漏了 ⇒ ⇒ 那些是
  **"还没接回来的读者" = 缺口，不是垃圾** ⇒ 注释改写为"那个会读它的应用层 MISSING"。
  ⇒ **两条判据必须分开**：①**这个概念/形态是 owner 说的吗**（归属，如 `leaf_depth`
  的**份额形态** ⇒ 不是 ⇒ 待裁决）②**这个读者存在吗**（存在性 ⇒ view 层**设计里有**
  ⇒ 缺口）⇒ **混用两条会把"缺应用层"误判成"AI 垃圾"**。
  ⇒ **欠账清单**（§8.7）：`leaf_depth` · `branch.lower_case_type_name` ·
  `branch.enter_exit_move` · `branch.start_end_move` · `DataBar.signal`。
- **引用规范（owner 2026-12-16）**：注释里引用 **function 必须写 `name(..)`**
  （`leaf_depth(..)`），**不写括号会被读成字段/变量 ⇒ misleading**（本项目里
  `leaf_depth`/`leaf_size`/`kdj_value`/`sma_value` 等常常同名易混）。
  **不适用**：type（`DataBar`）、field（`sma_tiny`）、module（`indicator`）——
  record update 写 `DataBar(..bar, field: v)`。**已全仓落地**（24 文件 / 232 处）。
- **`dict.size` 必须写 `dict.size(..)`**（owner 2026-12-18）：不带括号会被读成
  **"字典大小 = 零成本的字段事实"**（本项目 key 是 idx 且连续 ⇒ 看着像 O(1)）⇒
  **owner: "这是陷害我"** ⇒ 实则 `dict.size(..)` 是 **O(n) 遍历**。
  ⇒ **已落地**：`src/`+`test/` 共 10 处引用改正，并把两处**把函数当字段说**的表述改掉
  （"`dict.size(..)` are deleted" ⇒ "no `dict.size(..)` call is needed" ——
  **它从来不是字段**）。⇒ 属 R102.3 的具体危险实例。
