# MEMORY — glibe (index; full authority: docs/RULINGS.md; dated logs: .workbuddy/memory/YYYY-MM-DD.md)

## Authority
Owner words > spec > legacy code > inference. 每条断言标出处（owner 逐字 / glib 行号 / 推断）。
User=emptist; I=space-bunny. glib **FROZEN**（只读快照：`src/`、`.planning/`、`docs/` **都可以引用**，都可能含 owner 指示 —— owner 2026-11-20：*"你引用 glib 文档和代码都可以，因为他们已经冻结了"*；owner 2026-12-29 更正：**docs 散文不是禁用**）。**冻结真因**：① JS target 环境下低智商 AI 受 JS/TS 影响把 Gleam 代码与设计带偏（故 glibe 纯 BEAM 无 JS）；② 未走 GDLTDD ⇒ 文档记的 owner 设计与 AI 代码常脱节、命名混乱（R38 #3：*"文档写对了是因为我教的，代码写成什么样，AI自己都不清楚"*）⇒ **纪律 = 文档与代码对照读，核到 owner 原话或实现，不盲信任何一边**（R38/R42）。
**引用纪律**（R101.1 M5 / R102.1）：引用必须能核到出处；核不到写"未知来源"；**引用前先确认那个编号说的是不是这件事**；**不许挂 owner 的名字**。

## 补课铁律（owner 2026-12-01）
所有发现 = 隐藏到策略出错才爆的潜在缺陷 ⇒ **扫整个类，不只被点名那处**；**不许在已知缺口存在时 fake-green**。
`rest` = RESTFUL 禁用；禁 `re-` 前缀（stream 单向）；禁 deprecated 词（R45）。

## Direction
gl(gleam)+ib(IB)+b(binance)+be(BEAM)+e(erlang)。谱系 Smalltalk→seib(CoffeeScript)→glib/idib→**glibe=唯一未来项目**；ibOptions=旁支（结构不移植，R34）。
**BEAM terminal，无重写**；**单 target=erlang**（禁 dual-target，owner 2026-12-07）。**纯领域模型**（VU 层已删，ingest=desk_ingest Desk→Desk）。
Gleam 知识：~/gits/gl-center skill + references/gleam-core.md（判 Gleam 前必读全文）。

## Process（R19 强制）
每模块：//// 命名 → types → 每个 item 的 /// → todo → **tests RED → bodies GREEN**。
**正确顺序：先写 RED（钉"要什么"）→ 确认红 → 删掉被取代的旧测试 → 写实现 → 绿了再提交**。
**六门禁**：format --check / check / docs build / export package-interface / test / WAE（R48，基线 **9 条**）。
**PDCA**：Check 不过 ⇒ **回到 Plan**（改计划或问 owner），不是"再改一版看看"。
**形态以 glib 为准，不自己发明**；**参数用 custom type，不搞数字游戏**；**直接更新 type value 交给下一步**（Gleam record 不可变 ⇒ "更新"= 重建）。
**提问 ≠ 裁决**（owner 12-12 我把提问当裁决 ⇒ `next_idx` 删→恢复→删三轮）。
**AI 造的垃圾 ⇒ 我自己写 issue + 查根因，不问 owner "A 还是 B"**。
**owner 说 law ⇒ 直接写进 RULINGS，不问**。
**查到问题立刻落纸**（issue / 交接班）—— 积分用完会终止，什么都留不下来。

## 我的失败模式十种（**形状，不是事件**；详见 HANDOVER §10.2）
F1 代码先测试后 · F2 删旧函数后把旧测试改成测新函数 · F3 把提问当裁决 · F4 **伪造引用**
（把 glib 的话标成 owner 的话，累计三次）· F5 批量改文件不看语义 · F6 批量改不校验行数 ·
F7 自己发明形态 · F8 过程式/位置式命名 · F9 手写全字段 · F10 **测 Erlang 推 Gleam**
 · F11 **批量替换的结束标记没先验**（awk splice 的 `skip` 没关 ⇒ 文件尾部 111 行被删 ⇒ 靠 `git checkout` 救回）
（Gleam `/.` 除零 = 0.0，Erlang 的 `/` 才崩 ⇒ 两个语言分别实测）。
⚠ **F1/F4/F6 出现过三次以上** ⇒ 这三个形状是最高频的坑，改代码前逐条对照。
- **F12 owner 已给判据后仍继续核验（2026-12-29）** ⇒ **浪费预算**：owner 两次点出
  "archived_databar 就是刚存进 dict 的那个 working_databar"，我还在核别的文件 ⇒
  **owner 已给答案时：先把答案变成判据，再去找命中点**，不要重新论证。


## 关键 law（R102–R111，详见 RULINGS）
- **R102 命名法**：type/function/field 名是**法律**；参数与变量名必须一致地用它们；**设计对 + 归属对 ⇒ 永无冲突** ⇒ 不需要"名字→字段"翻译层。
- **R102.3 引用规范**：注释里引用 **function 必须写 `name(..)`**（`leaf_depth(..)`）——不写会被读成字段 ⇒ misleading。**不适用** type / field / module。
- **R102.4**：`dict.size` 必须写 `dict.size(..)`（不带括号会被读成零成本字段事实；实为 **O(n) 遍历**）。
- **R102.5**：批量脚本 ①不依赖 `//` 在行首（缩进 `///` 也要）②跳过逐字引用区 ③**改前后行数必须相等**，不等不替换。
- **R103 中间状态**：中间状态**必须、不可避免** ⇒ 载体按成本选（helper type / dict / 放 `DataBar` 上）；helper 命名 `OriginalTypeNameHelper`（`Kdj`⇒`KdjHelper`）；**严禁数字 tuple**；helper 必须挂在**真实存在**的 type 上。
- **R104 Gleam 事实**：**只按 Gleam 规则推理**（别拿 Erlang 推）；**glib 冻结了可以犯错 ⇒ 按正确的做，不必等裁决**（但必须可证）。
- **R104.1 浮点（官方文档）**：Erlang target = 64-bit IEEE 754，**无 NaN/Infinity**（溢出抛错），**除零 = 0.0**（Gleam 定义；Erlang 的 `/` 才 `badarith`）；浮点比较用官方 `loosely_equals`/`loosely_compare` ⇒ **测试不挑"能整除"的输入**。
- **R105 两条判据分开**：①**这个概念/形态是 owner 说的吗**（归属）②**这个读者存在吗**（存在性）⇒ 混用会把"缺应用层"误判成"AI 垃圾"（glib 本来有 web/dashboard/wisp 层，glibe 重写时漏了）。
- **R110 record 取代数字 ⇒ 查表一起消失（owner 2026-12-29 law）**：
  *"如果你保存 archived_databar, 那么不仅idx有了，而且很多其他信息也不用去查询dict了"*
  ⇒ 三条判据：①`archived_databar` **就是**刚写进 `databar_dict` 的那个 `working_databar`
  （同一处更新 ⇒ 按 idx 查回来是**纯浪费**）②上一根 bar 的**指标全在那条 record 上**
  ⇒ **0 成本** ③"手里有 record 还查表找它"是**一类**病，不是三处 bug。
  ⇒ **与 R107 互补**：R107 禁"把 record 拆开"，R110 禁"把 record 拆开后绕道查表找回来"。
  ⇒ 已删查表：`desk_ingest.gleam`（21-09-1）· `sma.gleam` + `timeframe.gleam`
  两条 idx−1 fallback（21-09-2 **已全部落地**，fixture 同步改忠实于生产；生产代码"为上一根查 dict" = 0）。
- **R111 路线与语言（owner 2026-12-29 law）**：*以 BEAM 为主，主要采用 Gleam 和 Elixir；Elixir 经测试 AI 不容易犯错，
  Gleam 对人类更清洁极简、为主要语言；本项目是 Gleam+BEAM 版。* **exib 条件开关**：glibe 成功 ⇒ 不再开发 exib；
  glibe 失败 ⇒ 基于 glibe 积累让 AI 用 Elixir+BEAM 开发 exib（方法 EDLTDD）。已改 gl-center 四份 canonical（in place 硬链接不断，commit `5a7a8d5`）。
  **模型分工**：以 kimi-k3.2-Flash 为主，限时免费模型只做简单工作。
- **R107 type 是最小单元（owner 2026-12-25 law）**：*"既然你设计了 type 就不要去拆分它，
  既然你认识你爸爸，就不要把你爸爸拆成解剖台上的一堆肉，然后再去拼装"* ⇒ **判据：一个函数
  同时需要同一 record 的两个以上字段 ⇒ 它该收那个 record 本身**（参数 / 返回值 / 函数类型
  三条推论）。**机制**：`scripts/check-split-types.sh` + `docs/SPLIT-TYPE-ALLOWED.txt`（29 条）⇒ 新增「参数多或返回 tuple」候选 ⇒ 门禁红。
- **R108 数据源各自的 type 反映各自的实际**（owner 2026-12-27）：provider type = 源的真形状（IB 21 barSize + `wap`/`count`）⇒ 不为对齐标准 `SourceBar` 而改名/删字段（`IbSourceBar.time` ↔ 系统 `timestamp`，在门处相遇）。

## Rulings index（全文 docs/RULINGS.md）
R12 地板 · R13 闭集=type · R14 src 只用 Gleam · R15 IB=股票/ETF · R19 流程 · R20 Desk▸Broker▸Instrument▸Timeframe · R21 全名构造子 · R22 Symbol=name · R23 interval 在 KEY · R24 Mist+Wisp · R25 TPlus1 · R26 Asset/Exchange/Market · R27 Timestamp · R28 provider shapes · R29 closed=UTC 网格 · R30 web clock=输出投影 · R31 BEAM facts≠system · R32 按所有权加字段 · R33 LIVE 纯 Desk→Desk（无 actor/clock/poll）· R34 seib=CoffeeScript · R35 SwiftUI in View · R36 Market/Broker 不从属 · R37 两个归属关系 · R38 禁 rewind · R39 SourceBar→working_databar→databar_dict · **R40/41 管道=形状（subject 在前+返回同一 subject；事实走字段不走 tuple；bar 是 `working_databar` 字段，不沿管道传）** · R42 glibe=抄 glib + owner 修正 · R43 推敲=核验空架子 · R44 doc-tdd · R45 禁 deprecated 词 · R46 TimeframeSettings 已删 · R47 声明 readers/writers · R48 WAE · R49 new/create/make=bug · R50 一个文件=一个归属关系 · R80 type/module 按归属 · R81 同一归属的函数不散落 · R82 单测绿≠窗口有形状 · R83 词法根因=AI 用词不当；**活动文档只正面陈述，被否概念禁用** · R84 Binance history(HTTP)/realtime(WS) · R85 Account 挂 Broker，各 provider 自己文件 · R86 Broker=provider 身份 · R87 idx 来自 `archived_databar.idx + 1`（`next_idx` 已删）· R88 **禁字段包装访问器**（返回字段的函数=垃圾）· R89 ETF export 逐 bar 项、零 codec、出口写一次、禁 list.map · R90 `x_to_y`/`y_to_x`，**禁 `from(..)`** · R91 databar_processing 的 settings 就是 interval · R92 过程状态每指标一个 dict（**实现从未落地**）· R93 owner 三项 timeframe 改进 · R94 owner kdj 批注分析 · **R95 owner 伪代码裁决决策 B**（转换是顶层管道一步；`sourcebar_gate` 只接 sourcebar；glib 的 `databar_processing(tf,databar,publish)` 不移植）· R96 rsv + 指标接 archived_databar 落地 · R97 next_idx 冗余分析 · R98 出处纠正/方法论/fixture/list/待决 E · R99 SmaSeries 层审视 · R99.1「不要试图减少移动平均线」· R100 dict.size 不需要/就地展开/禁缩略名 · R100.1 两个 idx 字段各场景用法 · R101 指标层"拆了又装"复查 · R101.1 管道三句/两个 bar/字段名是法律/伪造引用/PDCA · R102–R102.5 命名法与引用规范 · R103 中间状态形态 · R104 Gleam 规则与 glib 可犯错 · R105 两条判据分开 · R106 批评史 · R107 type 是最小单元 · R108 数据源各自的 type · R109 机制必须先证明它会红 · **R110 record 取代数字⇒查表一起消失** · **R111 BEAM 为主、Gleam 主语言、Elixir 低错率、exib 条件备用** · **R112 Action 四态 + S2 补正** · **R113 待决只写专属文档，对话禁提** · **R114 正确清洁严密高效⇒能自裁的不问，只问确实不知道的** · **R115 交易按 broker API 禁预抽象（非 OOP）Binance 为主；sourcebar 完结按 provider API，时钟最后** · **R116 整体架构优先于细节/Plushie 无 Rust 预编译** · **R117/R117.3 app 只在 BEAM/Elixir 语境（多实例 `plushie.start`，Elixir `Application`=behaviour+根监督树+节点唯一生命周期）** · **R118 model→view control 触发在 `working_databar_archived` 完成后的静止瞬间（`archived_databar` 新、`working_databar=None`、下一根未达）** · **R119（owner 19:38 修正 R118 §3）**：单根 bar 处理入口定位 **`Timeframe` 层**（`sourcebar_gate`→`sourcebar_ingested(tf, qualified, emit)`，不惊动 `Desk`；`Instrument.timeframes` 只动一个 interval 槽位，各 Timeframe 按自己节奏并发）；view 触发**直接放在 `working_databar_archived(tf, emit)` 内部**：`Some` 分支先构造新 `archived_timeframe` 立即调 `emit(archived_timeframe)`，`None` 绝不 emit；内管 `databar_processing` 仍单参数纯函数（R95）；emit 通道由接线处闭包捕获（如闭包内 `plushie.dispatch_event`）。`desk_ingest.ingest_sourcebar(desk, req, emit)` 是 AI 方案乙非 owner 命名，保留但降为可选槽位写回工具。沿用旧函数前必问「这函数放这模块对吗？需要惊动上一层 Desk 吗？」并分清 AI 设想 vs owner 原话。 **R120**：整体 Desk 沿 type value spine 重建；整体 Desk 替换在本根 Timeframe 完成后由唯一 Desk 持有者串行合并（禁并发方旧快照整棵覆盖），SourceBar 业务入口归 Timeframe 层、AI `desk_ingest` 入口定位不当；view `emit` 仍在归档内不等根 Desk。22-18 仅立项未动代码，执行清单见 `22-18-PLAN.md`。R120.1（owner 19:52）：根 Desk 放在项目 main（src/glibe.gleam）里作局部循环状态持有，main 循环是唯一合并者，worker 只持 Timeframe 不持 Desk 副本。**

## Runtime（owner 2026-12-08；全文 docs/BEAM-RUNTIME-AND-RESOURCE-POLICY.md）
并行单元 = **BEAM 进程**（不是切片）；多核要多进程（broker × instrument × interval 各一进程）。BEAM 不调度 GPU。CPU 占用按百分比上限（"克制的分布式"，不假设独占机器）。

## Measured
Gleam 1.19.2 / OTP 29 / gleam_stdlib 1.0.5。import `mod.{type T, Ctor}`；无 `T(..)`；custom type 名义化；module-qualified ctor pattern 合法、type-qualified 语法错；`@external`+Gleam body 可；opaque ctor 跨模块私有；互 import 环可；`fn(of:T)` 错；fn 名不能以 `_` 开头；`assert … as "m"`；**不 panic / 不 case Bool**；OTP 内建免依赖；dict key 任意类型。stdlib 1.0.5：**无 `list.at`**；`list.drop(xs,1)` O(1) vs `list.last` O(n)；**list 是 newest-first**（但**本项目测试数据两种都有** ⇒ 取"上一根"一律按 idx）。

## Conventions
- `config.gleam` = 用户可设值；派生数学/wire code/UTC 网格/递推算术**不是 settings**。
- 文档量 ∝ 错误数；**不要模仿 glib 的文档体量**。
- 模块/类型归位（R80/R81）：先问"谁读谁写、哪层拥有"；**别过度拆分**。
- 两个 `.planning/`：glib 只读；glibe 归档+重建。plan skill 用 **`planning-and-task-breakdown`**（owner 2026-11-26 点名）；**禁用 `create-plans`**（自带 WorkBuddy DO-NOT-USE 声明）。
- **"Qn2" = O(n²)**（禁批量全窗重算；只做 O(1) 流式）。
- Gleam 无 enum ⇒ custom/closed type；"enum" 只出现在逐字引用里（R45）。
- LEAF 只指 YinLeaf/YangLeaf；不指 Timeframe/依赖末端。
- **R113/R114 待决纪律（owner 2026-12-30 law）**：R113 待裁决事项**只写进** `docs/PENDING_DECISIONS.md`，**对话中连提都不提**（不列条目/选项、不问「回 A/B」，文档内也平列不预设推荐）。R114 四原则**正确·清洁·严密·高效**：能按四原则与既有 owner law 定案的**AI 直接自裁执行**（理由写 RULINGS，明确标 AI 决定不挂 owner 名），**只把确实不知道、缺领域事实或 owner 原话冲突的问题留给 owner**。
- **R114 已定案（勿再问、勿改回）**：KDJ 极值 record = **`KdjHelper`**（遵 R103 `Kdj⇒KdjHelper`，非 KdjExtrema）；`DataBar.signal`→**`action`**；last action **不加 Timeframe 字段**、直读 `archived_databar.action`；`interval.all()`/Dict settings 表/运行时 validate 在 22-08 用两个穷尽 `case` 函数（`default_sma_for_bbm`/`default_branch_exit_leaf_size`）取代；`kdj_d_period` 从 `IndicatorSettings` 删；`SmaSeries`→**`MovingAverage`**（构造子 `MovingAverageTiny`…`MovingAverageHuge` 遵 R21，22-08）；`desk_ingest` 保薄路由 `ingest_sourcebar` 与 `PriceCheck*` 命名。
- **R115 交易与 sourcebar 完结 law（owner 2026-12-31 law）**：交易严格按 broker API；**禁预抽象通用 trading types**（非 OOP，有意义才抽象且是以后的事）；Binance 为主，先参考 seib（`~/gits/hub/tools_ib/seib`）与 ibOptions（`~/gits/hub/ibOptions`）再研究 Binance 手工+自动交易 types —— 属分析设计工作，**等积分足够时做**（任务 **22-13**，方法 `22-TRADING-RESEARCH-METHOD.md`）。⇒ 覆盖 R114 中的 `AccountEntry`：`AccountEntry`/`account_entry_applied` **暂停填体**、22-10 原「统一账户入口」验收作废，22-10 修订为只做 `price_filter.check` 纯把关 RED→GREEN，账户/持仓字段来自 22-13 API 研究。sourcebar 完结先看 provider API（自带标识/校验、完全没有、自拼装三类；含同源生长高周期根），「统一判断方法」是错误问题（原决策 C 撤题），**系统时钟比较仅最后办法**（不作 poll 驱动）⇒ 任务 **22-14** 修 `sourcebar_gate` 与 `closed` 0 读者缺口（方法 `22-SOURCEBAR-CLOSED-METHOD.md`，建议 22-08 后做）。待裁决文档「需要你决定」现 **0 项**。
- 一个 commit 一件事；FF push 可以，force/rewrite 必须问；**永不 `rm -rf build`**。
- 工具链：`export PATH="/opt/homebrew/bin:$PATH"`。**sed 不可信**（toybox）⇒ 用编辑工具精确替换 / `ed` / `awk`，**不按行号盲改**；**禁 Python**。
- 改完必须**逐个复核**（批量改测试数据尤其要——语义在数据里）。

## 状态（分支 some-list-to-dict；**176 passed · 六门禁过 · WAE 基线 9 · 三机制绿**）
> **⚠ 新会话开工入口（2026-12-29 晚定）**：
> ① 读 **`docs/HANDOVER-2026-12-29-top-down.md`**（会话总结 + 已完成清单 + 新会话开场指令）；
> ② 读 **`.planning/phases/22-top-down-rebuild/22-00-MASTER-PLAN.md`**（**当前唯一总纲**：GDLTDD 并存改造法 §4 +
> **逐模块处置表** §5 + owner 7 处 `<**human:>` 批注台账 §6 + 任务卡 22-01～22-12 §7）。
> ⇒ **当前主线 = Phase 22 自上而下骨架重建与现有实现处置**（owner：前序局部实现先行是因整体布局没做好；
> 现有实现暂时保留，先清明显错误，再自上而下 skeleton → unit test → 自上而下实现，最后按处置表处置旧实现）。
> ⇒ **21-09-1 / 21-09-2 已 DONE**：R110 三处查表清零（`desk_ingest` · `sma` · `leaves`；RED `77ff0a5` → GREEN `73ffb3d`）；
> 占位空壳 `src/glibe/account.gleam` 与 `src/plushie_view`/`src/plushie_update` 空目录已移 `deprecated/2026-12-29-placeholder-cleanup/`；
> 待裁决文档「需要你决定」现 **0 项**（C 已由 R115.2 撤题、E1 已由 R114 自裁）；`src/` 内 7 处 owner 批注**全部保留**（其中 `timeframe.gleam:277` gate 批注闭环 = 任务 22-14）。
> ⇒ **下一任务 = 22-01**（内层禁 import provider 的守门机制 + 变异测试验红）→ 22-02（Signal 四态 `Buy/Hold/Sell/Watch` 与价格把关原话核查）。
> ⇒ **batch 21-08-2 DONE**（IB 合成）：**一个** `accumulate(growing_ib_sourcebar,
> arriving_ib_sourcebar, target_interval)`（九个 `five_second_to_*` 全删 · 八参数函数类型删 ·
> 变体选择收进 `first_ib_sourcebar` / `merged_ib_sourcebar`）+ **修一个真缺陷**
> （`sourcebar_closed(IntervalOneMinute, _)`：`True` ⇒ `seconds % 60 == 0`）。
> ⇒ **batch 21-08-3 DONE**（binance）：**删掉 `build_binance_kline`**（R107 拆骨：12 个裸参数）——
> 解码处按 interval 取**构造子**（Gleam 构造子是一等值）⇒ **12 个字段名只写一遍**；
> 新增 `decode_picks_the_variant_of_the_interval_test`（九个周期的变体映射，变异测试验过有牙齿）。
> ⇒ **batch 21-08-4 DONE**（注释引用正确性）：8 处 —— `databar.gleam:161`（`sma_stream`⇒`sma.sma(..)`）·
> `kdj.gleam:48-53` + `test/kdj_step_test.gleam:3-7`（八层结构⇒正面陈述）· `bollinger.gleam:18-25`
> （WHAT CAME BEFORE⇒保留 owner 逐字+正面陈述）· `kline.gleam:251/377/552` + `ib/sourcebar.gleam:370`
> （混引 `R23/R37`⇒`R13`）。⚠ **G3-3 是误判**（引的是 **glib 的** `sourcebar_export.accumulate`，
> 真实存在）⇒ 扫描失效引用**必须先分清"引的是谁"**。
> ⇒ **batch 21-08-5 DONE**（已删符号的残留 + 新机制）：**改 20 处**
> （`Timeframe.next_idx` 群 12 · `cma_value` 群 6 · 其余历史叙述）；
> **idx 的真身 = `archived_databar.idx + 1`**（`timeframe.gleam:325-328`），
> `desk_ingest.feed(..)` **不碰 idx** ⇒ `api/sourcebar.gleam:292-296` 原是**双重撒谎**。
> ⇒ **新机制**：`scripts/check-dead-symbols.sh` + `docs/DELETED-SYMBOLS.txt`
> （只扫 src/ test/；docs/ 是历史档案，允许记被删符号）⇒ 变异测试验过**会红到 file:line**。
> ⇒ **新判词 R109：机制必须先证明它会红**（变异测试是入场券）。
> ⇒ **下一批 = 21-08-6**（docs/ 活动文档的覆盖 · 21-08-8 check-doc-refs.sh · KDJ 4 元 tuple）。
> ⚠ **沙箱坑**：**每个进程启动约 0.2 秒** ⇒ 检查脚本必须**一次扫完**（合并正则 + `--exclude`），
> 不能"每符号 × 每文件各跑一次 grep"（600 次 = 2 分半 ⇒ 1 次 = 0.6 秒）。
> ⚠ **bash 3.2 坑**：`${!arr[@]+…}` **不合法**（`!arr[@]` 不是变量名 ⇒ 展开恒为空 ⇒ allow 规则从未执行）；
> `while read < <(…)` 在**子 shell** 里跑 ⇒ **计数会丢** ⇒ 命中了也报"干净"；空数组 + `set -u`
> ⇒ 用 `${arr[@]+"${arr[@]}"}`。
> ⚠ **R23/R37 的正确判据**：这两条讲**身份**（"身份在持有者 Dict key"）；**"周期由变体承载"是 R13**
> ⇒ 凡说"身份/key"的用法保留，凡说"周期是变体"的改正。
> ⚠ **WAE 基线 9 条 = 4 todo + 5 unused argument**（ib/sourcebar.gleam:804/805/814/872/873），
> **不是**"4+4+1"（Plan §2.4 的分解曾写错，已在 issue §8.2-P2 改正）。
> ⚠ **WAE 计数陷阱**：`grep -cE "^(error|warning):"` 会把汇总行 `error: 9 warnings generated.`
> 一起数进去 ⇒ **10**；精确判据用 `grep -cE "^warning:"` ⇒ **9**。
> ⚠ **zsh 坑**：参数展开**不分词**（`for f in $VAR` 不分，只有 `$(...)` 分）；
> **`path` 是特殊变量**（绑 `PATH`）⇒ 循环里赋值会清空 PATH。
> ⚠ **F11**：批量替换的**结束标记必须先验**（awk splice 的 `skip` 没关 ⇒ 尾部 111 行被删）。
> ⚠ **R23/R37 误用**：这两条讲"身份在持有者 Dict key"；**"变体承载周期"该引 R13（闭集才是类型）**
> ⇒ 全仓有 4 处混引（kline.gleam ×3 · ib/sourcebar.gleam ×1）待扫除。
> ⚠ **owner 逐字**：*"records 不整个拿来用，去拆分掉，才会导致这一堆狗屎"* ·
> *"type 是最小单元……不要把你爸爸拆成解剖台上的一堆肉，然后再去拼装"* ·
> *"参数设计应该使用完整 type records，不应该拆成数字，如果为了抽象出一种方法而搞数字游戏，
> 那不如不要抽象"* · *"glib 是怎么做的？"*
> ⇒ 上面逐字的原始出处：`docs/ISSUE-2026-12-15-metric-layer-detour.md` §11-13 ·
> `docs/HANDOVER-2026-12-24-metric-layer.md` §4。
> ⇒ **batch 3 DONE**：`bollinger.band(working, archived, dict, settings) -> DataBar`。
> ⇒ **batch 4 DONE**：`sma.sma_series(working, archived, dict, settings, series)` +
> `sma.sma(working, archived, dict, window, raw_of, mean_of, set_mean)`（**抽象留着，
> 数字游戏删掉**；两个使用者 = 五条 series + KDJ 的 M）。
> ⇒ **还剩**：**batch 5 IO 层**（`build_binance_kline` 摊平 BinanceKline 12 字段 ·
> `ib/sourcebar.accumulate` 摊平 IbSourceBar 8 字段成函数类型 + 九个 `five_second_to_*`）
> · **batch 6**（`kdj` 的 4 元数字 tuple）· batch 7 命名收尾 · 21-04 Signal 四态 · 21-07 fixture dict 版。
> **glib 的样板在 `sma`/`kdj`（一个函数收 bar 返 bar），不在 `bollinger`（它是三段）** ⇒
> **"照 glib"指的是数据形状，不是函数个数。**
> **机制（R107）**：`scripts/check-split-types.sh` + `docs/SPLIT-TYPE-ALLOWED.txt`（38 个已登记）。
- **已落地**：Phase 10 list→dict · 20-01 交接（R95）· 21-01 `DataBar.rsv` · 21-02 指标接 `archived_databar`（`dict.size` 清零）· 21-03 退役 sma 旧链 · 21-05 删 `next_idx` · **21-06 batch 1 Leaf**（删 `cma_value`）· **21-06 batch 2 KDJ**（**8 层→5 个函数**；删 `kdj_value`/`kdj_stream_with`/`previous_kdj`）· **R103 删 `indicator_state`**（13 槽无名 tuple）· **D1 RSV 守卫改 `float.divide` 的 `Result`** · 命名整改 · 管道只有一根 bar · 注释函数引用 232+91 处补 `(..)`（**缩进的 `///` 是第二次才补上的**）· **N1–N7 与 glib 逻辑全核完（六项一致）**。
- **病根（owner 2026-12-24 判词）**：*"主要问题是因为**参数设计错误**，导致 type 拆了装装了拆反复做无用功"* ⇒ **参数把完整 type 打散成裸数字**是所有混乱的根源。
  ⭐ **glib 从来没有数字游戏**（`glib/src/glib/bollinger.gleam:51/69` 有 `Band` + `SigmaState` 两个 record，`sigma_add` 收 record）⇒ **是 glibe 2026-12-09「纯函数只收值」那一步抄错的** ⇒ **目标形态抄 glib 即可，不发明**。
- **Issue 报告**：`docs/ISSUE-2026-12-15-metric-layer-detour.md`（§8 垃圾清单 + §9 `IndicatorState` + **§10 病根与批次 3/4 规格**）· `docs/ISSUE-2026-12-16-logic-parity-glib-vs-glibe.md`（N1–N7 结论）· `docs/HANDOVER-2026-12-24-metric-layer.md`（**交接班**）。
- **待做**：**batch 4 SMA**（**A4+A5**，issue §12.2）—— `sma.sma_value` 5 裸数字 + 上游五个
  `calc_sma_*`（把 bar 拆成 3 个数字）⇒ 照 glib `sma`（一个 `sma_stream(working, archived,
  dict, window, raw_of, mean_of, set_mean) -> DataBar`）；**batch 5 IO 层**（**A1+A2+A3**：
  `binance/history.gleam:build_binance_kline` 摊平 BinanceKline 12 字段 ·
  `ib/sourcebar.gleam:accumulate` 摊平 IbSourceBar 8 字段成函数类型 + 九个 `five_second_to_*`）
  · **batch 6**（**B1** KDJ 的 4 元数字 tuple）· batch 7 命名收尾 · 21-04 Signal 四态 · 21-07 fixture dict 版。
  **G4 仍欠**：手算基准 10/15/25 丢了（`test/glibe/sma_step_test.gleam` 是空文件）⇒ batch 4 重建。
  **要删的旧测试（约 334 行）**：`test/glibe/pure_functions_take_values_test.gleam`（**前提就是把病当规格**）· `test/sma_stream_test.gleam` · `test/bollinger_stream_test.gleam`。
- **待 owner 一句话**：**D-1** `SigmaState`/`Band` 命名 · **D-2** `sma_stream` 三参数命名 · **D-3** `SmaSeries`→`MovingAverage` · **D-4** `leaf_depth` 数值形态（份额 vs 差值）· 决策 **C** closed 判定 · **D** provider 侧小周期合成归属。
- **欠账（应用层缺失，§8.7）**：`leaf_depth` · `branch.lower_case_type_name` · `branch.enter_exit_move` · `branch.start_end_move` · `DataBar.signal`。
- **R92 实现从未落地** ⇒ 树里**没有**过程状态 dict；重做按 R103。
- **⚠ owner 自己的改动不要提交**：`gleam.toml`（加了 `gsh`）· `manifest.toml` · `docs/AI-GLEAM-BEAM-WORKFLOW.md` · `.vscode/`。
- **R120.2（22-18 已闭环，2027-01-02）**：根 `Desk` 在 `src/glibe.gleam` `main` 局部 `desk_loop` 持有合并；纯合并 `merge_timeframe(desk, TimeframeSlotUpdate) -> Result(Desk, MergeError)`（2 参数）只做 spine `put_*`；旧 `desk_ingest` 模块已退役删除，`ingest_sourcebar` 在 `DELETED-SYMBOLS.txt` 禁复活。基线 229 tests / WAE 11 / R107 22 / G2 34 / allowlist 35（3 个入口函数待 L6 worker 泵接线后退出 G2）。详见 `22-18-SUMMARY.md`。
