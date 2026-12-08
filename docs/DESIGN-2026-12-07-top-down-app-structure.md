# 顶层 app 结构与类型部署设计 — 任务第一部分（2026-12-07）

> **⚠ 2026-12-09 状态更新** —— 本文是**规格**，仍然有效；但其中若干"待做"已由
> Phase 16 / 17 落地，引用前请核当前代码：
>
> | 本文状态 | 2026-12-09 实测 |
> |---|---|
> | §5 变体 vs 独立空框架实验「待跑」 | **已跑完**（16-01，三骨架 A/B/C，实测在 `/tmp/glibe-shape-probe/`）：结论 **C = Broker 变体 + 各 provider 自己的 Account** |
> | §2.2「不在此处声明 Broker type —— 形状待实验」 | **已定**：`broker.gleam` = `BinanceBroker \| IBBroker` 变体，各 provider 的 Account 在自己文件（16-02 / 16-04） |
> | §3 缺口 1「通用 Broker / Account 空壳」 | **已修**：通用 `Account { Account }` 已废（`account.gleam` 只剩 provider 无关的空 type，待定归属） |
> | §2.2 的 `databar_processing` 管道 | 17-01 完成：不再接 `IntervalSettings` 大包，改由管道内从 `sourcebar_list` 头的 closed `SourceBar` 派生（R93 §2 另有新裁决） |
> | §3 缺口 3「`trading/` 只有 `signal.gleam`」 | **仍成立**：自动/手动两条路径与 Order/Fill 类型仍不存在 → Phase 20-03 |
> | §2.4 交易部门「需新文件」 | 仍成立 → Phase 20-03 |
>
> **2026-12-09 owner 新裁决（R93）**：§2.2 的 `sourcebar_gate` 形状被覆盖 ——
> gate 返回 **SourceBar 变体**，转换由 `timeframe.sourcebar_to_databar` 承担，转换是
> `databar_processing` 管道内的一步（R93 §2.1）。**新增** `Timeframe.archived_databar`
> 持有上一根已归档 bar（R93 §3）。
>
> **本文仍有效的核心**：S1–S12 的结构断言与出处、§4「明确不做」、§1 的级别区分
> （逐字 / 参考 / 裁决 / 推断）。**不得**因为本文部分过期就整体弃用。

> **性质**：owner 2026-12-07 指定「这一步构成任务的第一部分」——top-to-bottom 的
> 整体 app 结构与类型部署。此文是**空架子规格**（R43）：类型 / ownership / 签名 /
> `///` 文档文字。**不写 `src/`，不改 RULINGS，不设待裁决问题。**
> 按 owner 2026-11-30 规矩「设计思路出来后，计划和代码中的文档写好之后，停止，让我看」——
> 写完即停，实际建文件要 owner 看过这批规格再动。
>
> **权威**：owner 当前消息 > owner 逐字原话（标注行号）> glib 冻结设计源里
> `[user 日期]` 的逐字句 > 对方理解后的总结（参考层，绝不冒充裁决）> 我的推断（标「推断」）。
> `glib/docs/` 是禁用 AI 散文，只取其中带 `[user …]` 的 owner 逐字句。

---

## 0. 为什么要做这一层（问题定性）

owner 本次原话要点（逐字）：

- 「几个项目，有共同的缺口，就是**整体的 app 结构和类型如何部署**，这个是
  **top to bottom** 的设计」；
- 「之前做的都是 **bottom up**，AI 会在细节上搞来搞去，最后**不知道如何正确拼装**」；
- 「很多设计仅仅留在各自项目的 `.planning`, docs 等目录下，**代码框架没有**」；
- 「单一 Desk 之下，**若干层次的 type 结构**中，完成**分析**和**交易**设计，
  交易又要**同时支持自动和手动**」。

判定：这不是修工作树里四条批注（那是症状），而是把它们暴露的**根**补上——
顶层拼装规则从未落成代码框架。之前从单个函数往上猜，就是 owner 说的 bottom up。

---

## 1. 结构断言的出处（每条都能落到原话或行号）

| # | 结构断言 | 依据 | 级别 |
|---|---|---|---|
| S1 | 单一 `Desk` 是唯一顶层 Value；系统从 top to bottom 是一棵 type 树 | L5077 逐字：`"this is a type system, from top to bottom"` + 伪 `Desk(brokers: Dict(int, Broker)) → Broker(instruments, accounts) → Instrument(timeframes) → Timeframe(databar_dict, next_idx)`；HANDOFF §2 不变量 1 | 逐字 |
| S2 | `Desk→Broker→Instrument→Timeframe` **只是分析半区**（行情/Databar/Signal 生产链） | L6375 逐字：`"…you see this is just the databar processing part of the system"` | 逐字 |
| S3 | `Account` 在 `Broker→Account`，是另一半（交易/账户/资金/仓位/执行反馈链） | L6375 逐字：`"the Account managing system must find its place in Broker >>> Account, so Account module"` | 逐字 |
| S4 | 分析、交易是**两个大的部门** | owner 本次消息 | 逐字（本次） |
| S5 | 交易须**同时支持自动与手动** | owner 本次消息；UC-62 逐字 `manual … enter/exit points … focus on … AI strategy`；glib DESIGN §17.7 `[user 2026-11-01]` 逐字「以后自动交易完成了，这些就退居次要地位了。但是仍可以作为单独产品销售」 | 逐字 |
| S6 | 手动路径含**价格把关，先拦住**，属手工交易层而非声控 app | glib DESIGN §17.5/§17.6 `[user 2026-11-01]` 逐字：「价格过滤，是针对手工交易的…不仅声控 app 需要」「手工交易需要系统把关，不合适的命令，会被价格过滤修正，其实就是先拦住」 | 逐字 |
| S7 | `manual_enter`/`manual_exit` 被否的是 **Timeframe 上的两个字段**，不是手动交易本身 | 2026-10-31 逐字 `"based on this to invent fields is not expected behaviour … keep things clean"`；R11：branch 的 `enter_bar`/`exit_bar` **就是**手动进出；`manual strategy can also be re-defined as something else` | 逐字 |
| S8 | 不用通用 `Broker` / `Account` 空壳；provider 的类型定义在各自文件（**是否变体、是否独立，按实际情况定，见 S11**） | R85/R86 owner 2026-12-01 逐字：`"难道你用一个抽象的Broker去做交易？"`、`"各经纪商账户的类型定义应该在她自己的文件里面"` | 逐字 |
| S11 | **functional programming，不做 OOP 式过度抽象**；中间**不需要、也不存在**凭空抽象出来的共同 types / functions。经纪商形态**可以设计成变体，也可设计成独立模块**——owner 说的「不同 types、非 `Broker` 变体、模块各自独立」是**一个例子**（逐字 *"例如，可以这样设计"*），**不是禁令**。最终**完全根据实际情况决定要不要变体、要不要独立，不凭记忆** | owner 2026-12-07 逐字；纠正逐字 *"我是说可以设计成变体，也可设计成独立的模块，你又在篡改我的意思"* | 逐字（本次）。**旧版 S11 把示例误读为禁令，已撤销** |
| S12 | **这类设计抉择用 GDLTDD 做**：在空框架里把两种方案**各建一套 types + 完整签名 + `todo` 骨架**（GDLTDD 步①②③），**不写 body**；让编译器和调用点暴露哪一种更合理、更正确。owner 逐字：*"对于这类设计抉择，GDLTDD就是用来做这种复杂决策的，因为你用空的框架去实验两种方案，非常方便，很快就可以看出来哪一种更合理，更正确。"* | owner 2026-12-07 本次消息 | 逐字（本次）。**决策方法，不预设哪一种赢** |
| S9 | 分析链的函数序：`sourcebar_gate → databar_processing` 两个顶层函数；后者内 `indicator → leaves → branches → strategy → archive` | R39/R40/R41 + HANDOFF §1.2；glib DESIGN §15 `[user]` 逐字「那两个顶层函数」 | 逐字（裁定） |
| S10 | 每根 `DataBar` 按自身 `idx` 归档进 `databar_dict: Dict(Int, DataBar)`；`next_idx` 是给下一根的本地序号变量 | L5077 逐字；owner 2026-11-28 dict 裁定；R87 | 逐字 |

**参考层（不是裁决，实施时不得冒充）**：

- R1 `Strategy produces Signal. Account converts Signal into trading management.`（L7123）——
  对方结构化总结；方向对，但**用词与归属未经 owner 逐字确认**。
- R2 `SignalRef`（紧凑信号，Account 不接整个 Timeframe，L7092）——对方总结。
- R3 执行层动作叫 `Order` / `Fill` / `Execution`（L6387、extract §3 3.1）——对方命名建议，
  **owner 未逐字采纳**。我不据此造 type。
- R4 `TimeframeStrategy = 局部报告员 / Desk = 主管 / Account = 执行部门`（L7945-7947）——
  对方比喻。owner 本次只给了「分析/交易两个部门」，没采纳「主管/执行部门」这套角色词。
- R5 glib 设计源 `Broker — the provider's identity itself … Binance | IB`
  （switch-home-2026-10-30.md:326，经 R86 判据 1 引用）——这是**变体方案的一条先例**，
  不是定案。S11 明确变体与独立模块**都允许**，按实际情况定；此句不预设采用哪种。

---

## 2. 顶层结构（空架子规格）

### 2.1 根：单一 Desk（S1）

```gleam
/// 系统唯一顶层 Value。整棵树嵌套在它内部；没有第二个 model、影子 Desk 或 databar 搬运。
/// owner L5077: "this is a type system, from top to bottom".
/// 归属：brokers 这个 Dict 由 Desk 持有，故 get/put_broker 在 desk.gleam（R50）。
pub type Desk {
  Desk(brokers: Dict(BrokerId, Broker))
}
```

**分层读写入口**（沿树向下，每层只读写自己持有的 Dict，R50/R81）：

```gleam
pub fn get_broker(desk: Desk, id: BrokerId) -> Result(Broker, Nil)
pub fn broker_at(desk: Desk, id: BrokerId) -> Broker      // miss 时直接生空 holder（R64，不用 new）
pub fn put_broker(desk: Desk, id: BrokerId, broker: Broker) -> Desk
```

### 2.2 分析部门（S2 / S9 / S10）

分析部门 = 从外部 `SourceBar` 到 `Signal` 的单向生产链。它**不包含**账户、资金、订单、成交。

```gleam
/// Broker 的分析半区：持有 instruments。
/// R86：旧通用 Broker(instruments, accounts) 空壳被 owner 判"彻底错误"，已废。
/// S11（owner 2026-12-07）：不做 OOP 式过度抽象，不凭空造共同 type/function。
/// 经纪商可以做成变体，也可做成各自独立的 type/模块——owner 给的「非变体、独立」
/// 只是一个例子，不是禁令；按实际情况定，不凭记忆。
/// S12：变体/独立不靠讨论拍板——两套空架子并建，用编译器实测判定（见 §5）。
// 不在此处声明 Broker type —— 形状要由 §5 的双骨架实验产出，不是凭记忆写死。

/// 一个品种。身份是 Symbol KEY，不是自身字段（R22/R37）。
pub type Instrument {
  Instrument(timeframes: Dict(Interval, Timeframe))
}

/// 一个周期的行情与计算状态。next_idx 是给下一根 DataBar 的本地序号变量。
pub type Timeframe {
  Timeframe(
    databar_dict: Dict(Int, DataBar),
    // … 过程状态按 R92 每指标一个 dict，key 用 IndicatorKey
  )
}
```

**链上的顶层函数**（S9，两个；顺序固定，super 函数只调度不算术）：

```gleam
/// 唯一的 SourceBar → Timeframe 入口；不合格的 bar 在这里被拒（R38 单向）。
pub fn sourcebar_gate(tf: Timeframe, incoming: ...) -> Result(Timeframe, SourceBarRejection)

/// 主体 = indicator → leaves → branches → strategy → archive，五步皆 fn(Timeframe) -> Timeframe。
pub fn databar_processing(tf: Timeframe) -> Timeframe
```

> **归属未决的四条批注**：工作树里 `desk_ingest.feed` 混路由+计算、`sourcebar_gate`
> "isnot fixed yet"、`databar_processing` 接 12 字段 `IntervalSettings`、timeframe 已有
> `sourcebar_list`——它们是**分析部门内部**的拼装症状。顶层框架立起来后逐个按 GDLTDD 收，
> 不在本文就地修。

### 2.3 交易部门（S3 / S5 / S6 / S8）

交易部门 = `Broker→Account`，挂在同一棵树的同一层，与分析部门**并列、不互相代写**。

```gleam
/// Broker 的交易半区：账户/资金/仓位/执行反馈。
/// R85：不通用；各 provider 的账户类型定义在各自文件里。
/// S11：不凭空造共同 type/function；变体或独立都允许，按实际情况定，
/// 通用 account.gleam 的空壳不是最终形状。
/// S12：变体/独立由 §5 的双空架子实验判定，不由我预设。
// 不在此处声明 Account type —— 形状未定（见 §3 缺口、§5 实验）。
```

**两条路径，同一部门**（S5）：

| 路径 | 输入 | 规则（owner 逐字） | 落地状态 |
|---|---|---|---|
| 自动 | 分析部门的 `Signal`（AI strategy 产出） | UC-62 `"focus on … AI strategy"`；S10 信号跑在 last closed state | **未建**（glib 冻结源里自动侧 research only、无 learner） |
| 手动 | 人工命令 / branch 的 `enter_bar`/`exit_bar` | UC-62：branch 两 bar **就是**手动进出，暂不需要别的手动策略；S6 价格把关先拦住；S7 不往 Timeframe 塞字段 | **薄**：R11 的 `manual_signal` 在 bar 上写 `"buy"/"sell"/""` |

**共同边界**：desk 裁决（L7182 `"desk watches and decides"`；L7536 跨周期冲突由 desk 定），
但 "desk watches and decides" 是**消费端兜底**，不是削减 Signal 构造子的理由。

### 2.4 目录 / 文件部署（推断，待 owner 看过再动）

现有 `src/` 划分（owner 本次说「做了简单划分」）：

```
src/glibe/
  api/            # wire/符号类型（Symbol, Interval, SourceBar）
  binance/        # provider 边界：history / realtime / kline
  ib/             # provider 边界：sourcebar（骨架）
  trading/        # 目前只有 signal.gleam
  desk / broker / instrument / timeframe / databar / leaf / branch /
  indicator / indicator_state / kdj / sma / bollinger / config / desk_ingest
```

**最小方案 = 两个部门**（本层只给逻辑归属，**不先建空目录**——R80/R81 要求一个文件一条
ownership，没有真 type 的目录是假框架）：

| 部门 | 归属的既有模块 | 是否需新文件 |
|---|---|---|
| 分析 | desk / instrument / timeframe / databar / indicator* / leaf / branch / desk_ingest / api/* / binance/* / ib/* | 否（先补形状） |
| 交易 | account / trading/signal | **需**：provider 专属 Broker/Account 类型归其 provider 文件（变体或独立按实际情况定）；price checker（S6）按其 owner 落位 |

> **S11 对归属图的影响（不预设形态）**：`broker.gleam` 的通用空壳是待废占位，但**是否
> 用一个 `Broker` type（变体）、还是各 provider 独立 type/模块，不在设计阶段决定**——
> owner 明确二者皆可、按实际情况定。Desk 如何持有 broker（L5077 `Dict(BrokerId, Broker)`
> 伪代码只是"可以想象"的示意）——属 §5 双空架子实验解决的形状问题，不凭记忆预设。

> 推断：物理上是否新建 `src/glibe/analysis/` 与 `src/glibe/trading/` 子目录，
> 取决于每个新 type 的真实 ownership；不在设计阶段先搬目录。

---

## 3. 已知缺口 / 空壳（不能当成已实现）

1. **通用 Broker / Account 空壳** —— R85/R86 已判错。`Broker(instruments, accounts)` 与
   `Account { Account }` 是占位。顶层设计不能架在它上面，但形状要按 issue+design+plan 做。
2. **`src/glibe.gleam` 是 `Hello world`** —— 没有 app 入口；HANDOFF §1.2 明说当前是纯领域库。
3. **`trading/` 只有 `signal.gleam`** —— 自动、手动两条路径的类型都不存在。
4. **没有 analysis 部门目录** —— 分析链散在根级模块（按 R81 不必强搬）。
5. **四条批注** —— 分析部门内部拼装症状，见 §2.2。
6. **Signal 三态 vs 四态** —— owner 已定四态（`Buy/Hold/Sell/Watch`，L5579），当前代码三态；
   属阶段 D 实施，不是待裁决。

---

## 4. 明确不做（防设计倒退）

- **不照 glib 代码修 glibe**：glib 冻结、放弃 JS target；只取 owner 逐字指导。
- **不凭记忆预设 provider 形态**（S11）：不先造共同 type/function、不做 OOP 式过度抽象；
  变体或独立模块**都允许**，是 owner 说的「都可以」，不是我选一个。**按实际情况定**——
  方式是 S12 的双空架子实验（§5），不是我调研后拍板、也不是讨论里选一个。
- **不把对方总结当裁决**：§1 参考层 R1–R4 只作方向参考。
- **不设待裁决问题**：本次消息里 owner 已把结构讲清楚；余下是我继续读、继续设计的活。
- **不碰 `src/`**：本批只有规格；建文件要 owner 看过再动。

---

## 5. 变体 vs 独立：用 GDLTDD 空框架实验判定（S12 的落地）

**不靠我调研后拍板**（我上一版写「先研究实际情况再定」，方法错——owner 本次纠正）。
两方案并列建骨架，让编译器和调用点说话。

| 项 | 内容 |
|---|---|
| 待决形态 | Broker / Account 做成**一个 type 的变体集**，还是**各 provider 独立 type / 独立模块**（S11：两者皆可） |
| 实验范围 | GDLTDD 步 ①②③：`////` 模块文档 → closed set 写成 custom type（步②）→ 所有 fn 完整签名 + `todo as "<plan item> …"`（步③）。**不写 body，不进 RED/GREEN** |
| 隔离 | 两方案各建独立骨架，**互不污染**；选定形态后才按 GDLTDD 正式落码。实验骨架不冒充成品（推断） |
| 跑的门禁 | 步②/③：`gleam check` 0 error；步①：`gleam docs build` + `gleam export package-interface` 0；WAE 的 Todo/unused **逐条读，不归类为「骨架预期」**（`.planning/GDLTDD.md:27`） |
| 判据（**推断**，需实测与 owner 确认） | ① Desk 持有异构 broker 时是否需要 adapter/shim；② 是否冒出裸 `String` + parser + panic（项目铁律：需要 type 就建 type）；③ 一文件一 ownership（R50）是否成立；④ 调用点签名是否自然、有无为迁就抽象而多出的参数 |

> 判据表是我按既有裁决列的**推断**，不是 owner 逐字。owner 说的是「空框架实验、很快看出
> 哪种更合理更正确」——**结果由实测给出，不由这张表预先判定**。

**产物**：实验骨架 + 一份 `SUMMARY`（哪个方案更合理、编译器实测证据、文件行号），
然后才出 issue+design+plan，再进六步实现。

---

## 6. 停在何处

- 本文 = 任务第一部分的**设计规格 + 决策实验方案**。
- 下一步（owner 看过这批规格后）：① 按 §5 跑双空架子实验，实测定变体/独立；
  ② 按实验结论给 provider 出 issue+design+plan；③ 自动/手动两路径各出空架子；
  ④ 再进实现（GDLTDD 六步 + 六门禁）。
- 现在**停**，不写 `src/`。
