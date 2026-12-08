# 证据索引 — 三项目 owner 原话归档（2026-12-07）

> **性质**：调查搜集证据阶段的收口产物。按**概念**归档，每条带出处与级别，不写方案、不碰 `src/`。
> **辨声规则**（实测）：`docs/conversation_wechat.md` 8822 行无说话人标记——
> - owner = **纯英文口语行**（常有拼写错误：`funtions` / `mastrategy` / "I can write"）；
> - 对方 = **中文叙述 + `text` 代码块里的英文**（如 `5590` / `7702-7704` / `8116-8128`）。
> - **级别只按说话人，不按内容对错**：对方说得对也只是参考层。
> - glib `docs/` 是禁用 AI 散文（R38/R42），**只取 `[user 日期]` 逐字句**。
>
> **级别标签**：`逐字` = owner 当前消息或英文口语行 / glib `[user …]`；`参考` = 对方总结；
> `裁决` = owner 已写入 RULINGS / 本次消息；`推断` = 我的结论，无权威。

---

## 1. 顶层结构：单一 Desk / 分析 + 交易两部门

| 概念 | 出处 | 原文要点 | 级别 |
|---|---|---|---|
| type 树从顶到底 | 对话 L5077 | *"this is a type system, from top to bottom"*；伪 `Desk(brokers: Dict(int, Broker)) → Broker(instruments, accounts) → Instrument(timeframes) → Timeframe(databar_dict, next_idx)`；`next_idx` = 给下一根 DataBar 的本地变量 | 逐字 |
| Desk 含 Broker | L5155-5156 | `Desk contains Broker` / `Broker contains Instrument` | 逐字 |
| 树只是分析半区 | L6375 | *"this is just the databar processing part of the system"*；Account 系统须在 `Broker >>> Account` 找到位置 → `Account module` | 逐字 |
| 分析/交易分界 | L7171-7172 | `Desk/Broker/Instrument/Timeframe = Databar + Signal production`；`Broker/Account = trading management` | 参考（`text` 块） |
| 两部门命名 | owner 2026-12-07 本次消息 | 单一 Desk 之下「分析、交易两个大的部门」，交易同时支持自动与手动 | 逐字（本次） |
| desk 裁决 / account 执行 | L7525-7526 / L7703-7704 | `Desk watches, judges, and decides` / `Account layer handles real trading management`；`Desk resolves cross-timeframe meaning` / `Account executes desk-approved decisions` | 参考（`text` 块） |
| 跨周期冲突归 desk | L7536 | 1m Buy vs 1h Sell 时 *"the desk will decide what to do"*；短周期先平，不构成真正冲突 | 逐字 |
| 一 Desk 一人 | L6375 | *"Given we have one desk for one person"* | 逐字 |

## 2. Strategy / Signal / Action

| 概念 | 出处 | 原文要点 | 级别 |
|---|---|---|---|
| strategy = 函数模块 | L5579 | *"strategy is just a module of funtions, which produce a special 'indicator' which is of type Action { Buy Hold Sell Watch }, it is not a container"* | 逐字 |
| 窄义 strategy | L5966 | *"strategy here is narrowly used, not including trading management. so it is more like an indicator…"* | 逐字 |
| Action = Signal | L6375 | *"Action itself is the same as Signal, but a different name"*；不建 MaStrategy/MacdStrategy | 逐字 |
| strategy 无 state | L6365 / L5590 | L6365 *"It does not manage trading, accounts, orders, risk, or execution"*（逐字）；L5590 `State = belongs to Context / Runtime / Account / Timeframe, not Strategy itself`（**对方 `text` 块，参考**） | 逐字 + 参考 |
| 信号跑在 last closed state | L7182 | strategy 用 timeframe 的 last closed state，`working_databar` 为焦点、其余辅助；*"Neither signal nor action is perfect, desk watches and decides"* | 逐字 |
| 第五态 Exit | L8128 | `Buy / Sell / Hold / Watch / Exit` | **参考**（对方 `text` 块）——owner 逐字只有四态 `Buy/Hold/Sell/Watch`，不据此加构造子 |
| Signal 四态已定 | AUDIT §撤销记录 + `RULINGS.md:2194` | 现行代码三态来自 deprecated 旧代码转录，已被记为错；R13 只要求闭集是 type、不规定数量 | 裁决 |

## 3. 分析链：gate / settings / 状态容器

| 概念 | 出处 | 原文要点 | 级别 |
|---|---|---|---|
| gate 是唯一转换口 | glib `DESIGN.md:1535-1540` `[user 2026-10-12]` | *"you should define the converting functions separatedly in sourcebar module, using databar_from_{provider name} as theirs names"*；*"The sourcebar_gate is only where you can get unified databar type values from various sourcebars"* | 逐字（glib 冻结源） |
| gate 归属未决 | R71（11-24）+ 工作树批注 | R71 *"转换函数放在 timeframe定义呀…转换函数完全可以读 databar_list, 所以idx不是问题"*；批注 *"this function isnot fixed yet"* | 裁决 + 批注 |
| settings 归属 | R46 / R91 + 工作树批注 | R46 *"config.gleam is a must"*；R91 *"the IntervalSettings…in fact is interval…you can keep it unchanged"*；新批注覆盖：`databar_processing` 不该接 12 字段 settings，timeframe 已有 `sourcebar_list` 可知 interval | 裁决 + 批注（覆盖） |
| R92 过程状态 dict | 对话 L1668 + `RULINGS.md:7641` | *"你说的中间state，用dict来做，可以每一个指标一个dict"*；每指标一个 dict、key 用 `IndicatorKey`、值异构 tuple | 逐字 |
| R92 容器已落码未接线 | git `36124f5`(RED) → `40ab7ab`(feat)；`grep indicator_state src/glibe/*.gleam` 仅命中自身 | `indicator_state.gleam` 存在但零消费者；KDJ/BB/SMA 仍走老路 | 实测 |
| 无第二 state 记录 | glib RULINGS `:148` | `There is no second state record`（BarState/StreamState 溶解、`prev_*` 删）——与 R92 逐指标状态**不是同一层** | 逐字 |

## 4. 技术路线 / 前驱关系

| 概念 | 出处 | 原文要点 | 级别 |
|---|---|---|---|
| 变体才是对的 | try_plushie §40 `22cd312`（11-19） | *"定义变体才是对的，glib 是错误的…glibe 应该做好了"* | 逐字 |
| 前驱只作参考 | try_plushie §41 `e3b8ec3` | *"glib有部分成功的代码…AI纸上谈兵，计划文档搞了很多，代码完全脱节瞎写…仅作为参考资料"* | 逐字 |
| glib 冻结 | owner 2026-12-07 | 冻结 = 无后续开发；放弃 JS target（*"javascript 会引诱AI coder做错事"*）；`sourcebar_buffer→sourcebar_list` 是偿还历史欠账，不改变冻结 | 逐字 |
| erlang-only | owner 2026-12-07 | *"glibe和以后所有项目一样，都是单纯erlang target，不存在双重target"* | 逐字 |
| 变体 vs 独立皆可 | owner 2026-12-07 | *"可以设计成变体，也可设计成独立的模块"*；*"完全根据实际情况决定…不要凭记忆胡乱决定"*；*"GDLTDD就是用来做这种复杂决策的…空的框架去实验两种方案"* | 逐字（本次） |

---

## 5. 调查完成度自评（自己推敲，不请 owner 判定）

| 来源 | 规模 | 本轮覆盖 | 判定 |
|---|---|---|---|
| `conversation_wechat.md` | 8822 行 | 全文 ASCII 行 1759 条导出，按 6 组概念关键词筛读；关键行（5077/5155/5579/5590/5966/6375/6365/6861/7092/7111-7123/7171-7182/7525-7536/7698-7706/8108-8137）逐段辨声 | **完工** |
| glib 五份 docs | DESIGN 104 / NAMING 36 / RULINGS 224 / STATE 32 / SYSTEM_MODEL 31 条 `[user …]` | 全部逐字句定位；相关概念（gate/settings/state/stream/branch）读原文；其余按索引可追 | **完工**（按概念，非逐字通读每句） |
| glibe 工作日志 | 32 份 | owner 原话密度高的 12 份全读；其余索引定位 | **完工**（按概念） |
| 三项目 git 时间轴 | glib 737 / glibe 475 / try_plushie 23 | 全量 commit message 导出 + 关键 commit diff 核验 | **完工** |
| 代码实然 | 23 模块 + 测试 | 顶层类型、分析链、R92 容器、provider 边界、六门禁实测 | **完工**（支持本层决策；实现时逐模块再读） |

**结论**：调查搜集证据阶段**完成**，可以进入任务结构定稿与 P 阶段计划。
**保留**：实现每个具体模块时，仍须按 GDLTDD 步①重读该模块源码与测试——本索引是**地图，不是替代品**。
