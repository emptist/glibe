# 22-00 MASTER PLAN — glibe 自上而下骨架重建与现有实现处置（总纲）

> 生效日：**2026-12-29**。地位：当前 `.planning/` 下**唯一活跃总纲**（PDCA 的 P）。
> P 的 plan skill = **`planning-and-task-breakdown`**（owner 2026-11-26 点名）；
> `create-plans` 顶部自带 owner 2026-12-21 的 WorkBuddy 禁用声明 ⇒ **不加载**。
> 落盘沿用项目既有 `.planning/` 结构（不迁 `docs/planning/`）。
> DCA 方法 = **GDLTDD**（`gleam-document-led-tdd` + `.planning/GDLTDD.md`，其中 WAE 基线口径已按本阶段基线修正）。

---

## 0. 为什么开这一阶段（owner 原话）

owner 2026-12-29 逐字（切换模型为 kimi-k3.2-Flash 后下达的工作方针）：

> *"注意之前低智商AI在没有做好整体的布局之前，开始了局部的implementation，你需要先暂时保留，并快速清理一些明显错误，然后清晰地在文档中记录清楚，并着手自上而下的 skeleton 搭建和 unit test编写，之后自上下下实现，最终对现有的implement该如何处置就如何处置，包含采纳，部分采纳，替换，局部替换，移动到过期代码目录，乃至测试完成后删除废弃代码。"*

（"自上下下"按上下文即"自上而下"。）

**一句话策略**：现有实现**暂时保留并继续编译运行**；先立**宏观概念与顶层类型/管道契约的空骨架**（GDLTDD 步①②③），
让编译器报 gap list 并反向走 import；按 **RED → 自上而下逐体填 GREEN** 推进；
最后按 **§5 处置表** 对现有实现落刀（采纳 / 部分采纳 / 替换 / 局部替换 / 移入 `deprecated/` / 测试全绿后删除）。

**不推倒重来的理由**：现有递推核心（SMA O(1) 递推、KDJ 摊销 O(1) 与 `fold_extrema` 一次递归、BB σ 状态、`leaf`/`branch` 识别）已被手算测试钉住且 N1–N7 与 glib 对齐；
推倒重来只会重犯"底层身体再写一遍、顶层仍然拼不起来"的病。**要重立的是上层拼装与类型归属，不是把算对的数学也扔掉。**

---

## 1. 项目渊源与路线（写死，防新会话跑偏）

1. **谱系**（owner 逐字，`README.md` "Name and lineage"）：
   `Smalltalk（源已失）→ seib(CoffeeScript) → [分岔：侧支 ibOptions(Python+Pandas，只取手工策略/需求细节) ] → glib → idib → glibe`。
   - **`glib` = 冻结的设计源**（只读快照：它的 `src/`、`.planning/`、`docs/` **都可以引用**，都可能包含 owner 指示；
     **不是禁用 `glib/docs/` 散文** —— owner 2026-11-20 逐字：*"你引用 glib 文档和代码都可以，因为他们已经冻结了"*）。
     **glib 冻结的真因**（owner 2026-12-29 逐字，见 `docs/RULINGS.md` 末尾更正条）：① 在 JavaScript target 环境下，之前的 AI 往往受 JS/TS 影响导致 Gleam 代码和设计走岔路；② 没有采用 GDLTDD 开发流程，文档所记录的 owner 设计与 AI 实际写的代码经常脱节，命名也容易混乱。
     ⇒ **使用纪律 = 文档与实现对照着读（R38 #3：*"文档写对了是因为我教的，代码写成什么样，AI自己都不清楚"*）**：文档和代码都可能是线索或 owner 指示的载体，引用前核到 owner 原话与对应实现，不盲信脱节的一边；效力排序仍是 **owner 当前逐字 > owner 历史原话 > glib 文本/实现（对照后）> 推断**。
     **`glibe` = 唯一未来项目**（Gleam + BEAM，无 JS），形态以 glib 为参照 + owner 在 glibe 的修正（R42/R104/R111）。
   - **名字**：`gl`(Gleam) + `ib`(IB) + `b`(Binance) + `be`(BEAM) + `e`(Erlang & Elixir)。
   - **归宿**：*"我用了几十年时间，从Smalltalk出发，归宿到BEAM，以后不会再变化了。"*（owner 2026-11-21）
   - **产品目标**：简化 Smalltalk 设计、去掉研究平台部分、保留最简化实用的技术指标体系、新增多 broker 支持、新增 AI 策略模块。
2. **路线 law R111**（owner 2026-12-29 逐字，全文 `docs/RULINGS.md` R111）：
   - 未来项目都以 **BEAM** 为主，主用 **Gleam** 与 **Elixir**；
   - **Gleam 为主要语言**（对人类更清洁极简）；**Elixir 经测试 AI 不容易犯错**（owner 实测判断）；
   - **本项目 = Gleam + BEAM 版**（`target = "erlang"`，单 target，禁 dual-target/JS）；
   - **exib 条件开关**：glibe 开发成功 ⇒ **不再继续开发 exib**；glibe 失败 ⇒ 以 glibe 的积累为蓝本，让 AI 用 **Elixir + BEAM** 开发 exib。
   - gl-center 四份 canonical（README rule 1 / WORKFLOW §0·§2.3 / SKILL.md / EDLTDD route note）已按 R111 改毕并提交（gl-center `5a7a8d5`）。
3. **权力顺序**（违反它制造了本项目大多数错误）：
   **owner 当前话 > owner 已记录逐字（RULINGS 带引号与出处） > 设计规格 > glib 冻结代码/`.planning`（只作形态） > 我的推断（必须标"推断"）**。
   提问 ≠ 裁决（F3）；AI 自己造的垃圾自己写 issue 查根因，不把"A 还是 B"推给 owner（MEMORY）。

---

## 2. 现状基线（2026-12-29 实测，非记忆）

- 分支 `some-list-to-dict`；`src/` 下 **27 个 `.gleam`**（26 个在 `src/glibe/` 下含子目录 + 入口 `src/glibe.gleam`）；
  `test/` 下 **23 个 `.gleam`**。
- **`gleam test` = 176 passed, no failures**；`format --check` / `check` / `docs build` / `export package-interface` 全 0。
- **WAE 基线（22-08 GREEN 起核正为 8；22-03 初始快照为 9）**：IB SKELETON 基线 = **8 条**（3 `Todo` + 5 `Unused function argument`，全在 `src/glibe/ib/sourcebar.gleam`）；
  原 `src/glibe/desk.gleam` `broker_at` 1 条 Todo 已随 22-08 删除 `broker_at` 消项（miss birth 改由 `ingest_sourcebar` 的 `missing_broker` 承担）。
  22-08 GREEN 实测总 WAE = 13（基线 8 + `price_filter` 2 + R115.1 暂停的 `trading_management` 3）；历史 9 的分布为 4 `Todo` + 5 `Unused`；
  计数看编译器汇总行，别 `grep -c` 把 `error:` 汇总行多算 1。
- 四机制绿：`check-split-types.sh`（R107，29 条已登记）· `check-dead-code.sh`（G2，34 条已登记）·
  `check-dead-symbols.sh`（无残留）· `check-provider-boundary.sh`（22-01 新增，内层零 provider import）。
- **本轮已完成的"快速清理明显错误"（已做，不必再做）**：
  1. R110 三处"为上一根/刚归档根去查 `databar_dict`"全部清零（`21-09-1` `e5facc8`；`21-09-2` fixture 忠实化 + RED `77ff0a5` → GREEN `73ffb3d`）。
  2. 根级空壳 `src/glibe/account.gleam`（`pub type Account { Account }`，0 字段、0 import 引用、`////` 虚构 `broker.get_account` 读者）与
     空目录 `src/plushie_view/`、`src/plushie_update/`（各只有一个 0 字节 README）已 `git mv` 到 `deprecated/2026-12-29-placeholder-cleanup/`。
  3. 撒谎/过时文档与注释改正：`README.md`（109 tests、plushie 目录描述）· `.planning/GDLTDD.md`（WAE 0 vs 基线 9 自相矛盾、09-clean-up-vu 指针）
     · `.planning/BRIEF.md`（`create-plans` 约束）· `docs/PENDING_DECISIONS.md`（收敛到真正待答的 **C** 和 **E1**；关闭 B 与 D）
     · `src/glibe/kdj.gleam` `////`（"K/D/J 从 idx−1 读缓存"撒谎）· `src/glibe/timeframe.gleam` `sourcebar_gate` `///`（"gate reads its OWN field" 等乱句）。
  4. `src/` 里 **owner 的 `<**human: ...>` 批注一条未删**（它们是设计输入，全部保留，见 §6 清单）。
- **模型分工**：owner 指定以后以 **kimi-k3.2-Flash** 为主，限时免费模型只做简单工作。

---

## 3. 自上而下的概念与边界宪法（只定边界与归属，**字段与签名细节留给各模块 `////`/`///` 的 GD 步**）

> 铁律（WORKFLOW §2.2/§2.3）：计划**不预写** struct 字段清单和函数签名 —— 双写必漂移（R46 `TimeframeSettings` 学费）。
> 本节只规定**层、归属、禁跨线**与**判定任务**。

### 3.1 两个时代 + 一条门链（owner R95 / R108 / R39）

- **时代一 = `SourceBar`**（原料标准形，9 个变体对应 9 个 `Interval`；各 provider 有自己的原生 bar type：
  `IbSourceBar` 21 变体、`BinanceKline` 9 变体、`BinanceRealtimeKline` —— R108：原生 type 反映源真形状，`IbSourceBar.time` 不强行改成 `timestamp`）。
- **门 = `timeframe.sourcebar_gate(sourcebar:)`**：纯门，只过 `SourceBar`（R95 owner 伪代码），返回合格 `SourceBar` 或拒绝原因；不碰 `Timeframe`、不碰 `idx`、不算指标。
- **交接点 = `sourcebar_to_databar`（两个时代相遇）**：owner R95 把交接放在门后、`databar_processing` 前，用 Timeframe 作 subject 更新 `working_databar`。
  现状核对：`timeframe.sourcebar_to_databar` 负责 `[sourcebar, ..sourcebar_list]`、算 `ordinal = archived_databar.idx + 1`（None → 0），
  并调 `api/sourcebar.to_databar(sourcebar, ordinal)` 造 `DataBar` ⇒ **职责不重复**（一个算序号/写 Timeframe，一个构造 record），**采纳此分工**。
- **时代二 = `DataBar`**（内部计算载体）。管道只运 `Timeframe`（R40/R41）：`subject` 在前、返回同一 subject 的新值；
  正在算的那根 bar 放 `working_databar` 字段，上一根 bar 放 `archived_databar` 字段（**0 成本，禁 `idx−1` 查表**，R110）。

### 3.2 顶层 type 树与两个部门（S1–S11，见 `docs/DESIGN-2026-12-07-top-down-app-structure.md`，部分已落）

- **根**：单一 `Desk` 是唯一顶层 Value（S1：`"this is a type system, from top to bottom"`）；无影子 Desk、无第二 model。
- **分析部门**：`Desk ▸ Broker ▸ Instrument ▸ Timeframe`。
  - `Broker` 现为变体 `BinanceBroker | IBBroker`（16-01 三骨架实验结论 C），各带 `instruments` 与 provider 自己的 `accounts`（R85/R86/S8）。
  - **身份在持有者 Dict 的 key，不在子 record 的字段里**（R37：`Timeframe` 不知道自己叫 `Interval`，`Instrument` 不知道自己叫 `Symbol`）。
  - **provider 原生 bar 类型不得进入 `Instrument` / `Timeframe` 及更深内层**（owner 原批注 law，原文见 `docs/ISSUE-2026-11-29-provider-type-in-instrument.md` 与 `docs/RULINGS.md`；批注已按 R116.1 在代码修复后从 `src/` 移除）：
    现状 `instrument.gleam` 已无 provider import（已核实）⇒ 22-01 把这条做成**守门机制**，防以后再漏。
  - **两个数据库表面类（S9/R95）**：顶层只调度不算术；内管 `databar_processing` 跑在 `working_databar` 上、**不负责归档**，
    归档在外管最后一步 `working_databar_archived`（owner R95 伪代码原文）。
- **交易部门**：挂在 `Broker ▸ Account`（S3），与分析部门并列、互不代写（S4）。
  - **两条路径**（S5）：自动 = 分析产出的信号经裁决进账户；手动 = branch 的 `enter_bar`/`exit_bar`（R11：*"branch 两 bar 就是手动进出"*）。
  - **手动价格把关先拦住**（S6，owner 逐字：*"价格过滤，是针对手工交易的…手工交易需要系统把关，不合适的命令，会被价格过滤修正，其实就是先拦住"*）——
    属交易部门的价格检查层，不塞 `Timeframe` 字段（S7：owner 否掉的是 `manual_enter`/`manual_exit` **字段**，不是手动交易本身）。
  - **裁决词**：owner 有 *"desk watches and decides"*（L7182/L7536，跨周期冲突由 desk 定）——属消费端兜底。
  - **用词警戒（F4 防线）**：`Order`/`Fill`/`Execution`、`SignalRef`、`TimeframeStrategy = 局部报告员` 这些**出现在对方 AI 总结里，owner 未逐字采纳**
    （DESIGN 文档 §1 参考层 R1–R4 已自证）⇒ 骨架命名**只能**取 owner 逐字词；`Order`/`Fill` 若在 glib 冻结 `.planning` 的 `[user]` 句里也查不到，就不建这两个名字的类型，留到骨架评审点问 owner。

### 3.3 信号形态（已核到的原文，勿混名）

> **现状更新（22-06 已闭环；2027-01-01 按 R116.4 补注）**：`Action` 四态（`Buy`/`Hold`/`Sell`/`Watch`）与 `DataBar.action` 已落地于 `src/glibe/action.gleam` / `databar.gleam`，`src/glibe/trading/signal.gleam` 已不存在。下方旧 audit 文字留作历史过程记录，命名以 `src/glibe/action.gleam` 与 R112 为准。

- 现状代码 `src/glibe/trading/signal.gleam`：`Signal { SignalBuy | SignalSell | SignalNoSignal }`（3 态，且 `DataBar` 上有 `signal` 字段）。
- owner 2026-12-09 逐字（`docs/RULINGS.md` "Signal 六态" 节，约 :8368）：*"glib六态源自ibOptions目前不再需要那样划分策略信号了。"*
- 同节 AI 引用指向的目标态：owner 长对话 L5579 的 `Action { Buy Hold Sell Watch }`（被引作"owner 已定四态"），
  `docs/DESIGN-2026-12-07-top-down-app-structure.md` §3.6 也写 `Buy/Hold/Sell/Watch`。
- **GD 步必核（任务 22-02，不写码前完成）**：回查 L5579 对应的长对话原文（在 `docs/` 的微信/长对话提取文件或 RULINGS 原始段中找 `Buy Hold Sell Watch` 的逐字上下文），
  确认：① 四态名字与 type 名（`Action` 还是 `Signal` —— R102 字段/类型名是法律）；② 它写在 `DataBar.signal` 还是独立信号载体；
  ③ 现有 `strategy`（yang 识别 buy / yang 退出 sell / 否则 NoSignal）如何映射到四态（Hold 与 Watch 各自由谁产生？**若 owner 原话没说映射规则，不自己编映射**）。
  **若核完仍缺映射规则，作为一次一问的唯一问题写进 `PENDING_DECISIONS.md`（或并入既有待答项一起呈给 owner），绝不靠猜填 `Hold`。**

---

## 4. GDLTDD 自上而下如何落地到"已有身体的代码"上（本阶段方法核心）

owner 给了 GDLTDD 标准六步（`.planning/GDLTDD.md`）。当模块**已经有 body** 时，按下面的**并存改造法**，避免三种典型翻车：

1. **绝不用一套平行模块名另起炉灶**（R102 一个概念一个名字；另建 `TimeframeV2` / `NewDesk` 就是制造第二套词汇）。
2. **分层做契约先行，而不是一把梭把所有 `src` 改成 `todo`**（那样会让 176 个测试集体撞 `todo`，分不清是设计错还是测试错）。
   每一层的标准动作（严格顺序）：
   - **Step A（GD 契约落盘）**：在本阶段目录写该层 `NN-MM-PLAN.md`（任务卡）+ 目标模块的 `////`/`///` 契约文本与完整 type/签名草稿（**注明 owner 出处或 glib 出处**），
     并列出被本层取代/作废的旧函数与旧测试清单（**先列清单，不改测试期望数字**）。
   - **Step B（Skeleton 形态就位）**：对**新建的欠账模块**（树里没有旧 body 的）：直接 `////` → types → `///` → `todo as "<plan item>"`，
     跑 `gleam check` 收集编译器 gap list（缺 type、类型不匹配、归属错）→ **反向走 import 到顶层**补骨架 → 写**形状测试**（只把函数绑到显式类型 `fn(...) -> ...`，**不调用 `todo`**）→ 跑 `gleam check` / `format --check` / `docs build` 确认 0 error。
     对**已有 body 的模块**：在分支内把**本批要替换的函数**改成新签名 + `todo as`，同时把**暂时不采纳的 body 保留在原文件（private）或移 `deprecated/`** 备查，
     调用点改接新签名，`gleam check` 到 0 error；WAE 逐条读，确保 todo 只属于本批计划内函数，**不允许拿 `_` 把没接上的参数静音藏起来**（R48）。
   - **Step C（RED）**：写钉**行为承诺**的新测试（手算期望值、具体字段值、Dict 状态变化、拒绝/拦截结果）；删除**已被取代前提的旧测试**（整段删或改写到新类型，**绝不把旧测试改测新函数名凑绿** —— F2），
     **真跑 `gleam test` 看到红**，把真实 `N passed, M failures` 数字与失败行写进 SUMMARY。**先提交测试 commit（只含 `test/` 与 fixture）**。
   - **Step D（GREEN，自上而下填 body）**：一次填一个 body → compile → 下一个 → `gleam test` 全绿；每填一个 body 看 WAE 清单减少对应项。
     处置判定同时执行：§5 处置表中定为"采纳"的 body 直接沿用或从存档原样搬回（不借机重写算术）；定为"废弃"的旧代码**在测试全绿后删除或移 `deprecated/`**。
     **提交实现 commit（只含 `src/` 与被允许同步的非测试文件）**。
   - **Step E（Act / 落纸）**：更新 `ROADMAP.md` 勾项、本目录 `NN-MM-SUMMARY.md`（含 RED/GREEN 数字、commit hash、偏差按 5 规则归类）、
     `docs/STATE.md` 新增当日实测节、`.workbuddy/memory/` 当日日志追加；及时 FF push。

3. **旧测试的三类去向**（owner 2026-12-24：*"不要沿用以往的 test"* 的正确读法 = 不沿用测被否前提的旧测试，不是把算对的数学断言也扔掉）：
   - **钉数学/格式真值的**（KDJ/SMA/BB 手算值、IB/Binance 解码字段、五秒合成聚合、ETF 二进制往返）：**采纳其期望值**；签名变了只改构造输入的方式，手算结果一个数字不改。
   - **钉被取代结构的**（如测 `databar_dict` 按 `idx−1` 顶替 `archived_databar`、测已删函数签名、只测"能编过"的过期形状断言）：**删掉，换写新 RED**（删掉写进 SUMMARY 与 commit message）。
   - **fixture**：`test/fixture.gleam` 继续作为测试唯一集中拼 record 的地方，但**必须与生产不变式一致**（本轮 `archived_databar` 已改齐）。

---

## 5. 现有实现处置总表（逐模块/逐组，初始裁定；GD 步凭编译器证据改判时写进 SUMMARY）

**处置档位**（owner 指定的六种，本文固定简称）：
`采纳` ｜ `部分采纳` ｜ `局部替换` ｜ `替换` ｜ `移入 deprecated` ｜ `测试绿后删除`。

### 5.1 根与身份/配置/容器层

| 目标（文件） | 初始处置 | 依据与具体动作（GD 步在 `////` 里定死字段/签名） |
|---|---|---|
| `src/glibe.gleam`（`main` 现为 `echo "Hello, world!"`） | `局部替换` | 现阶段是纯领域库（无 actor/clock/poll，R33）。骨架阶段给它与"顶层 app 入口"相符的诚实说明；真正的驱动/触发接线属应用层欠账（见 5.5），**本阶段不发明 `main` 里的并发循环**。 |
| `desk.gleam` / `broker.gleam` / `instrument.gleam` | `采纳` 类型与三件套读写，按骨架复核 `broker_at`/`instrument_at`/`timeframe_at` 的 miss 行为 | 三者 `get_*`/`put_*` 符合 R50（谁持有 Dict 谁写）。**核查点**：`*_at` 在 key 缺失时"生一个空 holder"（注释引 R64）—— GD 步核 R64 原文；若只是为方便调用点绕过 `Option`/`Result` 而造默认值（R49 同族），改为返回 `Option`/`Result` 或仅在确有"懒生长"owner 原话处保留。`desk_ingest.gleam` 顶层 `broker_at` 的 reader 也要一并核。 |
| `src/glibe/account.gleam`（根级通用空壳） | **已处置：移入 `deprecated`** | 本轮已移 `deprecated/2026-12-29-placeholder-cleanup/`（R46 同款 0 字段 0 读者空壳）。 |
| `src/plushie_view/`、`src/plushie_update/`（0 字节空目录） | **已处置：移入 `deprecated`**（未来按 R116.6 重建 UI 骨架，不恢复旧空目录名） | **UI law 更新（R116.6，owner 2027-01-01 第 6 条）**：UI 采用 **Plushie**（先遣 `try_plushie` 已验证）+ **`bar_stream_chart`** 库；边界归属与骨架见 `docs/DESIGN-2027-01-01-overall-architecture.md` §2/§5。R30（时钟显示=输出投影）与「View 纯 functional + value types」（R35）继续适用。 |
| `api/interval.gleam` | `采纳`（22-08 与 22-14 已闭环） | `Interval` 9 变体保留（R13/R21 闭集全名）。`all()` 与 `covers_all` 等配置表校验族已于 22-08 删除，改为 `config` 两个 9 臂穷尽 `case` 函数；owner "头上长头"批注已按 R116.1 移除（原文见 `docs/ISSUE-2026-11-30-interval-all-list.md`）。`sourcebar_closed` 日/周/月已按真 UTC 网格落地（22-14b），R29 市场会话/DST 仍另列市场日历债。 |
| `api/sourcebar.gleam`、`api/symbol.gleam`、`id.gleam` | `采纳` | `SourceBar` 9 变体 + `SourceBarRejection` 闭集 + `validate` 不修复只拒绝（R8/R38/R39）；`to_databar` 作为 record 构造函数（R49：名字是 `to_databar` 不是 `new`，合规）。`to_sourcebar` / `from_string` 命名符合 R90（`x_to_y` 允许）。 |
| `config.gleam` | `部分采纳` | `Settings`/`IndicatorNumbers` 等保留（R46：settings 不占 Timeframe 字段；`databar_processing` 派生 settings 并只传各步所需）。**待办**：① `SmaSeries` 改名挂**决策 E1**（owner 回"甲"才改 `MovingAverage` + 去前缀构造子；回"乙"保持原名 —— 若 owner 一直没答，骨架阶段先用现状名 `SmaSeries`，不阻塞）；② `per_interval` 返回 `#(SmaSeries, Int)` 四/二元组：若 E1 批准改名且拆 tuple 合理，定义 per-interval 默认配置的小 record 或直接用 `IndicatorNumbers` 表达（R103 严禁数字 tuple；这是 `SmaSeries` + `branch_exit_leaf_size` 的一对值，GD 步定 record 名并删 `SPLIT-TYPE-ALLOWED.txt` 的 `config.gleam:per_interval`）。 |

### 5.2 分析部门核心（Timeframe 与指标、叶、枝、Move、信号）

| 目标 | 初始处置 | 依据与具体动作 |
|---|---|---|
| `databar.gleam`（`DataBar` 类型） | `采纳`（字段随契约核） | 纯数据 record；`sma_*`、`bb_*`、`sigma_*`、`rsv`、`k/d/j/m` 及其 idx、`yin/yang_leaf_cma` 均在 bar 上（符合"指标算完写回 bar，下一根读上一根的 bar"）。`signal` 字段随任务 22-02 的四态核查结果走（若 type 名/构造子改 → 这里 `局部替换` 字段类型与默认值）。 |
| `timeframe.gleam` — `Timeframe` type、`working_databar_archived`、`sourcebar_gate`、`sourcebar_to_databar`、`sourcebar_ingested`、`bar_admitted`、`indicator` | `采纳` 骨架形状，`sourcebar_gate` 局部核 `<**human: this function isnot fixed yet**>` | 外管三步 = R95 owner 伪代码；内管 `databar_processing` 形状 = `fn(Timeframe) -> Timeframe` 纯函数（R40）。`sourcebar_gate` 现为 `sourcebar.validate(sourcebar)` 一步包装 —— GD 步核它是否有独立存在必要（owner 亲自把 `sourcebar_gate(sourcebar:)` 写进伪代码 ⇒ **保留独立函数名**，但把 `///` 里未定的描述写死，并把 `<**human:>` 原话保留在上方）。 |
| `timeframe.gleam` — `databar_processing`、`leaves`、`branches`、`strategy` 及三个 `calc_*` 薄适配器 | `部分采纳` / `局部替换`（21-08-6 G5-1 并入这里） | owner 批注（`databar_processing` 上方）要求"from `sourcebar_list` head 知 interval、只给各步它读的 settings" ⇒ 现状已按 `IndicatorNumbers` / 单个 Int 传参，**复核**是否还有多余参数。`leaves`/`branches` 目前收裸 `Int branch_exit_leaf_size`：骨架阶段对照 owner R95 内管伪代码（`calc_sma_tiny(...)` → … → `apply_manual_strategy`）确定内管步骤的**统一签名形状**（R40 管道形状一致 vs R40-A 额外参数 —— 统一成 `fn(Timeframe, ...) -> Timeframe` 的哪一种，以 owner 逐字/gib 形态为准，**不自己发明新 shape**）。`strategy` 与 `manual_signal` 随四态契约改（owner 伪代码提到 `apply_manual_strategy`）。 |
| `desk_ingest.gleam` | `局部替换`（候选归并，骨架阶段裁定） | owner `<**human:>` 原话批注就在文件第 1 行：*"this whole thing is a mess, why should you insert so many different things into one function, and why should this function be a separate module?"*。`feed` 现在做的事 = 三层取 holder + 门 + 外管 `sourcebar_ingested` + 三层 `put_*` 写回 + 返回归档根。**候选方案在骨架里并用编译器判定**（S12 方法）：甲 = 收进 `desk`（Desk 是 `Broker` Dict 的持有者，跨三层写回 Desk 是 Desk 级关系）并改个 table-appropriate 的名字（`ingest` / `sourcebar_ingested` 已在 timeframe 占用则核名）；乙 = 保留 `desk_ingest` 但只承担"路由读写 Desk"一件事、绝不混指标/管道逻辑。**裁定后写 ADR 式短 SUMMARY 并经测试钉 `Desk -> Desk` 纯性。** |
| `indicator.gleam`（七带排序 `single_bar_test`） | `采纳` | UC-60 / R12 地板相关测量验收，有独立 `BarError` 闭集与文本函数；仅核对 `BarError` 名称与 `///` 出处是否齐全。 |
| `sma.gleam`（`sma_series` + `sma`） | `部分采纳`（保留递推 body，契约骨架复核参数表） | `sma.sma` 当前 7 个参数（含 `raw_of` / `mean_of` / `set_mean` 三个函数），在 `SPLIT-TYPE-ALLOWED.txt` 登记了两条。owner 2026-12-25 逐字："参数设计应该使用完整 type records…如果为了抽象出一种方法而搞数字游戏，那不如不要抽象"。GD 步做 **S12 双骨架小实验**：方案甲（保持函数参数组合抽象，因它确实有两个用户：5 条 SMA 与 KDJ 的 M）vs 方案乙（按 glib 形态给每线一个薄函数、共用 record 状态的递推函数）。用编译器和调用点签名简洁度定案，写进 SUMMARY；**不允许默默留 7 参数字典不管**。 |
| `bollinger.gleam`（`SigmaState`、`band`） | `采纳` body，`band` 签名在 R107 允许清单内做一次复核 | 实测 `SigmaState` record 已有、`band` 返回更新后的 `DataBar`（**不是 tuple**，早期记录里的"7 元 tuple / sigma_value 裸数字"已被后来的批次解决）。`band` 4 参（`working_databar` / `archived_databar` / `databar_dict` / `settings`）在允许清单：骨架阶段核 `databar_dict` 是否只用于离场根（class B 合法）—— 若是则保留并在注释写明允许清单原因；若还有上一根用途一并清掉。 |
| `kdj.gleam`（`kdj_stream` 与内部窗口函数） | `部分采纳`（21-08-5 B1 **在本阶段完成**） | body 已读 `archived_databar`（R110 合规）、有 `rsv` 写回与一次递归极值。**明病**：`#(Float, Int, Float, Int)` 四元 tuple 在 `:178 / :233 / :255 / :272` 反复拆装（`kdj_h, kdj_h_idx, kdj_l, kdj_l_idx`）⇒ 违反 **R103「严禁数字 tuple」** 与 **R107**（KDJ 极值是同一个概念状态）。骨架步定义一个 record（命名已由 R114 AI 自裁按 R103 owner law 定为 **`KdjHelper`**，遵 `Kdj ⇒ KdjHelper` 明文公式；四个字段名直接复用 `kdj_h` `kdj_h_idx` `kdj_l` `kdj_l_idx`）。替换后**更新 `SPLIT-TYPE-ALLOWED.txt`**（删 `fold_extrema`/`fold_window`/`batch_window`/`rsv_extrema`/`kdj_stream` 中不再违规的条目）并用变异测试证明机制会红。`batch_window` 的 class C 窗口重扫逻辑本身保留（摊销 O(1) 需要）。 |
| `leaf.gleam`（`DataLeaf { YinLeaf \| YangLeaf }`、`born_*`、`next_*`、`leaf_size`、`leaf_cma`、`leaf_depth`） | `部分采纳` | 类型与生长/死亡/重生的数学核心（对照 frozen glib 已核）采纳。`leaf_cma` 4 参/元组问题在允许清单内 GD 步复核。`leaf_depth` 属 owner 12-16 说的"本来有应用、重写漏了读者"欠账 ⇒ **不删**，在骨架阶段把它接到真正的策略/形态读者（GD 步从 glib 冻结 `src/` 查它的调用方是谁，抄回归属层）。数值形态（份额 vs 差值）若 RULINGS 无逐字则记入待问。 |
| `branch.gleam`（`DataBranch { YinBranch \| YangBranch }`、`next_yin/yang_branch`、`branch_size`、`recognised_*`） | `部分采纳` | type 与四 bar（`start`/`enter`/`end`/`exit`）采纳（R11：`enter_bar`/`exit_bar` 即手动进出）。`next_yin_branch`/`next_yang_branch` 在 split-allowlist：骨架步核是否把两个以上 branch 字段拆成参数传（R107）→ 改收 record。`lower_case_type_name` / `start_end_move` / `enter_exit_move`：前者的**字符串 type 名用途**与后两者的**真实策略/分析读者**在 GD 步查 glib 冻结源与 owner 原话 —— `lower_case_type_name` 若只服务于 UI/字符串标签而无领域读者，标清读者归属；move 计算 `Move` record 保留。 |
| `move.gleam`（`Move` + `move_between`） | `采纳` | 纯 record + 两端点计算，`move_between` 名符合 `x_to_y`/动词规则。 |
| `trading/signal.gleam` | `局部替换` 或 `替换`（待任务 22-02 契约核查） | 3 态 → owner 四态 `Buy/Hold/Sell/Watch`；`Signal` 名与构造子前缀（`SignalBuy` vs `Buy` —— R21 全名构造子规则与 owner `Action { Buy … }` 原文需对齐核查！Gleam 全局命名空间允许不同 type 下同名构造子但惯例前缀消歧；**以 owner 原文构造子拼写与 R21 原文裁定**，写进 22-02 契约卡）。`to_string`/`from_string` 同步。（22-06 按 R114/R112 替换为 `action.gleam` 四态 `Action` 并删除本文件。） |
| `trading/price_filter.gleam`（22-04 新建骨架） | `部分采纳`（保留纯价格把关函数，22-10 修订版填体） | owner 2026-11-01 手动价格过滤原话：buy 看 `yangleaf_cma`、sell 看 `yin_leaf_cma`、容差 `0.2% +/-`（`default_tolerance = 0.002`）、两态结果（语音确认/静默）。它是下单前检查、不是跨 broker 订单抽象，符合 R115.1；产出如何接 Binance 下单由任务 22-13 研究结果决定。 |
| `trading/trading_management.gleam`（22-04 新建骨架，`AccountEntry`/`account_entry_applied`） | `待 22-13 裁定`（候选：`替换` 或 `移入 deprecated/`；**暂停填 body**） | **R115.1（owner 2026-12-31 law）**：交易行为严格按 broker API，禁止预先抽象一套普遍 trading types（「这不是 OOP」）。`AccountEntry` 把自动/手动意图包成统一入口 record，正属需按 Binance API 与 seib/ibOptions 实证重审的过早抽象。账户/持仓字段来自任务 22-13 对 Binance API 的研究（`binance/account.gleam` 同步按 R85 承载真实 Binance 字段），不再问 owner 凭空给字段名。 |

### 5.3 provider 边界与出口层

| 目标 | 初始处置 | 依据与具体动作 |
|---|---|---|
| `binance/kline.gleam` | `部分采纳` | `BinanceKline` 9 变体与 `to_sourcebar` 采纳（R108 原生形状 + 构造子当值一次填 12 字段的写法保留）。`BinanceKline` 九个变体各抄 12 字段 vs 共享 record：这是 **type 形状抉择**，影响读法（`.close` vs 解包），**留作待 owner 一句话项**（21-08 已注明），本阶段**不擅自重构 664 行的 9 变体**。`BinanceRealtimeKline` 的转换函数未接线（R105 欠账）：补端到端 decode → `to_sourcebar` 映射测试（照 21-08-3 `decode_picks_the_variant_of_the_interval_test` 法）。 |
| `binance/history.gleam`、`binance/realtime.gleam`、`binance/account.gleam` | `部分采纳` | `history` 的 `decode_klines`/`fetch_klines` 在 split-allowlist ⇒ GD 步核查参数是否可收成请求 record（`interval`/`symbol`/`limit` 多裸参数时收 `KlineRequest` 类 record —— 名字只在有出处时用，无出处则按 owner 命名习惯定并标注）。HTTP fetch 的外部依赖（R24/R84：Binance history = HTTP，realtime = WS）保持既有，不引 JS。`realtime` 目前只定义了 stream type 和 interval ms，WS 解码接线是欠账（不在纯领域核心硬塞网络循环）。 |
| `ib/sourcebar.gleam` | `部分采纳` | 21 变体 `IbSourceBar` + `to_sourcebar` + 三参 `accumulate` 采纳（已按 R108/issue §10 收敛）。**IB SKELETON（`fetch_historical_bars`/`subscribe_realtime_bars` 及 `IbBarSize`/`IbDownloadLimit` wire 辅助）** = IB 基线 WAE **8 条**的全部来源（原 `desk.broker_at` 那 1 条已在 22-08 随 `broker_at` 删除消项，miss birth 由 `ingest_sourcebar` 的 `missing_broker` 承担）⇒ 在 provider 接线子批次里用真实 IB TWS API（owner 规则：IB 数据源知识查 `~/gits/...` IB 模块或官方文档 + 实测）填成 body，把 IB 基线 WAE 从 8 降到 **0**（其余非基线骨架：`price_filter` 2 条在 22-10 消，`trading_management` 3 条按 R115.1 待 22-13 裁定后消）；填之前不删骨架。 |
| `ib/account.gleam`、`binance/account.gleam` | `采纳`（字段随交易部门骨架按需增，R32） | 各 provider 账户 type 在各自文件（R85）。 |
| `sourcebar_export.gleam`（ETF export） | `部分采纳` | R89（owner：ETF export 逐 bar 项、零 codec、出口写一次、禁 `list.map`）—— 骨架阶段**逐条对照 R89 原文核当前 `export`/`sourcebar_to_etf`/`etf_to_sourcebar` 是否还合规**；有 `list.map` 批量或多次写的违反 R89 处改掉并写 RED。 |

### 5.4 顶层未建欠账模块（新建，纯 GDLTDD 从零骨架，body 最后填）

| 欠账块 | 归属位置与命名约束 | 骨架阶段产出 |
|---|---|---|
| **信号 → 账户的转换**（owner R1 参考层说法：*"Strategy produces Signal. Account converts Signal into trading management."* —— 此句被 DESIGN 标为对方总结层，故只能当方向线索，**GD 步先去 RULINGS 找对应原话**） | `Broker ▸ Account` 归属下、交易部门模块（R50：谁持有写谁；provider 特有执行参数放 provider `account.gleam`） | `////`/`///`（注明出处级别：逐字 vs 参考层）+ 输入/输出类型（信号载体、账户状态、被价格把关拦住的结果）+ `todo as` + 形状测试。 |
| **手动路径 + 价格把关（先拦住）**（S5/S6/S7） | 交易部门独立文件（不挂 `Timeframe` 字段；阈值/规则参数若 owner 未定数值来源，用参数传入而不写死魔法数字） | 命令/进出意图类型（优先复用 branch `enter_bar`/`exit_bar` 与 owner `manual` 词）+ 价格把关纯函数 `todo` + 三条边界测试（放行 / 拦截修正 / 拒单 —— 具体规则取不到 owner 原话时只测"调用返回被把关层明确判定的类型"，不测编造的价格阈值）。 |
| **AI 策略模块**（产品目标"新增人工智能策略模块"） | 独立层，消费 `Timeframe`/分析结果，输出信号载体 | **本阶段只留概念位置与接口方向，不预建空壳目录/空壳 type**（R46/R47：没有真实 type 与消费者的目录是假框架）。等 Signal 四态契约与骨架落地、有真实消费者后再建。 |
| **输出投影 / Plushie View 边界（R116.6 已纳入整体架构）** | owner R116.6 指定 Plushie + `bar_stream_chart`；owner：*"model变(working_databar_archived())view跟着变而已"* + R30（时钟显示 = 输出投影）；VU 已删，R33 LIVE 纯 Desk→Desk | `working_databar_archived` 保持**唯一归档点与状态完成点**；纯领域零 UI 库 import。Plushie UI 边界三层（纯 `DataBar`→`bar_stream_chart.Bar` 转换与增量推进、纯 `Desk`/`branch` 只读投影、Plushie MVU 壳与 canvas 翻译）在整体架构骨架批次按 `docs/DESIGN-2027-01-01-overall-architecture.md` §2/§5 立 Step B，防把 View 拉回 domain 或留成架构外孤岛。 |

---

## 6. owner `<**human: ...>` 批注台账（原 7 处现 **`src/` 内为 0 处**；下表 6 行，`databar_processing` 两处合并一行；原文全在 git 与稳定文档留档）

> **规则更新（owner R116.1 / R116.4，2027-01-01 11:31 law）**：owner 逐字许可——「那些内容，如果你改正后的代码不再需要，可以删掉（issue报告里面可能已经引用了）」与「已经改正的代码，原先的批注已经不再用到也不符合现状的，可以删改」。
> 下方 7 处批注对应的问题经逐条核实**均已在代码中改正**，故于 commit **`0a37f2f`** 将其从 `src/` 删除（纯注释 diff，215 tests 不变）；批注原文未丢失，留存位置见下表。今后 owner 新写的 `<**human:` 批注仍在代码未改正前原字保留，改正并经 owner 规则允许后删改。

| 原位置（删除前） | 批注核心 | 代码闭环证据 | 批注原文留存处 |
|---|---|---|---|
| `src/glibe/desk_ingest.gleam:1` | 模块为何独立、`feed` 混塞多事 | 22-08 已瘦身为薄路由 `ingest_sourcebar`（门→三层各自读写对→`sourcebar_ingested`→D1 准入核对→写回），R50/R114 裁定不并入 `desk` | `docs/RULINGS.md`、总纲 §5 `desk_ingest` 行（§5.2 旧文引文）、`22-05-TIMEFRAME-CONTRACT.md` |
| `src/glibe/kdj.gleam:18-24` | KDJ 四点：① 用 `archived_databar` ② 存 `rsv` ③ 极值一次递归 ④ 其他指标同查 | ① `kdj_stream` 读 `archived_databar`；② `DataBar.rsv` 字段已写；③ `KdjHelper` 一次 fold 同时出高低极值（R110/R94 等） | `docs/RULINGS.md` |
| `src/glibe/api/interval.gleam` `all()` 上方 | `Interval` 闭集为何给使用方 list（头上长头） | 22-08 已删 `interval.all()`，改 `config` 两个穷尽 `case` 函数；`src/` 无 `Interval` list 访问器 | `docs/ISSUE-2026-11-30-interval-all-list.md`、`docs/RULINGS.md` |
| `src/glibe/instrument.gleam:1-7` | instrument 引用 provider 内部 sourcebar 类型 | `instrument.gleam` 零 provider import（`check-provider-boundary.sh` 门禁常守），IB 源侧合成全在 `ib/sourcebar.gleam` | `docs/ISSUE-2026-11-29-provider-type-in-instrument.md`、`docs/ISSUE-2026-11-30-sourcebar-conversion-audit.md`、`docs/RULINGS.md` |
| `src/glibe/timeframe.gleam` `sourcebar_gate` 上方 | `this function isnot fixed yet` | 22-14 已闭环：拒 `Some(False)`（`SourceBarRejectionNotClosed`）、放行 `Some(True)`/`None` + OHLCV 校验，`closed` 有真实生产读者 | `docs/RULINGS.md`（R115 执行注记与 R116 台账）、`22-14-PLAN.md`/`22-14-SUMMARY.md` |
| `src/glibe/timeframe.gleam` `databar_processing` 上方 `///` 与函数内 `//`（两处） | 不该接 `IntervalSettings` 大包；内管自己知 interval、别发大包给每个步 | 签名已是 `databar_processing(timeframe: Timeframe) -> Timeframe`（不接 `IntervalSettings`）；内管从 `sourcebar_list` 头 variant 取 interval 局部派生 `settings_for`，每步只传自己的 slice（`sma_*`/`bollinger`/`kdj`/`branch`） | `docs/RULINGS.md`、`17-01-PLAN.md`、`22-08-PLAN.md` |

---

## 7. 原子任务序列（依赖有序；尺寸 XS–M；每个任务 ≤5 文件；每 2–3 任务一个 Checkpoint）

> **顺序修订（owner R116.7，2027-01-01 第 7 条 law，优先于本节原线性顺序）**：整体架构搭好之前**不深入细节**；已有细节（含 22-11a/b/c 的 provider body 填实、22-13 深研、22-12 终检清理以及 `trading_management` 骨架 body）除非为整体边界确有必要调整，**先原样保留**。Checkpoint C 之后的当前主线 = 按 `docs/DESIGN-2027-01-01-overall-architecture.md` **完成整体架构设计与骨架**（§5 清单 Step B：Plushie UI 边界骨架 + `gleam.toml` 死 web 依赖 `mist`/`wisp` 清理与 `plushie_gleam`/`bar_stream_chart` 引入，不填细节 body），整体架构经 owner 复核搭成后再回阶段 D / 22-13 按 GDLTDD 做细节实现。未用函数/类型全程按 R116.3 只登记到 `docs/UNUSED-SYMBOLS.md` 不删。

**通用验证命令（每个任务的 `<verify>` 都是这一组，不另写花样）**：
```sh
export PATH="/opt/homebrew/bin:$PATH"
gleam format --check src test && gleam check && gleam docs build \
  && gleam export package-interface --out /tmp/glibe-iface.json \
  && gleam test && gleam build --warnings-as-errors   # WAE 汇总数字 ≤ 已登记基线/挂账 11（IB 8 + R115.1 3；22-10 起）+ 本批已登记骨架 gap list 条数，且非基线已落地骨架无未消项新增
bash scripts/check-split-types.sh && bash scripts/check-dead-code.sh && bash scripts/check-dead-symbols.sh \
  && bash scripts/check-provider-boundary.sh
```

### 阶段 A：清尾与契约核查（只动骨架前的最小地基）

- **任务 22-01：守门机制 —— 内层禁引 provider 原生类型 + 基线登记**（S，1–2 文件）
  - 做什么：在 `scripts/` 加一个**单文件、一次扫描完**的检查（或并入既有脚本）：
    用编译器导出的 `build/dev/docs/glibe/package-interface.json`（首选，编译器产物零 parser 维护）或一次 `awk` 扫 imports，
    断言 `instrument.gleam` / `timeframe.gleam` / `databar.gleam` / `indicator.gleam` / `sma.gleam` / `bollinger.gleam` / `kdj.gleam` / `leaf.gleam` / `branch.gleam` / `move.gleam`
    **不得 import `glibe/ib/…` 或 `glibe/binance/…`**。
    **先变异测试证明它会红**（R109）：临时往 `timeframe.gleam` 插一行 `import glibe/ib/sourcebar` → 脚本 exit 1 → 还原。
    注意沙箱陷阱：每进程启动 ~0.2s，脚本一次扫完；bash 3.2 禁 `${!arr[@]+…}`、禁 `while read < <(...)` 里计数（用 awk 一次完成）。
  - 验收：干净树脚本 exit 0；注入违规 import 必 exit 1 并指出文件名；`docs/SPLIT-TYPE-ALLOWED.txt` 等三个既有机制仍绿。
  - 依赖：无。文件：`scripts/…`、`test` 无需改（机制在脚本层验证）。尺寸 S。

- **任务 22-02：Signal 四态与价格把关规则的 owner 原话核查**（S，只读 + 2 文件契约稿）
  - 做什么：① 从 RULINGS 长对话指针 L5579 追到 `Buy Hold Sell Watch` 原始逐字上下文（`docs/conversation_wechat.md` / `docs/CONVERSATION-WECHAT-EXTRACT-2026-12-06.md` / RULINGS 引用段）；
    ② 在 frozen `glib/src/` 与 `glib/.planning/` 查 `Hold`/`Watch` 的产生条件与 `PriceFilter`/价格把关规则是否由 owner 定过；
    ③ 产出 `.planning/phases/22-top-down-rebuild/22-02-SIGNAL-CONTRACT.md`：每条结论标「owner 逐字 + 文件:行号」或「未找到 owner 逐字」；
    ④ 把**核完仍真缺**的裁决写进 `docs/PENDING_DECISIONS.md` 的 `## 需要你决定`（当前该节有 C 与 E1；新加的也写成一句话可答的题，不弹选择卡片、不预设推荐）。
  - 验收：契约稿中每个 type 名/构造子名要么有 owner 逐字行号，要么明确标"未命名 — 不预造"；`PENDING_DECISIONS.md` 待答数与正文一致（不撒谎）。
  - 依赖：无。文件：`docs/PENDING_DECISIONS.md`、`22-02-SIGNAL-CONTRACT.md`。尺寸 S。

- **任务 22-03：清理收尾核验（本批已移走空壳后的门禁复核与文档对齐）**（XS，1–2 文件）
  - 做什么：确认 `src/glibe/account.gleam` 已移走且无残留引用（本轮已验）；核对 `.planning/ROADMAP.md`、`README.md`、`docs/STATE.md`
    指向本总纲而非过期批次表（`docs/STATE.md` 加 2026-12-29 新节，旧节保留为历史）。
  - 验收：三机制绿；`grep` 活动文档无指向已移走文件的活引用；`docs/STATE.md` 最新节含 176 passed / WAE 9 实测。
  - 依赖：22-01。文件：`docs/STATE.md`、本目录文档。尺寸 XS。

> **Checkpoint A（22-01～22-02）**：机制新增并变异测试验红；信号与手动价格规则的"已知 vs 未知"白纸黑字分清；
> 待 owner 裁决的问题集中在 `PENDING_DECISIONS.md`（**可在 Checkpoint A 停下呈给 owner 过目一次**，因后续交易部门命名依赖这些词）。

### 阶段 B：自上而下 Skeleton + 单元测试（先骨架、后 body）

- **任务 22-04：交易部门与信号的四态空骨架（纯新建部分）**（M，3–5 文件，其中 `test/` 与 `src/` 分开 commit）
  - 做什么：按 22-02 契约稿把 `trading/signal.gleam` 的目标 type 与 `///` 写好（若改四态：同时列明 `DataBar.signal` 字段类型改动与受影响旧测试清单）；
    新建交易部门骨架模块（价格把关、信号转交易管理的类型与签名），全部 body 用 `todo as "22-04 …"`；`////` 写明 READS/WRITES（R47）与出处。
  - 验收：`gleam check` 0 error；`gleam docs build` + `export package-interface` 0；`gleam export package-interface` 产物里每个新 fn 都有 `///` 文档；
    WAE 的每个 Todo / unused argument **逐条登记到本 PLAN 的 gap list 表**（哪个是 todo、哪个是 unused 参数因骨架未用 —— **不 bulk `_`**）；
    形状测试文件只绑函数引用到显式类型，`gleam check` 与 `gleam test` 编译通过（或按 R56 记录调用 todo 的真实 RED 数）。
  - 依赖：22-02（拿到契约词）。文件：4 个以内 `src` + 1 个 `test`。尺寸 M。

- **任务 22-05：分析部门内管与 settings 切片、KDJ 极值 record 的空骨架契约**（M，3–5 文件）
  - 做什么：写 `22-05-TIMEFRAME-CONTRACT.md` 契约稿（含目标 `////`/`///` 与签名表 + 被取代旧函数/旧测试清单），解决三处结构问题：
    ① `databar_processing` 与各步 settings 切片形状（消 owner"大包 / 裸 Int"批注所指的中间地带 —— 切片 type 名与归属按 R50/R107 定）；
    ② `leaves`/`branches`/`strategy` 管道签名统一形状（R40/R95）与 `apply_manual_strategy` 归位；
    ③ `desk_ingest.feed` 归属裁定（收进 `desk` 还是独立薄模块，用双骨架实验 S12 判定并把过程写进 SUMMARY）；
    ④ KDJ `KdjHelper`（4 字段用 `kdj_h`/`kdj_h_idx`/`kdj_l`/`kdj_l_idx` 原名）与 `sma.sma` 7 参表的 S12 骨架实验结论、`config.per_interval` tuple 处置。
  - 验收：契约稿每个名字标出处；无数字 tuple；`databar_processing` 主体只调度不算术、内管不归档（R95）；`sourcebar_to_databar` 分工不重复。
  - 依赖：22-04 类型命名确定（`Signal`/`Action` 名字直接影响 `strategy` 签名）。文件：`22-05-…md` + 契约涉及模块的 `////` 修订 ≤4 个。尺寸 M。

> **Checkpoint B（22-04～22-05）**：整个系统的**概念—type—签名—归属**在代码/契约稿里自上而下能一口气读完（R43 原义），
> 且每条都有 owner 出处或明确标注的结构必然性；交 owner 过目骨架（owner 2026-11-30 规矩：*"设计思路出来后，计划和代码中的文档写好之后，停止，让我看"*）。

### 阶段 C：RED → 自顶向下 GREEN（逐层填体，同步处置旧实现）

- **任务 22-06：`Action` 四态与 `apply_manual_strategy` 的 RED + GREEN**（M，3–4 文件）
  - 做什么：RED —— 写 `action.gleam` 四态 codec 与形状测试 + `apply_manual_strategy` 行为 RED（含 owner R112 补正：上一根 ∈ {`Buy`,`Hold`} ⇒ `Hold`，否则 `Watch`，首根 `Watch`；last action 按 R114 自裁直读 `archived_databar.action`）；
    删被四态取代的旧三态 `signal`/`strategy` 测试（在 SUMMARY 列清单）；先提交测试 commit。GREEN —— 落地 `action.gleam` body、按 R114 自裁把 `DataBar.signal` 迁移为 `DataBar.action: Action`、策略步按 R95 命名 `apply_manual_strategy`（删除旧 `trading/signal.gleam` 与私有包装，同步全部引用与 `signal`→`action` codec 读者）；提交实现 commit。
  - 验收：`gleam test` 先红后绿（两轮数字都记录在 SUMMARY）；`Action` 闭集穷尽 `case`（无 `_` 兜底）；受影响旧测试编译引用同步且不改变无关手算期望。
  - 依赖：Checkpoint B（22-02/22-04 的词）。文件：`src` 3 个 + `test` 2 个以内（分两 commit）。尺寸 M。

- **任务 22-07：KDJ 四元 tuple → record（B1 正式落地）+ SMA/BB 签名骨架定案落地**（M，4–5 文件）
  - 做什么：RED —— KDJ 既有手算测试改走新接口（期望值一个数字不改）+ 新增"极值 record 连续两 bar 递推正确"测试 → 先红；GREEN —— `KdjHelper` record 替换四处 `#(Float, Int, Float, Int)`，
    清 `SPLIT-TYPE-ALLOWED.txt` 对应条目并跑 `check-split-types.sh`（若脚本没抓出删掉 allowlist 的违规，做变异测试验机制有效，必要时增强脚本）；SMA `sma` 参数表按契约 `22-05-TIMEFRAME-CONTRACT.md` §7 批次切分并入 22-08（22-07 只做 `KdjHelper` record 化）。
  - 验收：`gleam test` 全绿；`#(Float, Int, Float, Int)` 在 `kdj.gleam` 中 **0 出现**；`SPLIT-TYPE-ALLOWED.txt` 行数严格减少；split 机制变异测试红证据在 SUMMARY。
  - 依赖：22-05。文件：`src` 2–3 个 + `test` 2 个以内。尺寸 M。

- **任务 22-08：`timeframe` 内管管道与 `desk_ingest` 归属重构（G5-1 薄适配器并入）**（M，4–5 文件）
  - 做什么：按 22-05 定案的 settings 切片与签名统一 `databar_processing` / `indicator` / `leaves` / `branches` 的签名；处置 `desk_ingest` 归属裁定结果（若归并进 `desk`：先把旧 `desk_ingest` 测试改写为对新归属入口的 RED，测试 commit 在前，`git mv`/删旧模块与实现 commit 在后）。
  - 验收：外管仍为 R95 四步（gate 在外）；内管五步（或 R95 更新后的定稿序列）全为 `fn(Timeframe, …) -> Timeframe` 同形步骤；`desk_ingest` 若保留则 `feed` 只干路由读写一件事；全部领域测试绿、手算期望不变。
  - 依赖：22-07（指标签名先稳定）。文件：`timeframe.gleam`、`desk_ingest.gleam`（或 `desk.gleam`）、2 个测试文件。尺寸 M。

- **任务 22-09：`leaf_depth` / `branch` 方法读者归位与 `lower_case_type_name` 归属清理**（M，3–5 文件）
  - 做什么：查 frozen `glib/src/` 中 `leaf_depth`（glib 对应名）与 `branch` 字符串名函数的真实调用方，把读者接回 glibe 对应归属层（R105：它们是 owner 12-16 说的"应用被重写漏了"）；
    若 glib 中对应函数本身是**展示层字符串包装**，在 SUMMARY 写明并决定归展示投影层还是 `移入 deprecated`（**不在纯领域核心留无领域含义的字符串助手**）。
  - 验收：`check-dead-code.sh` 允许清单不增反降；`leaf_depth`/`start_end_move`/`enter_exit_move` 每个都有真实调用点与断言测试。
  - 依赖：22-08。文件：`leaf.gleam`、`branch.gleam`、对应测试 1–2 个。尺寸 M。

- **任务 22-10：手动价格把关纯函数 RED→GREEN（2026-12-31 按 R115.1 修订，原「通用账户入口」范围拆出）**（S–M，2–3 文件）
  - 做什么：仅对 `price_filter.gleam` 的 `price_filter.check` 写行为 RED（buy 偏离 `reference_cma` 超 `0.2%` 容差 ⇒ 语音确认态；容差内 ⇒ 静默态；sell 同理；规则只用 22-02 查到的 owner 2026-11-01 原话，容差用 `PriceCheckRequest.tolerance` 显式字段），测试 commit 在前，GREEN 实现 commit 在后。
  - 验收：`price_filter.check` 为纯函数、返回 `PriceCheckSilent` / `PriceCheckVoiceConfirmation` 两态；无 `_` 静音参数（消除 `22-04-SUMMARY` 中 `price_filter` 对应骨架 WAE gap）；不在本任务向 broker 发单或改账户余额。
  - **R115.1 修订（原验收作废）**：原验收「自动路径与手动路径共用同一账户入口类型」与填 `account_entry_applied` body **作废**——owner 明禁预先抽象一套普遍 trading types（「这不是 OOP」）。`AccountEntry` 与 `account_entry_applied` 骨架保持 `todo` 不填，去留（替换/移 `deprecated/`）由 **任务 22-13** 裁定；`AccountEntry` 未退役前对应 WAE gap 仍在 `DEBT-REGISTER.md` 如实挂账，Checkpoint C 的非基线 WAE 清零口径只统计已裁定落地的骨架（或随 22-13 退役一并清零，在 22-13 PLAN 写死，禁止编假 body 凑清零）。
  - 依赖：22-06（`Action` 定稿）+ 22-04。文件：`trading/price_filter.gleam` + `test` 1–2 个。尺寸 S–M。

> **Checkpoint C（按 R115 修订）**：分析路径（22-06～22-09）+ 手动价格把关纯函数（22-10 修订版）的纯领域闭环 body 落地、手算与端到端 `SourceBar -> Desk` 测试全绿；**broker 下单/账户持仓 GREEN 不在 Checkpoint C 内强行闭环**，由 22-13 Binance 交易研究及其后续 GDLTDD 批次完成（owner 2026-12-31 定：研究等积分足够时做）。另：**任务 22-14**（sourcebar 完结判定按 provider API 落地）闭环 `sourcebar_gate` owner 批注，不依赖 22-13。

- **任务 22-13：Binance 手工与自动交易 types 研究与设计**（**纯分析设计任务；owner 2026-12-31 明示「等积分足够时做」，现在不写码**；研究本身 L，拆卡执行时子任务 ≤5 文件）
  - 做什么：严格按 `22-TRADING-RESEARCH-METHOD.md` 五步法执行——① 读 seib（`/Users/jk/gits/hub/tools_ib/seib`，重点 `src/ib_placeOrders.coffee`、`clientAccount.coffee`、`asecurityPosition.coffee`、`tradesignal.coffee`、`ibtests/placeOrders.coffee` 等）与 ibOptions（`/Users/jk/gits/hub/ibOptions`，`simple_auto_trading.py`/`ibstrategy.py`/`mystrategy.py`/`trading_group.py` 等）画真实交易链路表（带 `文件:行号`）；② 对照 Binance 官方 Spot REST + User Data Stream 现行 API 文档逐环节映射字段/限频/精度/回报；③ 裁定 `AccountEntry`/`trading_management.gleam`/`BinanceAccount` 处置与 `Action`→Binance 下单的归属层；④ S12 式临时探针验证 types+签名；⑤ 写 `22-13-PLAN.md` 与类型骨架方案后**停下交 owner 审**。
  - 红线：禁止跨 broker 通用 `Order`/`AccountEntry` 抽象（非 OOP）；type 字段必须来自 Binance API 或 owner 原话；先参考后定 Binance 交易 modules，Binance 为主而非 IB 为主；研究文档写清现货 `/api/v3` 与合约范围核查结论；测试不发真实下单。
  - 依赖：无代码前置（只读研究），但**必须等 owner 给足积分/明确启动令**。文件：研究阶段只产 `.planning` 文档（≤3 个），后续编码另拆子卡。尺寸：研究本身按子步分次 commit。

- **任务 22-14：SourceBar 完结判定按 provider API 落地 + `sourcebar_gate` 修复（R115.2，闭环批注 `timeframe.gleam:277`）**（M，拆 2 子批各 ≤5 文件）
  - 做什么：按 `22-SOURCEBAR-CLOSED-METHOD.md` 执行——先建五条通道「完结事实卡」（Binance WS kline `k.x`、Binance REST `close_time`+交易所 server time、IB `realTimeBars` 无完结字段靠 5s 合成/拼装、IB 历史尾根、ETF 历史回放）并引官方文档；RED 覆盖 `Some(False)` 拦截、`None` 明确规则、IB 5s 合成边界根不丢不重（含 `IntervalOneDay/Week/Month` 裸 `True` 与 `accumulate` 边界复位核查）、末位手段时钟比较的临界测试；GREEN 落地各源完结判据与 gate 拦截，使 `closed` 有真实读者且 body 与 `///` 一致。
  - 优先级铁律：源自带标识/校验 > 拼装/合成机制完结 > **系统时钟与 sourcebar 时间比较（仅最后办法，且不作 poll/actor 驱动，守 R33）**。
  - 依赖：可与 22-06～22-09 顺序协调（若与 22-08 同改 `timeframe.gleam`/`desk_ingest.gleam` 则排在 22-08 后避免冲突；**建议在 22-08 后立即做**，防止内管改完后带着未完结漏根测端到端）；**不依赖 22-13**。文件：`api/sourcebar.gleam`（如需拒绝变体）、`timeframe.gleam`（gate）、`binance/kline.gleam` 或 `ib/sourcebar.gleam`（源侧判据，按事实卡归属定）+ 对应 `test/`（每子批合计 ≤5 文件）。尺寸 M。

### 阶段 D：provider SKELETON 收尾、出口核规与终检（独立里程碑，不与领域改动混 commit）

- **任务 22-11a：ETF export 按 R89 核规修正**（S，2–3 文件）—— 对照 R89 原文核 `sourcebar_export.gleam`（逐 bar 项、零 codec、出口写一次、禁 `list.map`），违规处先 RED 后 GREEN。验收：含 R89 违反点的变异会红。尺寸 S。
- **任务 22-11b：Binance WS/多参数拆骨收尾**（M）—— `decode_klines`/`fetch_klines` 参数表骨架核查与收敛（收请求 record 则删 allowlist 条目 + 变异测试）；`BinanceRealtimeKline` 补变体映射测试（照 21-08-3 法）；WS 实际连网接线单独立 plan（不在纯领域层加网络循环）。尺寸 M。
- **任务 22-11c：IB SKELETON（3 个 Todo + 5 个 unused 参数的宿主函数）填实，IB 基线 WAE 8 → 0**（M–L，**拆成每周期/每接口一个 S/M 子任务，禁止单任务改 >5 文件**）——
  先按 IB 官方文档/既有 `tools_ib` 的 IB 接口资料（`IbDownloadLimit`/`IbBarSize`/`IbRealtimeWhatToShow` 已在模块里）核 API 契约，RED（mock/解码/参数组装纯函数先测）→ GREEN。
  若 IB 真实 socket 接线超出纯函数范围，按 gl-center `AI-GLEAM-BEAM-WORKFLOW.md` 与 owner R24/R31（BEAM 进程/actor 归属）**先出接线设计交 owner**，不擅自引入 `actor` 到纯领域核心。
  验收：IB 基线 **WAE = 0**（同步更新 `.planning/GDLTDD.md`；若届时 `trading_management` 3 条按 R115.1 仍未填体，则总 WAE = 其挂账条数并注明归属 22-13/后续交易批次），`gleam test` 全绿。尺寸 M（子任务）+ 汇总 Checkpoint。
- **任务 22-12：废弃代码终检与总 SUMMARY**（S–M）—— 跑三机制 + `grep` 已删符号清单 + `gleam_dltdd` 审计工具（若可用）核对模块 birth 质量；
  确认 §5 处置表中定为废弃的代码**全部**已删除或移入 `deprecated/` 且无引用；写 `22-99-SUMMARY.md`（处置总账：每种处置档位各处理了哪些文件/函数）；
  更新 `docs/STATE.md`（新实测节）、`README.md`（去掉"占位/重建中"临时提示，写真实结果）、`.planning/ROADMAP.md` 勾完 Phase 22；`git push`（FF）。
  尺寸 M，**单独 commit 收尾文档**。

---

## 8. 风险与防线（本阶段特有）

| 风险 | 为什么会发生 | 机制性防线 |
|---|---|---|
| 又滑回自下而上改函数（owner 12-27 已警告过一次） | 看到某个局部参数难看就顺手改 | 未过 Checkpoint B 不写任何新 body；每个任务开头对照本文件 §3 的层与归属，越层改动先回 Plan |
| 骨架 stage 的 WAE 噪音被当成"预期"忽略（R48 病史） | 大量 `todo` / `Unused function argument` 刷屏 | 每个 PLAN 附**逐条 todo/参数登记表**（file:line + 对应 plan item），填 body 时逐行划掉；禁 bulk `_` |
| 把 AI 总结的名字（`Order`/`Fill`/`Action` 的误拼）当 owner 原话（F4，累计三次） | 引用了二手设计文档而没回原始出处 | 22-02 强制核行号；`///` 引文必须逐字 `cmp`/核对；宁可写"此处名字待定"也不挂 owner 名 |
| 改签名时把旧测试改成只测新函数、删掉手算值（F2） | 想快速让 `gleam test` 变绿 | RED commit 先于实现 commit（git history 可查）；SUMMARY 强制列"删了哪些旧测试、手算期望值是否改动（必须为否或附 owner 依据）" |
| 双写漂移：计划里的字段表与 `////` 里的真字段不一致 | 计划预写了字段/签名 | 本总纲只写边界；字段/签名以各模块 `////`/`///` 与 `package-interface.json` 为准 |
| 越界推进 `exib` 或 JS/View 路线 | 旧文档 R17/R18/R24 提 JS/webclient | R111 覆盖路线：本项目 = Gleam + BEAM 单 target；exib 在 glibe 成功前不动（gl-center 四处已写死） |
| 积分耗尽/上下文中断导致未落纸分析丢失 | 长会话压缩丢上下文 | 每个独立步骤**完成即 commit + 更新 SUMMARY/ROADMAP/日志**（全局铁律）；新发现先写 `PENDING_DECISIONS.md` 或本目录 ISSUE 笔记再继续 |
