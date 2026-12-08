# HANDOFF — glibe / `doc-tdd`（2026-11-26 权威交接）

> **新会话第一步：读本文件。** 旧交接（2026-11-13 的「零行实代码」阶段）已作废，
> 本文件是当前唯一交接入口。
>
> owner 本次逐字：*「glibe是一个真实项目，而try_plushie是开路先锋无中生有的试验，
> 你正式项目能做到比试验项目要烂10倍，你的任务很简单，现在写交接班文档，
> 在新会话中继续开发，只能比所有前期项目加起来都好，决不允许更差。」*
>
> 本文件只写**当前代码可验证的事实**与**下一步必须执行的计划**。推断必须标「推断」；
> 不得把我的旧文档当 owner 原话。**2026-11-27 VU 清理后基线**：分支 `clean-up-vu`、
> 工作树干净、23 个纯领域模块、109 passed、六门禁全 0、VU 层零残留。
> 本文件提交后的 HEAD 以 `git log -1` 为准。
> 本文件每次更新都要把 §0.1 的资料地图保持可用，不能只留「去读某个文档」却不给路径。

---

## 0. 新会话必读顺序（不读完不许动 Gleam）

1. **本文件全文。**
2. `.planning/BRIEF.md`、`.planning/ROADMAP.md`。
   VU 期审计（`AUDIT-2026-11-25/26.md`）已归档到
   `deprecated/2026-11-27-vu-cleanup/docs/`，只读作为历史，不是当前必读。
3. `docs/RULINGS.md` 中 R19 / R20 / R21 / R33 / R41 / R44–R50 / R58 / R80–R82；
   `docs/STATE.md` 只读顶部与相关专题，**不要整文件吞**。两文件已达 50 万/15 万字节级，
   再无节制追加就是违反「doc volume ∝ mistakes」。
4. 动手判断前：载入 `gl-center` 技能，**全文**读
   `~/.workbuddy/skills/gl-center/references/gleam-core.md`
   （仓库镜像 `docs/gleam-thinking-core-to-memory.md`，`cmp` 一致，R19）。
5. 按要改的模块读源码，只读它和它的消费者。`glib/` 是冻结设计源（代码 + `.planning`），
   只读；`glib/docs/` 是禁用的 AI 散文。`try_plushie/` 是试验，README 明言交易/分析
   部分不可借鉴；只读官方 plushie 能力与踩坑，不整段抄业务结构。
6. `docs/PENDING_DECISIONS.md` 决策区当前 **3 项**（2026-12-09 的 glib↔glibe 对比
   产生：B `databar_processing` 的形状 · C closed 判定 · D provider 侧小周期合成的
   归属 —— **三处两边都有 owner 依据，我不自己拍**；对比见
   `docs/COMPARE-2026-12-09-glib-vs-glibe.md` §7）。**计划内工作不问 owner**；
   owner 2026-11-21 逐字：*「按计划所做的事情，就不用等我的同意了。如果遇到意外，
   遇到你不能决断的危险事件，需要问我。」* 只在意外/危险/改写远端历史时停。

### 0.1 资料地图（按权威级别读，不靠搜索碰运气）

谱系（owner 历史陈述，已记入项目记忆）：Smalltalk（三维嵌套 Kline，View 是 Model 的映射）
→ seib（CoffeeScript）→ glib / idib → **glibe**；`ibOptions`（Python + Pandas）是旁支，
其结构不移植（R34/R42）。**只有 glibe 是未来项目**；其余是参考或历史，不是当前实现目标。

| 资料 | 真实路径 / 入口 | 权威与读法 |
|---|---|---|
| 冻结参考 `glib` | `/Users/jk/gits/hub/tools_ib/glib/src/**`、`/Users/jk/gits/hub/tools_ib/glib/.planning/**`；重点 `.planning/BRIEF.md`、`ROADMAP.md`、`HANDOFF-2026-11-03.md`、`SESSION_CONTEXT.md` | 设计源、只读；`glib/docs/` 是另一模型的 AI 散文，禁止引用（R38/R42） |
| 试验项目 `try_plushie` | `/Users/jk/gits/hub/tools_ib/try_plushie/README.md`、`plushie-architecture.md` 等 | 开路先锋，证明 plushie 能力并记录坑；README 明言交易/分析不可借鉴。**2026-11-27 起 glibe 已删除 VU 层，try_plushie 仅作技术史参考，不是当前开发借鉴目标** |
| 图表库 `bar_stream_chart` | `/Users/jk/gits/hub/tools_ib/bar_stream_chart/README.md`、`src/**`；本项目经 `gleam.toml` 的 path override 使用 | 作者设计是 `push(chart, bar)` 单根增量，`push` / `push_generating` / `shapes` 是唯一输入面，每次一根 `DataBar` 到达即生成该根的形状；`zoom_at` / `pan_by_pixels` / `zoom_step` / `pan_step` 是交互 API；每个 shape 必须显式唯一 id，无信号 `DataBar` 不发文本 |
| 知识中心 `gl-center` | 源 `/Users/jk/gits/gl-center/`（`README.md`、`knowledge/**`、`gleam-thinking-core.md`）；技能消费者 `~/.workbuddy/skills/gl-center/`（`SKILL.md`、`references/**`） | Gleam/BEAM 实测语言事实的家；`references/gleam-core.md` 动手前必读全文。部分知识文件（如本项目 `docs/externals.md`）用**单文件硬链接**消费，实测与源 inode 相同；核心卡本体是 byte-equal 镜像（`cmp` exit 0）。禁止符号链接/目录链接（owner 2026-11-15） |
| AI 开发者长期规则 | `/Users/jk/gits/gl-center/README.md` 的「Owner standing rules for AI developers（2026-11-26）」 | owner 6 条：Gleam+BEAM 归宿、AI 持续学习总结、PDCA 双 skill（P=create-plans / DCA=GDLTDD）常维护、文件一律单文件硬链、try_plushie 作为 plushie 相关技术实验室的定位与采纳、发现问题写 issue 并按 PDCA 修正。新会话动 Gleam 前连同 §0 必读。 |
| Gleam 官方文档 | `https://tour.gleam.run/`（语言导览）、`https://hexdocs.pm/gleam_stdlib/`、`https://hexdocs.pm/gleam_erlang/`、`https://hexdocs.pm/gleam_otp/`；本地版本事实 `build/packages/gleam_*/src/**` | 语言与 stdlib 接口契约；`gleam-lang.org/docs.html` 实测 404，别再当入口。与本地安装版本冲突时，本项目以 `build/packages/` 的 pin 版本为准 |
| plushie 官方文档 | `https://plushie-ui.com/`、`https://hexdocs.pm/plushie_gleam/`、`https://github.com/plushie-ui/plushie-gleam`；本地版本事实 `build/packages/plushie_gleam/src/plushie/**` | 接口契约与组合模式；本项目用 `0.6.0`，**本地源码高于网页泛论**。官方「多窗口共享 model/update/view」原话已记在 `docs/RULINGS.md:5413-5416` |
| iced 官方文档 | `https://book.iced.rs/`、`https://docs.rs/iced/latest/iced/`、`https://iced.rs/`；本地分析 `try_plushie/plushie-architecture.md` §2/§14、`gl-center/knowledge/plushie-cross-platform-measured.md` | 只看能力边界与作者意图；plushie 使用 fork `plushie-iced 0.8.4`，版本号独立于上游 iced 0.14，不能按数字比新旧；renderer 不由本项目手写 |
| Elm 官方文档 | `https://guide.elm-lang.org/architecture/`；本地纠偏 `gl-center/knowledge/beam-plushie-concurrency-measured.md:19-46` | **Model / View / Update 架构范式**，不是 plushie 的运行时；plushie 没有 Elm 运行时。只借四件套语义，不引 Elm 词库或运行时假设 |

**自有重要文档索引（本项目内）**：

| 路径 | 用途 |
|---|---|
| `docs/HANDOFF.md`（本文件） | 新会话唯一交接入口 |
| `docs/RULINGS.md` / `docs/STATE.md` | owner 裁定全文 / 状态快照；只读相关条目，禁止整文件膨胀 |
| `docs/PENDING_DECISIONS.md` | **唯一**决策队列；当前 3 项，裁决后整条删除 |
| `deprecated/2026-11-27-vu-cleanup/docs/AUDIT-2026-11-25.md` / `AUDIT-2026-11-26.md` | VU 期系统自评 / 大结构对比；历史只读，不能作为当前行动依据 |
| `.planning/BRIEF.md` / `ROADMAP.md` / `phases/**/*PLAN.md` + `*SUMMARY.md` | 当前 GDLTDD 计划链（01/02/04/05-PLAN/09）；VU 期 phase 已归档到 `deprecated/2026-11-27-vu-cleanup/planning/phases/` |
| `deprecated/2026-11-27-doc-review/docs/sourcebar_gate_placement_study.md`、`timeframe-layer-audit.md` | 领域专题论证历史稿；结论已入 `docs/RULINGS.md`，引用时带文件路径，不凭记忆转述、不作当前行动依据 |
| `deprecated/2026-11-27-vu-cleanup/docs/threading-model-comparison.md`、`how-hy4-flash-poluted-glibe.md` | VU 期并发/污染史专题；历史只读 |
| `DEVELOPER_GUIDE.md` / `README.md` | 导航与旧总览，不是规格；冲突时以代码 + RULINGS 为准 |
| `docs/gleam-thinking-core-to-memory.md` / `.workbuddy/memory/YYYY-MM-DD.md` / `.workbuddy/memory/MEMORY.md` | 核心卡镜像（本轮 `cmp` exit 0）/ 日志（append-only）/ 项目索引 |

### 0.1.1 `docs/` 目录的活文档分级（2026-12-09 实测整理）

> **为什么有这一节**：owner 2026-12-09 批评前一轮*"每次都新建一个文档，内容重叠，
> 版本错乱…不去维护现有文档"*。本表是**一次性的分类裁定**，此后**维护既有文档优先于
> 新建**；新文档必须在本表登记，否则视为未完成。

| 级别 | 判据 | 文档 |
|---|---|---|
| **① 活·权威** | 引用当前代码与当前裁决；改动后必须同步 | `RULINGS.md`（裁定全文，R93 是最新）/ `STATE.md`（状态快照）/ `HANDOFF.md`（本文件）/ `PENDING_DECISIONS.md`（队列，当前 3 项）/ `BEAM-RUNTIME-AND-RESOURCE-POLICY.md` / `RECORD-2026-12-08-seib-per-stock-process-and-glibe.md` / `COMPARE-2026-12-09-glib-vs-glibe.md`（glib↔glibe 逐项对比） |
| **② 活·规格** | 设计规格，代码可能尚未落地；引用前核代码 | `DESIGN-2026-12-07-top-down-app-structure.md`（顶层结构）/ `DESIGN-2026-12-08-indicator-step-layering.md`（指标分层）/ `DESIGN-2026-11-30-ib-sourcebar.md` |
| **③ 活·取证** | 实测证据，结论已入 RULINGS，文档保留供查证 | `EVIDENCE-INDEX-2026-12-07.md`（原话归档，带级别标签）/ `RETEST-2026-12-08-record-update-on-clean-code.md`（真实代码重测）/ `ISSUE-2026-12-06-state-dict-feasibility.md` / `ISSUE-2026-12-06-perf-state-dict.md` / `ISSUE-2026-12-06-databar-indicator-dict.md`（DataBarPlus 被否的取证） |
| **④ 历史·带日期的问题单** | 一次性问题单，结论已落地；只在追查具体决策时读 | `ISSUE-2026-11-*` 系列 / `ISSUE-2026-12-01-*` 系列 / `ISSUE-2026-12-03-sourcebar-idx-gate-placement.md` / `DICT-REFACTOR-ANALYSIS-2026-11-28.md` / `REVIEW-2026-11-30-datasource-module-review.md` |
| **⑤ 已作废** | **顶部已标作废，不得作为任何判断的输入** | `ISSUE-2026-12-08-record-update-beam-optimization.md`（旧口径全部作废）/ `DECISION-2026-12-08-record-update-strategy.md`（**2026-12-09 全文作废**：前提"问题存在"已被实测推翻）/ `AUDIT-2026-12-07-evolution-structure-plan.md`（**部分断言过时**，顶部有 2026-12-09 实测更正表） |
| **⑥ 对话原始材料** | 只作原话来源，**不直接引用** | `conversation_wechat.md`（8822 行，抽取版 `CONVERSATION-WECHAT-EXTRACT-2026-12-06.md`） |

**三条维护规则（此后据此工作）**：

1. **先找既有文档再写**。新结论若属于某活文档的主题 → **改那一篇**，不新建。
   本轮即如此：`R93` 进 `RULINGS.md`、Phase 20 进 `ROADMAP.md`、
   过时标注就地加在 `AUDIT` / `DESIGN` / `DECISION` 顶部，**没有新建第四份文档**。
2. **文档会过期，断言必须带「实测于」时点**。`AUDIT` 是活教材：它写于 12-07，
   12-09 实测发现 4 处计数过时、1 处方向性误判（说顶层结构"没做出来"，实际骨架已在）。
   **引用审计类文档前，先核当前代码。**
3. **作废不删**。作废文档保留并在其**顶部**写明作废原因与替代物——删掉就断了取证链；
   让它继续"看起来有效"才是版本错乱的根源。

### 0.2 废弃 stash 与 VU 层（已删除，不得采用）

Phase 07 的废弃草稿曾隔离在 stash `f2340cf0af55cf7f1a9dba69de77816f1c4b8746`
（`Phase 07 discarded GUI mechanism…`），**已于 2026-11-27 从 stash 删除**，
`git stash list` 为空。它随 glibe 的整个 GUI/VU 层一起被丢弃：不得从它或任何
Phase 07/08 归档取代码、设计或"原有实现"。历史记录见
`docs/ISSUE-2026-11-26-gui-rewrite.md` §6 与
`deprecated/2026-11-27-vu-cleanup/`。
当前有效状态：`.planning/ROADMAP.md` 的 Phase 09（VU 清理完成）——
glibe 只剩纯领域 model，无任何 view/update/app 代码。

---

## 1. 当前真状态（2026-11-27 VU 清理后实测）

### 1.1 六门禁

```
export PATH="/opt/homebrew/bin:$PATH"
gleam format --check src test          # exit 0
gleam check                            # exit 0
gleam test                             # 155 passed, no failures（2026-12-09 实测）
gleam docs build                       # exit 0
gleam export package-interface --out /tmp/glibe-interface.json   # exit 0
gleam build --warnings-as-errors       # exit 1 —— **9 warnings**（2026-12-09 实测）
```

> **⚠ 2026-12-09 基线更正** —— 上面这行「WAE exit 0」是 **2026-11-26 的旧基线**，
> 早已不成立。当前实测：**9 条警告**，分布：
> - **8 条**在 `ib/sourcebar.gleam:804-875`（IB skeleton：5 条未用函数参数 + 3 条 `todo`）
>   —— owner 2026-11-30 认可的骨架，Phase 19 逐条分类处理；
> - **1 条**在 `desk.gleam:82` —— `broker_at` 的 miss birth `todo`
>   （provider 身份归属 feed 边界，16-04 记录 → Phase 20-04）。
>
> **不得抬基线**（glib `59-01`：抬基线让它变绿 = 禁止），逐条消灭或由 owner 明示保留。

持续集成（CI，`.github/workflows/test.yml`）跑的是 warnings-as-errors（WAE）→ gleam test →
gleam format --check；本地六门禁是 R48 固定关。
`--warnings-as-errors` 只在 `build` 子命令有，`check` 顶替不了；禁止 `_` 前缀批量静音。

### 1.2 当前代码路径（纯领域，无 VU）

- glibe 现在是 **23 个纯领域 `.gleam` 模块**：`desk / broker / instrument / timeframe /
  leaf / branch / databar / sourcebar / config / binance/rest / desk_ingest` 等。
  没有 app/view/update/renderer/feed 模块，没有 `src/glibe.gleam` 入口。
- **四层顶层骨架已存在**（2026-12-09 实测确认）：`Desk(brokers: Dict(BrokerId, Broker))`
  → `Broker` = `BinanceBroker | IBBroker` 变体（各 provider 自己的 Account）
  → `Instrument(timeframes: Dict(Interval, Timeframe))` → `Timeframe`。
  **但 owner 2026-12-09 判定「顶层结构没做出来」指的是更上面一层**：
  **Desk 之下分「分析部门 / 交易部门」、交易同时支持自动 + 手动 —— 这一层从未落地**
  （`src/glibe/trading/` 只有 `signal.gleam`）。见 `docs/RULINGS.md` R93 与 ROADMAP Phase 20。
- 数据链（领域层）：`binance/rest.gleam` 从 `data-api.binance.vision` fetch/decode 真实
  kline → `SourceBar`（R28）→ `desk_ingest.feed` 按三个 identity key 路由 →
  `sourcebar_gate` → `databar_processing` → `working_databar_archived` → 一根 `DataBar`
  按自身 `idx` 归档进 `databar_dict`（`Dict(Int, DataBar)`，owner 2026-11-28；BEAM map
  insert O(log n)，按 idx 寻址取前一根 / 离场 bar）。
- `desk_ingest.feed` 是从已删 VU 层归位回来的纯 `Desk → Desk` 领域函数（R33/G1/G5）；
  RED→GREEN 领域测试在 `test/desk_ingest_test.gleam`。
- 11 个测试文件全部是领域测试；VU 测试（engine_shape/stream/interaction、live_feed）已删。
- 依赖只剩 Gleam stdlib + `gleam_time`；`plushie_gleam` / `bar_stream_chart` 已从
  `gleam.toml` 移除。
- 运行/交互证据（原 `LIVE seed` 日志、get_tree shape 计数、crosshair 0→3、SVG 产物）
  全部属于已删 VU 层，归档在 `deprecated/2026-11-27-vu-cleanup/docs/`，不再是当前证据。

### 1.3 为什么没有 view/update 层

owner 2026-11-26 裁定 glibe GUI 层零原创价值，2026-11-27 执行整层删除、零代码移植
（来源 `docs/ISSUE-2026-11-26-gui-rewrite.md`）。glibe 只保留领域 model；任何 view/update
机制（单 App 多窗口、`command.stream`、widget state 回送、scoped 路由）都是已废弃历史，
见归档的 Phase 07/08 计划。当前唯一开发方向是领域层：按 GDLTDD 补领域能力与测试。

---

## 2. 不可破坏的结构不变量

1. **单一 Desk**：`Desk → Broker → Instrument → Timeframe` 单向持有；`Desk` 是唯一顶层
   Value。没有第二个 model、影子 `Desk` 或 databar 搬运。
2. **唯一发布点**：`timeframe.working_databar_archived`。每根按其 `idx` 存入
   `databar_dict`（owner 2026-11-28）；`working_databar` 是 single source of truth，
   下一根 idx = `bars_listed` = `dict.size`（O(1)），无平行计数器。
3. **纯领域 ingest**：`desk_ingest.feed` 是唯一 `SourceBar → Desk` 入口，按三个 identity
   key 路由，`SourceBar` 一到达即处理、归档、不再回头（R33/R38）。
4. **归属**：一个文件一条 ownership 关系（R50/R80），同类函数跟着 owner 走（R81）。
   动手前问「谁读写这个具体值」，答不出就不创建 type/module。
5. **真实数据**：失败只记日志重试，永不回退到合成数据（fallback）；历史与实时是一条流（R33）。
   取数窗口 ≠ emit 数据；fetch 每次只把水位线之上的新 `SourceBar` 交给正常到达路径。
6. **复杂度/列表**：列表最新在前，取更旧元素用 `list.drop(xs, 1)`，不用 O(n) 的
   `list.last`；禁止 O(n²) 全窗重算 / `Σx²−(Σx)²/n`。owner 的「Qn2」永远指 O(n²)。
7. **命名/词法**：构造器写全名；Gleam 没有 enum，写自定义类型（custom type）或
   闭合类型（closed type）（R45）；不用 `new`/`create`/`make`（R49）；
   `LEAF` 是专有名词，只指 `leaf.gleam` 里
   `DataLeaf` 的 `YinLeaf` / `YangLeaf` 构造器，不用于其他「最底层」含义。
8. **BEAM 原生**：`target = "erlang"`；`@external(erlang, …)` 正常且必要；禁止手写
   `.erl` / `.ex` / `.mjs` 进 `src/`，禁止 JS/webclient/前端框架。
9. `config.gleam` 只放用户可设值；派生数学、UTC 网格、递归算术不是设置。
10. **流的单向性（R83）**：一根 `SourceBar` 到达即处理、归档，之后不再进入数据路径；
    任何带「再做一次」含义的 `re-` 前缀说法都不用于描述本系统。描述只写系统是什么。

---

## 3. 模块归属图（先读再改）

完整模块清单以 `find src -name '*.gleam'` 为准（当前 23 个）。归属要点：

| 模块（组） | 拥有什么 | 不搬到哪里 |
|---|---|---|
| `binance/rest.gleam` | HTTP + JSON → `SourceBar` 的唯一数据源边界 | 不放通用数据源框架、不放 feed/poll 进程 |
| `desk_ingest.gleam` | 唯一 `SourceBar → Desk` 领域 ingest（从已删 VU 归位） | 不放 view/update wire、不放 IO |
| `desk/broker/instrument/timeframe` | 各层 Dict 与自己的读写对 | 不跨层代写 |
| `leaf/branch/databar/sourcebar/api/*/signal` | 指标闭合集与领域类型 | 不放显示/投影状态 |
| `config.gleam` | 用户可设值 | 不放派生值 |

已删除的 VU 模块（`src/glibe.gleam`、`app/*`、`live_feed.gleam`、`dev/export_tree_svg.gleam`）
不再列入归属图；历史描述见 `deprecated/2026-11-27-vu-cleanup/`。

---

## 4. 失败模式（自己查，不等别人指出来）

- **假绿**：断言比被测机制弱的测试不算过。R82 的教训（单测绿 ≠ 窗口有图）在领域层的等价
  形式是：断言必须在机制失效时转红，而不是恒定成立的字符串/长度比较。
- **假证据**：手工 SVG / 静态拼图 / 旧截图不能叫「运行结果」；VU 期的 get_tree / renderer
  证据已随该层删除归档，当前证据是六门禁与领域测试。
- **假对称**：拿 try_plushie 或已删的 VU 层机制当范式。try_plushie 只是 plushie 技术试验，
  业务部分不可借鉴；已删 VU 机制见 `deprecated/2026-11-27-vu-cleanup/`。
- **假归属**：凭「统一措辞」批量改文档，或把不同 ownership 塞进一个文件；每句 `////`/`///`
  必须重新对着本模块事实写。
- **工具错**：怀疑结果时先查过期的构建产物（删除 `build/dev` 后重新执行门禁），再查 `sed`/`awk`
  调用，最后才查代码。`sed` 在本机是 toybox，`-i ''` 会静默不生效；优先用编辑器精确替换，
  其次 `/bin/ed` 或 `/usr/bin/awk`；**禁止盲删行号**。**禁止任何 Python 文件操作**
  （owner 逐字：*「禁止在任何情况下使用Python！只会干扰，没有任何可取之处。」*）。
- **文档漂移**：改了代码就同步 ROADMAP/SUMMARY；决策区保持 0；不要把 PENDING 当
  待办清单；不要把历史裁定复制进新的散文式文档。
- **用词污染（R83）**：曾有 AI 用不存在的概念描述单向流，导致文档与计划连锁污染并被
  owner 多次阻止。判据：每句只写系统里真实发生的事；遇到说不清的词就删掉重写成正面
  陈述，不扩大任何词的使用范围。历史裁定原文是唯一可引用原词的地方。
- **提交**：普通 fast-forward push 直接做；`--force` / `--force-with-lease` / rebase 后强推 /
  删远端分支必须先问 owner。绝不 `rm -rf build`（构建产物过期时只删 `build/dev`）。

---

## 5. 已删除的 VU 层与历史计划（归档）

原 Phase 07 `native-stream` 计划的全文（含 `command.stream` 接线、on_event → Msg → update
推演、端到端验收线）已于 2026-11-27 随 VU 层清理归档到
`deprecated/2026-11-27-vu-cleanup/planning/phases/07-native-stream/`。D1（provider 拒绝未收盘
kline）落在领域层并保留；其余机制全部作废，不得执行。owner 裁定来源见
`docs/ISSUE-2026-11-26-gui-rewrite.md`。

---

## 6. 常用命令

```
export PATH="/opt/homebrew/bin:$PATH"

# 六门禁（见 §1.1）
gleam format --check src test
gleam check
gleam test
gleam docs build
gleam export package-interface --out /tmp/glibe-interface.json
gleam build --warnings-as-errors

# 文本校验
git diff --check
git status --short
git stash list          # 必须为空（Phase 07 废弃草稿已删除）
git log -1 --oneline
```

当前 glibe 是纯领域库，没有 `main` / `gleam run` 入口，也没有运行时树导出工具
（均随 VU 层删除）。做完一个 GDLTDD task 后，在本文件 §1 更新实测数字，并在
`.planning/ROADMAP.md` 留收口记录；交接链不能断。
