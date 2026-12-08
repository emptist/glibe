# 三项目演变审计 + 我的任务结构 + glibe 推进计划（2026-12-07）

> **⚠ 2026-12-09 实测更正 —— 本文多处断言已被后续工作覆盖，引用前必须核当前代码。**
>
> 本文写于 2026-12-07，彼时结论有效；此后 17-01 等工作已落地，**本文若干"实然"描述过时**。
> 2026-12-09 逐条实测的结果：
>
> | 本文断言 | 2026-12-09 实测 | 状态 |
> |---|---|---|
> | G3：`databar_processing` 接 12 字段 `IntervalSettings` | `timeframe.gleam:289` 签名已是 `fn(Timeframe) -> Timeframe`，**无参数**；`config.gleam` 的 `IntervalSettings` 已收窄为 2 字段 | ❌ 已过时（17-01 完成） |
> | G7：WAE 8 条警告 | `gleam build --warnings-as-errors` → **error: 9 warnings generated** | ❌ 计数过时（+1 = `broker_at` 的 birth todo） |
> | 六门禁基线：test **145 passed** | 实测 **155 passed**，no failures | ❌ 计数过时 |
> | 提交数表：seib 23,272 / glib 737 / glibe 475 / try_plushie 23 | 实测 seib **23,283** / glib **753** / glibe **496** / try_plushie **29** | ❌ 计数过时（提交持续增长） |
> | G2：`sourcebar_gate` 当前只 validate + 记入 `sourcebar_list`，不读 `growing_target_sourcebar` | 实测 `timeframe.gleam:232-257` 确实如此；**但 owner 12-09 已给出新裁决**（gate 返回 SourceBar 变体 + 新增 `sourcebar_to_databar`）→ 见 **R93** | ⚠️ 已由 R93 覆盖 |
> | 阶段 C：R92 容器「已落码但全仓零消费者」 | 实测 `indicator_state.gleam` 仍只被自身测试引用，**断言成立** | ✅ 仍成立 |
> | G6：无 strategy 模块 | 实测 `src/glibe/trading/` 仍只有 `signal.gleam`，**断言成立** | ✅ 仍成立 |
> | G5：Signal 三态 | 实测 `signal.gleam:24-31` 仍是 `SignalBuy/SignalSell/SignalNoSignal`，**断言成立** | ✅ 仍成立 |
>
> **一条重要的自我更正**：本文第二部分称顶层 `Desk▸Broker▸Instrument▸Timeframe`
> 结构「hy4 没做出来」。**这是错的**——2026-12-09 实测：`src/glibe/desk.gleam`
> （`Desk(brokers: Dict(BrokerId, Broker))`）、`broker.gleam`（`BinanceBroker | IBBroker`
> 变体 + 各 provider 自己的 Account）、`instrument.gleam`（`Dict(Interval, Timeframe)`）、
> `timeframe.gleam` **四层骨架均已存在**（Phase 16-01/02/04 落地）。真实缺口不是
> "没有骨架"，而是 **① `desk.broker_at` 的 miss birth 仍是 `todo`**（provider 身份归属
> feed 边界，16-04 记录）；**② 交易部门的自动/手动两条路径未实现**（16-03）；
> **③ 四层之间缺少一条把 bar 从上往下送的真实路由**（`desk_ingest.feed` 是唯一入口，
> 且 owner 批注其"一个函数塞太多东西"）。
>
> **审计文档会过期**——这是本文自身的教训。此后凡引用本文断言，必须带「实测于」时点并
> 核当前代码；R93 是 12-09 后的最新权威。

> 本文是交接审计产物，**不改 `src/`，不实施**。所有结论标出处：commit / 文件行号 / owner 逐字；
> 推断一律标「推断」。权威序按 owner 原话确定，不按我的判断调和冲突。

---

## 第一部分 · 历史演变审计（调查研究阶段）

### 1. 三条 git 时间轴（实测 `git log --reverse`）

| 项目 | 提交数 | 首 → 末 | 与 glibe 的关系 |
|---|---|---|---|
| seib | 23,283 | 2016-07-02 → 2026-06-18 | CoffeeScript 源头；结构对，settings 批评只针对 ibOptions（R34，glibe log `:166-175`） |
| ibOptions | 1,900 | 2024-02-19 → 2026-07-04 | Python 旁支；**结构未移植**（R34） |
| idib | 250 | 2026-06-29 → 2026-09-06 | Idris 中间层 |
| glib | 753 | 2026-06-18 → **2026-12-07** | 指导档案库，**不是代码范本** |
| glibe | 496 | 2026-09-21 → 2026-12-06 | 本项目；与 glib **并行分叉**，非「等 glib 定型后的完整移植」 |
| try_plushie | 29 | 2026-11-18 → 11-26 | 技术实验室；交易/分析部分按红线排除 |

**三条立即影响判断的事实：**

1. **glibe 09-21 起，glib 到 12-07 还在改**（`2b16ed0` / `8072e15` / `ab7cff6`）。
   所以不能按「当前 glib 代码」反推 glibe 该是什么；必须按概念逐段对齐。
2. **glibe 在多个概念上领先 glib，不是滞后抄袭件**：
   - provider bar 变体：owner 2026-11-19 逐字 *"定义变体才是对的，glib 是错误的，后面进行不下去；glibe 应该做好了，你可以查一下"*（`try_plushie/plushie-architecture.md` §40，commit `22cd312`）。实测 glibe `binance/kline.gleam:119` 九个变体；glib `binance.gleam:44-45` 至今单构造器 + 外部 interval 参数。
   - `sourcebar_list` 命名：glibe 12-05 落码（`8c6085c`），glib 12-07 才改名追上（`8072e15` / `2b16ed0`）。
   - `databar_dict` + R92 过程状态容器：只在 glibe（12-03/12-05/12-06）；glib 仍是 list + typed state 字段。
3. **「glib 冻结」的含义已由 owner 2026-12-07 明示，不再是待澄清项**：
   owner 逐字：*"glib确实冻结了，意思是他不会有后续开发，原因是技术路线已经放弃js target，javascript 会引诱AI coder做错事。最近一次改sourcebar_buffer to. sourcebar_list 是偿还历史欠账，AI过去违背设计要求擅自改名为buffer，为防止给后来者造成混乱，必须整体替换成正确的名字。不改变冻结的决策。"*
   - **冻结 = 无后续开发**，技术路线已放弃 JS target（理由：JS 会引诱 AI coder 做错事）。
   - **12-07 改名是偿还历史欠账**：AI 过去违背设计要求擅自改成 `buffer`，为免后来者混乱，整体换回正确名字 —— **不改变冻结决策**。
   - 对我此前推断的纠正：我曾把「12-07 三条提交」读成「冻结边界不明」。错。提交 `2b16ed0` / `8072e15` 属上述欠账偿还。
   - `ab7cff6`（dual-target plan + Binance script doc）**也已由 owner 2026-12-07 定性**，逐字：*"glibe和以后所有项目一样，都是单纯erlang target，不存在双重target"*。它是被放弃的 dual-target 路线的残留，**不属于 glibe，不构成解冻证据**。与既有裁决一致：R31 *"你去看什么javascript target完全不对路，我们是erlang 和 BEAM专属项目"*（`RULINGS.md:990`）；`RULINGS.md:2047` *"glibe 将会取代他，纯 BEAM 无 JS"*。
   - 与 §40/§41 一致：冻结 reinforce「只取指导、不取代码、不做后续开发」，不是把 glib 当回归目标。

### 2. 权威序（从 owner 原话导出，不是我选的）

1. **owner 当前陈述**，含工作树未提交批注 —— 覆盖旧裁决。
2. **glibe 已落地且测试钉住的设计**（docs + code + commit 方向）。
3. **glib 里的 owner 逐字指导**（RULINGS / DESIGN / memory 带逐字标记）—— 指导档案，**只取指导**。
4. **glib 代码** —— 仅「知道做过」，不作范本。owner 逐字：*"glib有部分成功的代码，最主要是记录了大量我的指导，但是也有大量的错误，AI纸上谈兵，计划文档搞了很多，代码完全脱节瞎写。加上依赖JS，已经停止更新，仅作为参考资料了。"*（`try_plushie/plushie-architecture.md` §41，commit `e3b8ec3`）。
5. **try_plushie 的技术实证**（能力边界、证据等级）；其交易/分析领域设计按 §0.0 红线排除。
6. **我的推断** —— 无权威，必须标注。

推论：`R91`（12-06 已提交）与工作树新批注冲突时，**新批注胜**；不得用 R91 挡 owner 的新指令。

### 3. 逐概念演变（谁先说 → 谁改歪 → 谁纠正 → 当前落点）

| 概念 | owner 最早原话 | 被改歪处 | 当前定案 / 落点 |
|---|---|---|---|
| kernel 与 state | 2026-10-24 *"I didn't asked a (state, bar) and I never will… why any state is needed?"*（glib `8f9ed89` 逐字引用） | AI 把 `(state, bar) -> state` / `push` 写进裁决，冒名 `[user 2026-09-11]` | kernel = `databar_processing`，gate = 外部 bar 唯一接口。**此 `state` 指内核参数，不是 R92 的逐指标过程状态** —— 两层不可混 |
| SourceBar 形态 | R28 *"他们两家的sourcebar绝对不同，要保留原生态，并且各自标准化"*；2026-11-13 *"基本的构成是 来源+bar名称+时间跨度"* | glib 抽掉变体、改收外部 interval 参数（§40 判「后面进行不下去」） | glibe 九变体 + `to_sourcebar` 无 interval 参数 ✅ |
| dict 模型 | 长对话 L1668 *"中间 state 用 dict…databar_dict 用 idx 做 key"*；L3342 *"中间过程在 dict 里面，最后组装 Databar"* | AI 保留 list / 每根 bar 重建记录 | glibe Phase 10 六表 dict；实测组装提速 27–31×（`ISSUE-2026-12-06-perf-state-dict.md`） |
| 过程状态 R92 | L2863 *"中间状态dict的key如果用string会有隐患，定义 pub type IndicatorKey…作为key"*；12-06 *"Dict(IndicatorKey, #(....))…each indicator state tuple into this dict"* | 我连续三次猜容器形状（`Dict(Int,tuple)` / 命名字段 / 7 槽 padding），被逐次纠正（RULINGS `:7680-7799`） | 单 dict，`IndicatorKey` 做 key，value 为固定 tuple；state 只存极值 idx、值回查 `databar_dict`；沿用 glib UC-64 摊销 |
| 结果值容器 | 12-06 *"gleam dict has to use get…not as good as flatten type Databar"* | 对方提 `DataBarPlus.indicator: Dict(IndicatorKey, Float)` | **否决**（`ISSUE-2026-12-06-databar-indicator-dict.md`）；结果值 flat 进 `DataBar`，18 字段直读 total |
| gate 归属 | R71 11-24 *"转化函数放在 timeframe定义呀…转化函数完全可以读 databar_list, 所以idx不是问题"*；*"sourcebar_gate 要读…growing_target_sourcebar…怎么把它拿走？"*；12-06 *"sourcebar_gate() as its name only return sourcebar"*（引于 `timeframe.gleam:207`） | 我在 R67 把 foreign 误读成归属禁令；R70 建议删 gate，被否 | R71 裁定留在 timeframe、不能删。**2026-12-09 owner 新裁决（R93）**：`sourcebar_gate` 返回 **SourceBar 变体**，`timeframe` 内新增 `sourcebar_to_databar` 做转换，转换在成为 `working_databar` 之前；调用位置由 AI 按 Gleam 最佳实践定（R93 §2.1 选「管道内一步」） |
| settings 归属 | R46 *"TimeframeSettings 是AI搞出来的东西…问题是他做什么，谁用他，为什么存在"*；*"config.gleam is a must"*；R91 12-06 *"the IntervalSettings…in fact is interval…you can keep it unchanged"* | 曾造空 type；后又把 12 字段大包传给每个 pipe 步骤 | **新批注覆盖 R91**：`databar_processing` 不该接这个参数；timeframe 已有 `sourcebar_list` 可知 interval，应只传 interval 信息或在此生成。**这是待推的设计工作，不是待裁决** —— owner 已给方向（传 interval 信息 / 此处生成 settings） |
| Signal 形态 | L5579 *"Action { Buy Hold Sell Watch }"*；L6375 *"Action itself is the same as Signal, but a different name"*；L7182 *"desk watches and decides"* | 三态从 deprecated 旧代码转录，`RULINGS.md:2194` 已记为错；extract §C 又误列为「待裁决」 | **owner 已定四态**；Action==Signal 不另建 type；desk 兜底在消费端。当前三态是待修缺口，**非待裁决**（见 §4 G5） |
| strategy 身份 | L5579 *"strategy is just a module of funtions…it is not a container"*；L5966 窄义、更像 indicator、不含交易管理；L6375 不建 MaStrategy/MacdStrategy；L7182 跑在 last closed state、working_databar 焦点；L7536 timeframe-local、跨周期 desk 裁决 | 无处落码（`src/glibe/trading/` 只有 `signal.gleam`）；`timeframe.gleam:303` 的 `|> strategy` 是薄适配 | **owner 已完整定案，非待裁决**；缺口是未实现。转入阶段 D 按原话落码 |

### 4. 设计应然 vs 代码实然（脱节点清单）

| # | 脱节点 | 应然（owner） | 实然（实测） | 证据 |
|---|---|---|---|---|
| G1 | `desk_ingest.feed` | owner 新批注：*"this whole thing is a mess, why should you insert so many different things into one function, and why should this function be a separate module?"* | 一个函数做 3 次身份查找 + settings 查找 + gate + birth + processing + 3 次写回 + 回读（`desk_ingest.gleam:41-86`） | 工作树 diff；R50 一文件一归属关系 |
| G2 | `sourcebar_gate` | owner 新批注：*"this function isnot fixed yet"*；R71 要求留在 timeframe、不能被拿走、消费 `growing_target_sourcebar` 配对 | 当前只 validate + 记入 `sourcebar_list`；**不读** `growing_target_sourcebar`，birth 拆到 `working_databar_born`（`timeframe.gleam:228-275`） | 工作树 diff；R71 `:7104-7160` 已如实标注「应然≠实然」 |
| G3 | `databar_processing(settings)` | owner 批注：不该接这个大包；timeframe 有 `sourcebar_list`，只需传 interval 信息或在此生成 | **已于 17-01 修复**：签名已是 `fn(Timeframe) -> Timeframe`，settings 在管道内由 `config.settings_for` 派生，每步只收它读的值 | ~~`timeframe.gleam:285-305`~~ **（2026-12-09 更正）** |
| G4 | R92 容器 | 每指标状态进 dict，流末一次性组装 `DataBar` | 容器已落码（`indicator_state.gleam`，commit `40ab7ab`），**全仓零消费者**；KDJ/Bollinger/SMA 仍用原 typed 路径 | `grep -rn indicator_state src/glibe/*.gleam` 仅命中自身；ROADMAP Phase 15 = 1/3 |
| G5 | Signal 四态 vs 三态 | **owner 已定案四态**：L5579 `Action { Buy Hold Sell Watch }`；L6375 `Action itself is the same as Signal, but a different name`；L7182 `Neither signal nor action is perfect, desk watches and decides`（desk 兜底，不减构造子） | `SignalBuy/SignalSell/SignalNoSignal` —— 三态来自 deprecated 旧代码转录，`RULINGS.md:2194` 已明确记为「本末倒置、已即时重写」的错；`R13` 只要求闭集是 type，**不规定数量** | `conversation_wechat.md:5579,6375,7182`；`RULINGS.md:155-161,2190-2194`；`signal.gleam:24-31` |
| G6 | strategy | **owner 已定案**：L5579 `strategy is just a module of funtions…it is not a container`；L5966 `narrowly used, not including trading management…more like an indicator`；L6375 `we will not build a mastrategy, macdstrategy`；L7182 跑在 last closed state / `working_databar`；L7536 timeframe-local、跨周期冲突 desk 裁决 | 无 strategy 模块（`src/glibe/trading/` 只有 `signal.gleam`）；`timeframe.databar_processing` 的 `|> strategy` 当前是薄适配 | `conversation_wechat.md:5579,5966,6375,7182,7536`；`timeframe.gleam:303` |
| G7 | WAE 警告 | glib `59-01`：抬基线让它变绿 = 禁止 | `gleam build --warnings-as-errors` exit 1，**2026-12-09 实测 9 条**：8 条在 `ib/sourcebar.gleam:804-875`（5 条未用函数参数 + 3 条 Todo found），+1 条 = `desk.gleam:82` `broker_at` 的 birth todo（16-04 记录） | 实测（按 warning 类型逐条计数）；owner 11-30 认可的 skeleton。须逐条分类，不许当「既有基线」一笔带过 |

**六门禁实测基线**：format / check / docs / export 全 exit 0；test **155 passed**（2026-12-09 实测；原文写 145 已过时）；WAE exit 1（上述 9 条）。
测试绿 ≠ 设计对 —— 四条批注正是绿状态下提出的。

---

## 第二部分 · 我在 glibe 后续开发上的任务结构（定稿）

> owner 2026-12-07 本次授权：调查是否完工由我自己推敲；完工后明确任务结构、**反复复查、
> 确实可以给出定稿**；随后加载 planning skill 制定可执行计划 = **PDCA 的 P 阶段**；
> 再用 GDLTDD 执行 **DCA**。「整个节奏你自己掌握…连续工作，直至完成。」——**无中途待批点**。

**调查阶段状态**：已完成，收口产物 `docs/EVIDENCE-INDEX-2026-12-07.md`（三个缺口补齐：
长对话全文 1759 条 ASCII 行按概念筛读 + 关键段辨声；glib 五份 docs 的 427 条 `[user …]`
逐字句定位；32 份工作日志按 owner 原话密度覆盖；三项目 git 全量时间轴）。

**第一部分（优先级最高）**：top-to-bottom 的**整体 app 结构与类型部署**。单一 Desk 之下
分**分析 / 交易两个部门**，交易同时支持**自动 + 手动**。
产物 `docs/DESIGN-2026-12-07-top-down-app-structure.md`：设计规格 + S12 双空架子实验方案
（变体 vs 独立由编译器实测判定，不预设、不凭记忆）。这是任务第一步——bottom-up 从函数
往上猜正是「不知道如何正确拼装」的根因。

> **2026-12-09 实测补记（owner 指出本文方向性误判）**：owner 2026-12-09 判定
> *"glibe中，hy4-flash 这个低质模型还是没做出来"*——指的是**顶层结构没有真正做出来**，
> 不是"骨架不存在"。2026-12-09 实测确认：`desk/broker/instrument/timeframe` 四层**类型骨架
> 已存在**（Phase 16-01/02/04 落地），但**「Desk 之下分分析/交易两部门、交易支持自动+手动」
> 这一层结构从未落地**——`src/glibe/trading/` 只有 `signal.gleam` 一个类型，没有部门、
> 没有自动/手动两条路径、没有 Order/Fill 类型（`docs/QUESTIONS-2026-12-08-trading-path.md`
> 已如实登记该缺口）。
> **真实缺口清单（2026-12-09 实测）**：
> 1. **部门层不存在** —— Desk 之下直接是 Broker，没有「分析部门 / 交易部门」这一层；
> 2. **`desk.broker_at` 的 miss birth 仍是 `todo`**（`desk.gleam:82`）——provider 身份
>    归属 feed 边界，16-04 记录，未解决；
> 3. **交易路径全缺** —— 自动/手动两条路径、`Order` / `Fill` 类型均无；
> 4. **没有从 Desk 向下的路由** —— `desk_ingest.feed` 是唯一入口，且被 owner 批注
>    *"this whole thing is a mess…why should this function be a separate module?"*。
> **因此：下一阶段的第一优先不是"补骨架"，而是"补部门层与路由"。**

**其余四层（连续执行，不再逐层停）**：

- **L0 取证层**：权威序固定；只认 owner 原话，不拿代码反推设计；每条结论落 commit / 行号 / 逐字，否则标推断。已完成（EVIDENCE-INDEX）。
- **L1 设计层**：按概念重建应然时间线；登记「当前话覆盖旧裁决」；**不设待裁决项**——A 阶段已证明所谓待裁决全是我的阅读缺口（PENDING_DECISIONS「决策1」与本次 G5/G6 都是反面教材）。设计抉择走 S12 空架子实验，不包装成 owner 的三选一。
- **L2 实现层**：GDLTDD 六步（文档 → 类型 → 骨架 → 真跑 RED → 逐个 GREEN → SUMMARY）+ 六门禁；测试 commit 在前、实现 commit 在后；一个 concern 一个 commit；补课铁律 = 一处批注当一类缺陷扫全类；防漂移靠机制（类型 / invariant 测试 / guard 变异测试），不靠自觉。
- **L3 收口层**：docs / SUMMARY / ROADMAP 同步；命名核对；WAE 逐条分类而非抬基线；「代码存在但无人用」如实登记（如 G4），不删掉当没发生。

**PDCA 边界**：P = 加载 planning skill 把上述结构拆成可执行计划（含每个 item 的 verification）；
DCA = 按计划逐 item 跑 GDLTDD 六步。P 完成不等于实现完成；DCA 完成以六门禁 + SUMMARY 为准。

**明确不做**：照 glib 代码修 glibe；用「测试绿 / 基线绿」证明设计对；把 owner 的
「可以 / 例如」升格为「必须 / 禁止」（同一会话已犯两次）；中途停下来问本可自己读穿的问题。

---

## 第三部分 · glibe 推进计划（反复探查后制定；待 owner 过目）

> 顺序原则：**先解应然、再动实然**。G1–G3 是同一批「职责与参数归属」病，必须一起裁决，不能逐个打补丁。

### 阶段 A — 设计收口（本阶段零代码；owner 已授权自掌，不再提问）

1. G1 / G2 / G3 四条批注按 owner 原话 + R50/R80 ownership **自行推设计**：不上交三选一。G3 新批注覆盖 R91；G2 按 R71「留在 timeframe、不能删、读 `growing_target_sourcebar`」推，工作树 "isnot fixed yet" 说明当前实现未到位。
2. G4：R92 容器**已定案待接线**（L1668 owner 逐字 + `RULINGS.md:7641`），不是待裁决；按 ROADMAP 15-02/15-03 实施，性能取舍用实测，不用口号。
3. ~~G5 / G6 待裁决~~ —— **撤销**：owner 已逐字定案（Signal 四态、strategy 是函数模块），转入阶段 D 实施。
4. ~~Q4 glib 冻结~~ / ~~dual-target~~ —— 均已由 owner 2026-12-07 明示结案。
5. **变体 vs 独立（S11）不靠讨论**：按 S12 双空架子实验，编译器实测判定； experimentation 只到骨架，选定后正式落码。

**撤销的假问题清单（不得再问 owner）**：
- Signal 三态/四态 —— owner L5579 + L6375 已定四态；三态是 deprecated 旧代码转录，`RULINGS.md:2194` 已记为该转录的错。
- strategy 身份/边界 —— owner L5579/5966/6375/7182/7536 已完整定案（函数模块、非容器、窄义、timeframe-local、desk 裁决）。
- glib 冻结含义 —— owner 12-07 已明示。
- glibe 是否 dual-target —— owner 12-07 已明示单纯 erlang target。
- **结论：阶段 A 不再有需要 owner 裁决的项。** 待办是实施，不是提问。

**交付**：本审计 + `EVIDENCE-INDEX` + `DESIGN` 三份定稿；`docs/PENDING_DECISIONS.md` 无需新增待决项。**owner 已授权连续执行，不在此停。**

### 阶段 B — kernel / gate / settings 归属重构（依赖 A）

一个 concern 一组 GDLTDD；不得拆成「先改一个函数看看」：

1. `B1` gate 归属与返回（G2）：先写 RED 钉住 owner 明示的行为，再改 `sourcebar_gate` / `working_databar_born` 的边界。
2. `B2` settings 传递（G3）：确定 interval 信息的唯一来源（timeframe 侧 `sourcebar_list` 的 closed variant vs 调用方传入），再逐 consumer 只传所需值，不留 12 字段大包；`config.gleam` 保留（R46）。
3. `B3` feed 拆分（G1）：按 R50/R80 判定路由归 desk / broker / instrument 哪一层，再决定 `desk_ingest` 是否保留；**不凭「看着乱」拆**。
4. 扫同类：全仓 `settings: IntervalSettings` 8 处、所有 gate 命名、所有「路由 + 计算混写」函数，逐个判定，防「只修批注点」假绿。

### 阶段 C — R92 接线与指标移植（依赖 B2 定下的状态/interval 来源）

1. `15-02` KDJ 迁 state tuple：极值 idx 入 dict、值回查 `databar_dict`，UC-64 摊销不变，禁每 bar 全窗重扫（R82 Qn2）。
2. `15-03` Bollinger Welford / SMA 五序列：按实测速度决定谁入 dict；owner *"You solve the real problem, not a stupid slogan."*
3. 流末一次性组装 flat `DataBar`；结果值仍 flat（DataBarPlus 已否决）。
4. 每个迁移做前后计时，写进 issue；不达加速目标就如实记录，不硬上。

### 阶段 D — Signal / strategy（**无需裁决**，按 owner 已定的话实施）

1. Signal 升为 owner 明定的四态：`Buy / Hold / Sell / Watch`（L5579 逐字）。L6375 明定 `Action == Signal` —— **不另建 Action type**，避免两个等价闭集互相转换（对方在 L6405 也提醒过这点，属参考层）。L7182 `desk watches and decides` 指**消费端**兜底，不是削减 Signal 构造子的理由。wire 拼写归 codec（R21），不给 `Watch`/`Hold` 留空串。
2. strategy 落为**函数模块，非容器**（L5579）：像 indicator 一样被调用/取输入/处理/存结果（L5966），产出 Signal；不建 `MaStrategy`/`MacdStrategy`（L6375）；跑在 last closed state，`working_databar` 为焦点、其余为辅助（L7182）；timeframe-local，跨周期冲突由 desk 裁决（L7536）；不含账号/订单/风控/执行。
3. 每项落码前先把 owner 原话钉进 RED 测试；不凭我或对方的总结图补语义（`Hold` 与 `Watch` 的区分只在对方总结层 L5824-5848 / L6312-6319，**owner 未逐字定义其差别** —— 该差别标参考层，不冒充裁决）。

### 阶段 E — 收口

六门禁全跑（WAE 目标 exit 0，逐条消灭 IB skeleton 的 todo / 未用参数，或由 owner 明示保留哪些）；docs / ROADMAP / SUMMARY 同步；guard 做变异测试证明会红。

### 计划的自检（防我重犯）

- 本文每个断言有出处；无出处的已标推断。证据全集见 `docs/EVIDENCE-INDEX-2026-12-07.md`。
- **连续执行**：阶段 A → P 阶段（planning skill）→ DCA（GDLTDD），中途不停等批准；owner 只抽查。
- 不把 glib 当目标状态；唯一回归目标是 owner 当前原话 + glibe 最新裁决。
- 不用「145 passed」「8 条是基线」当质量证明。
- 本审计是**地图不是替代品**：每个具体模块进 DCA 时仍按 GDLTDD 步①重读该模块源码与测试。

