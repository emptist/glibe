# 待裁决事项 — glibe

> **只看「需要你决定」这一节。** 下面 `# REFERENCE` 起全部是已裁定结论、实测数字
> 和背景指针，不需要看，也不影响做决定。
>
> 本文件是临时的、单向的：裁决后整条删除，结论写进 `docs/RULINGS.md` 等稳定
> 文档；**其他文档一律不引用本文件**（它会被清空替换，反向引用只会留下悬空
> 链接）。引用一律写「文件全路径 + 条目名」，不用裸编号（"Q" 加数字那种既像
> Question N 又不是的写法）。
>
> **owner 2026-11-15 08:27 逐字：*"你不可再使用这种提问方式，有决策问题
> 写入 单独文档，我会去看。"*** ⇒ 本文件是决策问题的唯一落点；不在对话里
> 弹选择卡片、不催答复、选项不预设推荐。全文见 `docs/RULINGS.md`
> 「2026-11-15 08:27」。
>
> 最后更新：2026-12-30（决策区当前 **9 项**：Checkpoint B 骨架确认 7 项 · 决策 C `closed` 判定 · 决策 E1 `SmaSeries` 改名。
> 按 **R113**（owner 2026-12-30 03:44 原话）：待裁决事项只写在本文件，不在对话中提及，选项平列不预设推荐。
> **S1 / S2 已由 owner 2026-12-29 22:17 / 22:27 裁决关闭 ⇒ 见 R112 及补正**。）

---

## 需要你决定（只看这一节）

> **当前 9 项** —— **Checkpoint B（CB-1～CB-7）7 项** · **决策 E1** · **决策 C**。
> 全部选项平列；各方案利弊的技术证据在括号内如实附上（属 AI 分析，供参考，不构成预设结论）。
> 背景契约全文：`.planning/phases/22-top-down-rebuild/22-05-TIMEFRAME-CONTRACT.md`（Phase 22 停在 Checkpoint B 审骨架阶段，owner 审完前不写新 body）。

### Checkpoint B — 骨架设计确认（CB-1～CB-7，合并 22-04 与 22-05 契约）

**CB-1 `interval.all()` 与 settings 表存废**（背景：目前 settings 放在 `Dict(Interval, …)` 表里，`all()` 的 4 处 `src/` 调用全部用于构造 Dict 表与校验「表不缺 key」；`config.per_interval` 返回 `#(SmaSeries, Int)` tuple，违反 R103，两种方案都删它）：
- **甲**：保留 `Dict(Interval, …)` 用户 settings 表与 `interval.all()`，只把 `per_interval` tuple 拆成两个各自独立的函数。
- **乙**：用两个穷尽 `case` 函数（`default_sma_for_bbm`、`default_branch_exit_leaf_size`）取代 `Dict` 表与运行时 `validate`，删掉 `interval.all()` 的生产调用与 `Settings` 校验族（依据：config 本来就是 Gleam 源码字面值，漏周期可由编译器穷尽 `case` 直接报错，无需运行时 `validate`）。

**CB-2 `DataBar` 上存策略动作的字段名**（背景：R112 已定 type 名为 `Action`；现字段为 `DataBar.signal: Signal`）：
- **甲**：字段改名为 `action`（类型 `Action`），与 R112「action 属 analysis phase、signal 属 trading phase」及 R102「字段名是法律」一致。
- **乙**：保留字段名 `signal`，只把字段类型改为 `Action`。

**CB-3 last action 的存放位置**（背景：R112 S2 原话是条件句「if you need to look up dict to find the last action then add a field to timeframe to avoid it」；实测外管顺序为 `databar_processing（含策略步）` 在前、`working_databar_archived` 在后，故策略步执行时 `Timeframe.archived_databar` 已是上一根已归档 bar）：
- **甲**：不加 `Timeframe` 新字段，策略步直接读 `Timeframe.archived_databar.action`（AI 实测 O(1) 字段直读、无需查 dict，故 S2 条件句未触发；R93 给 `archived_databar` 的原话也含「策略分析」）。
- **乙**：仍在 `Timeframe` 上新增专门的 last action 字段并在每次策略步同步更新。

**CB-4 KDJ 极值中间状态的 record 名**（背景：取代 `fold_window` / `fold_extrema` / `batch_window` 的 `#(Float, Int, Float, Int)` 四元 tuple；字段为 `kdj_h` / `kdj_h_idx` / `kdj_l` / `kdj_l_idx`）：
- **甲**：命名 `KdjExtrema`（直接说清装的是 KDJ 窗口极值）。
- **乙**：命名 `KdjHelper`（按 R103 `OriginalTypeNameHelper` 公式套 `Kdj` 得到）。

**CB-5 死配置字段 `kdj_d_period` 是否从 `IndicatorSettings` 删除**（背景：`src/` 计算中零读取——`kdj.gleam:110` 注释记录 K 与 D 用同一 alpha，故它已从新 `KdjSettings` 切片排除；删整个 config 字段会同步改动 `config_test.gleam:36` 与测试 fixture）：
- **甲**：从 `IndicatorSettings` 一并删除 `kdj_d_period`，同步改两处测试 fixture/断言。
- **乙**：保留 `IndicatorSettings.kdj_d_period` 字段不动（仅不进 `KdjSettings` 切片）。

**CB-6 交易部门账户余额/持仓字段与手动数量比例规则**（背景：`BinanceAccount` / `IBAccount` 目前是 0 字段空 record；owner 既有原话 `glib/docs/RULINGS.md:2718`「现价购买 spy 半仓，系统会自行计算」要算数量必须有账户余额/持仓字段和比例来源）：
- 待 owner 给定两项内容：
  1. 账户 record 上要加哪些余额/持仓字段（各 provider 自己的 account record，按 R85）；
  2. 手动下单比例用什么类型/参数表达（例如 `Float` 比例值，或闭集比例类型）。
- （执行安排说明，不需裁决：在字段给出前，22-10 可先完成纯价格过滤 `price_filter.check` 的 RED→GREEN；`Buy`/`Sell` 改账户持仓的 body 待字段定了再填，不编数字假绿。）

**CB-7 22-04/22-05 新引入的非 owner 英文逐字命名与 `desk_ingest` 模块归属**（AI 已标注为非 owner 逐字、按中文规则命名，R47 读者/写者已写在 `////`/`///`）：
- 命名清单：`AccountEntry`、`PriceCheckRequest` / `PriceCheckResult`、`ingest_sourcebar` / `IngestRequest` / `IngestError`。
- `desk_ingest` 归属两案：
  - **甲（薄路由）**：保留独立 `desk_ingest` 模块，提供 `ingest_sourcebar`（gate 在 holder 诞生前，AI 认为并入 `desk` 违反 R50「一个模块只做自己那层归属的事」）。
  - **乙（并入 desk）**：把 `ingest_sourcebar` 路由并入 `src/glibe/desk.gleam`，`desk_ingest` 模块在 22-08 处置时退役。

---

> 以下 **决策 E1**、**决策 C** 为此前已在册的待决项。

### 已裁定存档（不在待决计数内）— S1 / S2（2026-12-29 22:17 + 22:27 补正，全文 R112）
- **S1**：type 名 = **`Action`**（不是 `Signal`）。owner 逐字理由：*"signal属于 trading phase, this is analysis phase, action is telling what action will the strategy will take"*。四态构造子 = `Buy / Hold / Sell / Watch`（裸构造子，无 `Signal` 前缀）。
- **S2（以 22:27 补正为准）**：上一根 action ∈ {`Buy`, `Hold`} ⇒ `Hold`；否则（`Sell`/`Watch`）⇒ `Watch`；第一根 = `Watch`。R112 正文另记有「如需查 dict 则加 Timeframe 字段」的条件句，是否加字段见上方 CB-3。

---

### 决策 E — ✅ 归属已定，只剩 E1 **类型名改不改**（2026-12-29 按代码实况重写）

**已定、不需再答**（owner 2026-12-12 逐字：*"你不要试图减少移动平均线。"*）：
五个构造子一个不少；`sma_of` / `set_sma_of` / `size_of` / `sma_value` **早已删除**；
BB 中轨选哪条线已在 `bollinger.gleam:93-105` 内联 `case settings.sma_for_bbm`（E2 归属已落）。

**E1 唯一待问**：`config.gleam:61` 的 type 名 `SmaSeries`（五个构造子 `SmaTiny` … `SmaHuge`）
是否改名？owner 曾授权改（嫌 `sma` 缩写看不出意图），候选：
- **方案甲（owner 当时的季节式命名）**：`MovingAverage`，构造子 `Tiny`/`Small`/`Medium`/`Large`/`Huge`；
- **方案乙**：**保持 `SmaSeries` 不改**（它与 `DataBar` 的五个 `sma_*` 字段同名前缀，全仓一致）。

⇒ **owner 回一个字母（甲 / 乙）即可**，改完顺带清掉 `config.per_interval` 的 `#(SmaSeries, Int)` 类型标注名。

---

### 决策 C — closed 判定：provider 交付 `closed`，还是用时钟？

| | 形态 | owner 依据 |
|---|---|---|
| **glib（冻结）** | `timestamp.compare(clock.now(), sourcebar.period_end(sourcebar))` —— **用时钟**判这根 bar 走完没有；独立的 `glib/clock.gleam` | glib `timeframe.gleam:260-261`（owner 认可的实现）；R33 之外的既成设计 |
| **glibe（当前）** | 靠 provider 交付的 `closed: Option(Bool)` —— Binance 全 `Some(True)`、IB 全 `None`（"该数据源不告知"） | owner 2026-11-30 逐字：*"标准SourceBar 仅需一个 closed: option(Boolean) field, 即可提取数据源这类信息"* |

**我为什么分析不明白**：**两条 owner 裁决在这里有张力** ——
`closed` 字段是 owner 亲自定的（2026-11-30），而**"LIVE 是纯 Desk→Desk、无 actor /
clock / poll"（R33，2026-12-03）** 则排除了在系统里读时钟。glib 用时钟却不违反 R33，
因为 glib 的时钟是**边界判定**（这根 bar 走完没有），不是**驱动源**（不是轮询）。
**这个区别是我推的，不是 owner 说的** —— 所以我不自己拍。

### 已撤销（2026-12-09）— 我登记的「决策 A：细周期合成的派发归 instrument 还是留 provider」

owner 当场作答，登记它是我把该自己读懂的事包装成了提问。owner 逐字：*"growing_sourcebar
为什么需要？因为有些数据源，会需要他。例如某数据源，以1hour data为例，他会每隔几秒钟
给你一个1hour bar注意，他每次给你的都不同，为什么，因为没结束，这时候，**不是小周期
合成大周期问题，他已经是1hour bar，可是没有完成**"* ⇒ 该字段承载的是「同一周期、未闭合、
正在生长的那根 bar」。完整分析见 `docs/RULINGS.md` R93 §2.3.1。

---

### 已撤销（2026-11-30）— 原「决策 1：IB 合成入口」（我制造的三选一，owner 逐字否定）

``` 
  <**human 你的问题完全不存在事实。
  你需要解决一下几个问题：
  
  1. 所有**数据源自定义sourcebar**列表，看看其中的变体，是否已经有对应的标准SourceBar变体，比如ib的5秒钟 IbSourceBarFiveSecond 有对应的标准变体吗？这一步先完成补缺查错，首先计划，然后gdltdd执行。
  
  2. 每一个数据源模块有没有定义完整的从数据源自定义到标准类型的**转化函数**？你在这里开始胡思乱想混淆视听了，你把**转化**，篡改成**“合成”**，篡改用词，混淆视听，然后开始瞎编，这是你一贯的做法。转化是合成的意思吗？转化是当下状态下，立刻把各种规格的甘草药材，经过处理，变成标准饮片，饮片不是中成药，她还是药材，还是要经过加工才能变成吃到患者肚子里的汤药丸药各种药。这里标准化关timeframe.sourcebar_gate 内部过程什么事？这里只有两方面设计如何匹配问题，你没有详细研究每一个数据源的自定义类型，跟我谈什么？最终你的标准类型如何设计，取决于你拿到的数据源自定义类型都有哪些要素，最终你的甘草饮片里面有什么成分，要看你收来的各地各家甘草药材里面有什么成分，你有办法不要你爸你妈就生下你？
  
  3. 只有标准SourceBar的变体可以进入instrument和timeframe等内部部门，只有标准饮片可以进入医院药房以及药店柜台卖给患者，未经炮制和处理等一堆乱草药材给患者患者怎么处理？谁来做这事？谁从要弄手里收药材上来然后做成饮片卖给医院和药店的，谁就做这事情，那叫医药公司或药材公司，比如南京医药。在glibe里面，什么模块从外部数据源获得数据，谁就做这件事，数据源公司肯定不会帮你做，他不知道你glibe定义的标准sourcebar什么模样，只有glibe里面对接数据源的模块做标准化转换转化。

  剩下你写的那些全是胡说八道。
  
  你为什么会有这个问题呢？很大一部分原因是，到这一步，你没东西可以照抄。glib和其他前驱这一部分都没有做完美，需要你脚踏实地去逐个研究数据源的自定义结构究竟是什么，哪些信息是必须要提取的，这就需要转化成标准类型定义中的一部分。也就是说SourceBar类型你目前看到的定义，未必合适未必完整。要看你的本事了。设计思路出来后，计划和代码中的文档写好之后，停止，让我看。

  为了节省我自己时间和金钱，我给你一个提示，各门各派的类型再千变万化，基本要素一致，不同的部分，是用来区别当前这个sourcebar是否已经走完的，比如说1hour 的sourcebar是否完成，要有办法区别，因此标准SourceBar 仅需一个 closed: option(Boolean) field, 即可提取数据源这类信息。并不是所有的数据源都有明确的特别字段来判别，对于没有特别字段的，当然这个option就是没有啦。拿到这样的标准SourceBar，如何处理，就是后续 instrument 的事情了。例如非常明确，ib只有5秒钟realtime 数据给你的话，他的模块把标准化的5秒数据给你 instrument 了，看你 instrument 如何组织安排工作，去把标准的小sourcebar合成标准的大sourcebar了。

  虽然将来可能有各路来源，但是目前我们最主要是依赖 binance 数据，所以要真正理解他的自定义结构，不要丢失有用信息，即便暂时没有用到，也不要丢失，要保留。比如他的交易记录信息，要研究到底是指什么，在我整体设计中，有没有用。比如我就说过交易信号，order id，成交报告 id，都应该存入 databar，那么这里面有没有关联？你设想一下真实账户真实交易过程，你从binance获得的数据，其中相关信息，对glibe是不是非常重要？ 
  **>
```

**撤销记录（2026-11-30，owner 当面纠正，当日第三次同类错误）**：上面这段批注是我
2026-11-29 写下的所谓「决策 1 — 三条路线请你裁决」。**整条撤销**——owner 2026-11-30
逐字第一句：*"你的问题完全不存在事实。"* 错在我把 owner 的「**转化**」篡改成「**合成**」，
拿一个我自造的冲突冒充待裁决分叉，把本该我自己逐模块调研的活推给 owner。与下方
2026-11-23 两次撤销是同一类错误：把自己该做的工作包装成 owner 决策。

**owner 给的是行动指令，不是选择题**。逐字要求（上方批注块，原文不动）：

1. 列出**所有数据源自定义 sourcebar** 的变体，逐个查是否已有对应的标准 `SourceBar`
   变体（例：`IbSourceBarFiveSecond` 有对应的标准变体吗？）——先补缺查错，先计划，
   再 GDLTDD 执行。
2. 查每个数据源模块有没有定义完整的「数据源自定义类型 → 标准类型」的**转化函数**。
   owner 明确：「转化」≠「合成」——转化是把刚收到的各规格药材**立刻**炮制成标准饮片，
   与 `timeframe.sourcebar_gate` 内部过程无关，只是两侧设计如何匹配。标准类型怎么设计
   取决于拿到的自定义类型有哪些要素。
3. 只有标准 `SourceBar` 变体可以进入 `instrument` / `timeframe` 等内部部门；谁从数据源
   拿到数据谁做标准化转化（`glibe` 里就是数据源对接模块）。

owner 的设计提示（逐字）：标准 `SourceBar` 基本要素一致，差异只在「当前这个 sourcebar
是否走完」——加一个 `closed: option(Boolean)` 字段即可提取；没有明确判别字段的数据源
该 `option` 就是 `None`。拿到标准 `SourceBar` 后如何处理是 `instrument` 的事：IB 只给 5 秒
realtime，其模块把标准化后的 5 秒数据交给 instrument，由 instrument 组织把小的标准
`SourceBar` 合成大的。binance 是主依赖，其交易字段（order id / 成交报告 id / 交易信号）
要研究是否该进 `DataBar`，不要丢信息。

**owner 收尾指令**：*"设计思路出来后，计划和代码中的文档写好之后，停止，让我看。"*
⇒ 本轮先出设计思路 + 计划 + 文档，**停在 owner 看过之前，不进入第四步 list→dict、不改实现代码**。

**撤销记录（2026-11-23，owner 当面纠正，同日第二次）**：我一度把「domain R.5 未完成
步骤阻塞 03-01 发布点测试」登为决策 1，列了三个"可选方向"要 owner 选。**整条撤回**——
这不是需要裁决的事，是我把顺序搞反了：

- 路线图 `ROADMAP.md` 写明 Phase 03 依赖 Phase 02；Phase 02 的
  `leaves`/`branches`/`strategy` + 三个 branch helper 本就是"待填 body 的按序工作"，
  不是"需要 owner 指方向"的缺口。
- `.planning/phases/02-domain-stream/02-01-PLAN.md` Task 3 与 `02-02-PLAN.md` Task 3
  已授权：按冻结 glib 补规则、必要时把 growing branch 的签名改成 `Option`（"这是类型
  修复，不是新机制"），直接改并更新真实调用方。owner 2026-11-23 逐字：*"这些东西不需要
  我确认，你需要的是为这些东西的质量和准确性负责"*。
- owner 当面纠正的顺序问题：*"你 model 都没做完，你去做什么 View？"* —— 先补完
  `databar_processing` 四步（model），再谈 app/view；我却在 model 未完成时先做了 View 计划
  和骨架，再把由此产生的阻塞包装成决策推给 owner。方向与责任都错，撤回。

**正确做法（正在执行，不需要裁决）**：按 02-01/02-02 计划用 GDLTDD 补完六个 todo
（timeframe 的 leaves/branches/strategy + branch 的 branch_size/branch_stat/branch_exit_leaf_size），
RED→GREEN，然后才回到 03-01。决策区保持 0。历史 R.5 文字（本文件 REFERENCE 段）如实保留，
但其中"属架构决策、保留 todo 不擅自改签名"的措辞已被本条与两份 PLAN Task 3 更正为
"按序实现工作，签名按 Option 修"。

> **2026-11-23 更名注**：上段清单里的 `branch_stat` 是当时的写法，现名
> **`start_end_move`**；同轮 `recognised_move` → **`enter_exit_move`**（owner 当面裁定
> 「命名不当」，R51）。三个函数都保留，理由见 R51。

**同日第一次撤销**（carrier / widget-set）见下方；两次都是同一类错误：把自己该做的
实现工作当成 owner 决策。

**撤销记录（2026-11-23，owner 当面纠正）**：我一度把「app 层与 widget 层如何交换要渲染的
chart + bar」登记为决策 1，声称两处 carrier 缺口（Msg 无 identity keys、app.update 够不到
widget state）堵死 `runtime.update` / `view(desk)`，要 owner 裁定。**这是错的，整条撤回**——
不是新问题，是我没读本已有设计就凭自己发明的架构造出来的缺口。owner 原话：
*"你提了一大段貌似专业实则愚蠢的问题……你无视 plushie 的基本技术架构 view-model-update，
也无视我反复要求并追问你的，Desk model 下的多broker 多 instrument 多 timeframe 如何在
View层面在 App中同时运行的设计要求如何实现，你也完全无视本项目中多次记录下的我的直接
指导意见。"*

设计本已在库里，只需照做，无需裁决：
- **图表状态在 model 里，不在 runtime 持有的 widget state 里**。try_plushie 的实证
  （`try_plushie.gleam:97-123` `ChartModel` 持 `chart`；`:247-263` `ingest_bar` 在 `update`
  内 push；`:430-467` `chart_view(model)` 读它）就是标准 MVU。plushie 的 model 可以是任意
  Gleam 类型；把 chart 放进 app model 后 `update` 直接可写 —— 我说的"够不到 widget state"
  只在我自造的 composite-widget 方案里成立，而该方案 try_plushie 从未用过。
- **多 broker × 多 instrument × 多 timeframe 在 view 层同时运行** = 一个 stable-ID chart per
  (broker,symbol,interval)，身份在 key；这一设计早写在归档 `06-02-CHALLENGES.md` §G 和
  `src/glibe/app/dashboard.gleam` 的 `////`（"one stable-ID widget per triple"、
  "view consumes only SpecShape IR"）。glib `SYSTEM_MODEL.md:1457-1474` 的 subject-as-model
  与 `:1501-1504` 的 top-Desk-holds-brokers 是同一件事的 model 侧表述。
- **glibe 是一个 App，不是 N App**：`RULINGS.md:5408` 记官方 composition-patterns 逐字
  "All windows share the same model, update, and view"。§31.6 的"desk 独立成 App"属
  try_plushie 实验，其 type/业务流按 `RULINGS.md:5401` 不照抄。
- **一周目的「无 carrier」实测发现**（plushie 0.6.0 `Event` 无 `Custom`、update 签名只拿
  model、`SourceBarArrived` 是 placeholder）本身是正确的事实，但结论错：它证明的是"我那套
  widget-state 方案走不通"，不是"设计缺一个 carrier 要 owner 裁决"。事实保留在本文件
  `# REFERENCE` 与原 `03-01-SUMMARY.md`，不再当作待决项。

工作性质更正：`runtime.update` / `view(desk)` 的 body 是**按计划正常待填的实现工作**，不是
被架构缺口堵住、更不是待你指定方向。下一步 = 按 `03-01-PLAN` / `03-02-PLAN` 的 GDLTDD
RED→GREEN 填体；不需要新的 owner 裁定。

---

**历史 — 决策区曾为 0 项（2026-11-19 00:03）。最后一项（原「"拒绝 JS target"要不要一并收紧 `webclient/`?」）**
由 owner 2026-11-19 00:03 裁定撤出。owner 逐字："你如果采用 bar_stream_chart
就不在需要web front了是不是？这还需要裁决吗？" 结论：**不走 web front 路线**——
web front 出局是既有「拒绝 JS target / BEAM 专属」裁定（11-15 08:16）的推论，
不是新问题；自有 `bar_stream_chart` 图表层（11-18）+ plushie renderer（erlang
target）已把视觉这半闭合。精确因果链与诚实边界见 `docs/RULINGS.md`「2026-11-19 00:03」。

> **08:30 更新（执行，非新裁决）**：owner 08:30 逐字"webclient删除"——`webclient/` 已
> `git rm -r` 删除（00:03「出局」裁定的执行收尾）。上文"保留空壳、不专门删除"是 00:03
> 当时陈述，至此作废；R16–R18 历史裁定原文不动。见 `docs/RULINGS.md`「2026-11-19 08:30」。

**已裁定、整条撤出决策区的项（历史，结论均在 `docs/RULINGS.md`）**：

- plushie / `try_plushie` 选型（owner 2026-11-15 08:13）。
- 导出格式 ETF term（owner 2026-11-17 09:40）。
- `sourcebar_list` 合法 / `sourcebar_buffer` 非法（owner 2026-11-17 10:16）。
- web front 路线 + `webclient/` 收紧（owner 2026-11-19 00:03，本条）。

owner 逐字全文与查证链：`docs/RULINGS.md` 对应各日期节。决策区自 2026-11-19 00:03
起为 0 项；2026-11-23 一度误登的「决策 1」（carrier / widget-set）当日即被 owner 纠正
并整条撤销（见本文件顶部撤销记录），**当前仍为 0 项**。

---

### 上一轮（2026-11-09）已裁定，不再是待决项

2026-11-09 的四项全部由你裁定并已落地（`docs/RULINGS.md` R22–R25）：

| 上一轮的问题 | 你的裁定 | 落地 |
|---|---|---|
| `Symbol` 与 `Instrument` 是否同一东西 / 要不要 `InstrumentId` | **`Symbol` 永不是 `Instrument`**；名字不是实体。不统一、不设别名、不建中间层 | `src/glibe/api/symbol.gleam` 重写；`= Instrument =` 那句与 9 个从未被读的字段整句删除（R22） |
| `config.gleam` 两张复合字符串表按什么形状搬迁 / `TimeframeSettings` 是什么 | **彻底纠正，不绕圈子**。（11-12 11:46 更正：owner 逐字 *「TimeframeSettings 是AI搞出来的东西，我不知道是什么玩意」* —— 它不是参数块，是 AI 造的名字，见 **R46**） | 两张表、`"BTCUSDT_H1"`、两个 `list.find` 访问器、第二本 settings 字典全部删除；`Timeframe` 不再自带 `symbol` / `interval` / `market_type`；`AppConfig` 直接持有 `Desk`（R23）。**R46 追加**：`indicator_settings.gleam`、`Timeframe.settings`、`timeframe.new` 一并删除 |
| web 层框架（Mist / Wisp / Lustre） | **由我写 demo 对比测试决定**，不是 owner 裁决项 | R24；三个 demo 已跑完，结论与实测数字在 `docs/DESIGN.md`、`04-04-SUMMARY.md` |
| `TPlus1` / `TPlus2` 是否改名 | **保持原名**。行业公认术语不是线路码 | R25；R21 §3 的「等他一句话」关闭，不再追问 |

**不需要你决定（我按已定规则继续做）：**

- 三张目录表与 `Instrument` 的**关系**：按 R26 不定，不预先做一整套 identity 类型化，等真正有消费方时按需逐个加 type。已确认的只有 `Broker ▸ Instrument`。
- `interval.sourcebar_closed`（11-15 前旧名 `bucket_ends`）的
  `date: String` → `gleam_time.Timestamp`、5 个 `*_from_string` + `panic`
  的 codec、日/周/月恒 `True` 的旧行为：这些是**已作废的历史债务**，
  不是当前待办。`Timestamp` 已在 doc-tdd 骨架落地（R27 / R29），
  `sourcebar_closed` 的函数体仍是 `todo`，按 R19 / R48 逐条填。
  命名逐字与判据见 `docs/RULINGS.md` 2026-11-15 执行注记。
- 真实数据下 SVG / JS 图表能力对比试验：**推迟**到 databar processing 其余部分做完（你 2026-11-07 定的时机）。
- 各数据源的实时到达接入（推送 / 订阅 / 主动获取，各家用自己的方式）、
  退役 `data_generator.ex` / `no_minute_trading.sh`：工作，不是裁决；
  历史批次是同一条流的前段，不是重放（R38）。**不是「让系统活起来」的
  运行时**（R33：系统本来就活，无数据则睡觉等待），也不需要 actor /
  调度框架。`monitor.gleam` 那层 type 的处置由
  owner 定。
- ibOptions 的 settings 清单**不是待办清单**：按 R26 / R32，某个设置
  只有在出现真实消费方时才按倒推隶属加一个 field，不预先批量发明
  一整套 type，也不搬 Python / pandas 形状（R34）。
- `Market` 是否该在 `Broker` 之上持有它：**已否决**（两个方向都不隶属），
  `Desk ▸ Broker` 无断层。其余 `Asset` / `Exchange` / `Market` 关系按
  R26 等真实消费方，不预先加 type（R36）。
- 已裁定、不要再看：JS 图表库 + 生成 `.mjs` 优先（R17）、小范围手写 JS（R16）、Phoenix 去留与 `webclient/`（R18）、`Desk` 而非 `Deck`（R20）、`Interval` 九值 + 全名构造子（R21）、SVG 自绘不再是默认路线、WASM 不采用。

---

# REFERENCE（不用看）

以下全部是**已裁定结论、实测数字和背景指针**，不含任何待裁决项。需要细节按
全路径去稳定文档查，本文件不再重复搬运长文。

## R.1 已裁定索引

| 事项 | 结论 | 原文位置 |
|---|---|---|
| 两个先驱 / 多 broker 层 | **完全两码事**（owner 11:10 定稿）。唯一共同点只是数量上**都只有一个 broker**。**seib = CoffeeScript、owner 的系统设计**：没有 Python/pandas 局限、不存在「连类型都搞不清楚」，结构是对的，只缺「多个经纪商数据提供者」这一层，**没有 settings 问题**；此前把它读成「也是 python、只不过没受限制」是错的。**ibOptions = 为了迁就语言凑合的**（Python + pandas），**五脏俱全但都不对劲**，结构性关系写不成 type 才被迫压进 settings，只作需求清单；那些设置在 glibe 是 type 或 field，不批量预造、不预设关系 | `docs/RULINGS.md` R34（含 10:26 / 10:29 / 11:10 更正） |
| SwiftUI View / 简单验证码 | 相似**只在 View 的定义与实现**；view 会更新 = R33 系统本来就活；并发遇到再查官网 + 做几个 demo 对比 = TDD；**简单是正确的验证码**，复杂则 type / 函数 / 模块定义有错 | `docs/RULINGS.md` R35 |
| 层次关系与断层 | 核对 owner 记忆的 type 系统：链完整无缺少；**Market 与 Broker 双向都不隶属 → 否决**，`Desk ▸ Broker` 无断层；Asset / Exchange / Market 按 R26 开放、Account 已有、Symbol / Interval 是 key；不新增 type / field / 关系 | `docs/RULINGS.md` R36 |
| 主干判据 / 身份在 key | 构成主干某一层的 type 要有**上下两个隶属关系**；其他 type **依附但不隶属**（不插层）或谁也不依附 → 放 `Desk`；身份在持有者的 Dict key，不在被持有者身上（*"你的左手不知道他是左还是右"*），`interval` / `brokerId` 都不是 field | `docs/RULINGS.md` R37 |
| 制作流程与 04-10 的如实定位 | 「概念 → type definition → unit test → implementation」**就是一个 module 文件的制作流程**：先写描述 → 空架子（没有实际东西）→ test（**设计目标在此**）→ 逐步实现；逐字全文 `docs/RULINGS.md` 文末同名段。**owner 11:05：04-10 没有照此走** —— 代码先有、文档与测试后补，是反向补课（"倒过来整…补充test充门面"），不得包装成流程示例。实际动作：判据写进 `////` / `///` → 不新增 type → `test/level_judgement_test.gleam`（RED 68/2）→ 填 `desk.timeframe_under` 纯读取（GREEN 70/0）；`package-interface.json` 已核对。今后新建 module 必须从描述开始。**owner 11:11：`docs/` 下大量文档是「差生补课笔记」，不是权威；流程做对，很多文档不需要；本轮不新建文档，概念进 `////` / `///`、test 定目标、实现最后**。不是待裁决项，边界不变 | `.planning/phases/04-domain-cleanup/04-10-PLAN.md`、`04-10-SUMMARY.md`、`docs/RULINGS.md` 文末执行注记 |
| 名字与实体 | `Symbol` 是名字（key），`Instrument` 是被拥有的值；错了就整条改正，不留兼容层 | `docs/RULINGS.md` R22 |
| 归属链 | `Instrument` 只有一本 `Dict(Interval, Timeframe)`；interval 只在 key 里。**R46 作废**：`TimeframeSettings` 与「settings 随 engine 走」都是 AI 造的，不是 owner 设计 | `docs/RULINGS.md` R23 / R46 |
| web 框架 | AI 写 demo 对比决定，不是 owner 裁决 | `docs/RULINGS.md` R24 |
| 术语 vs 线路码 | CPU / T+1 / T+2 公认术语保留；`H4` / `M1` / `"1h"` 只在 codec/adapter | `docs/RULINGS.md` R25 |
| 目录表与关系 | 只有 `Broker ▸ Instrument` 已确认；`Asset` / `Exchange` / `Market` 之间及与 `Instrument` 的关系**不定**，按需逐个加 type，不预先造一整套 | `docs/RULINGS.md` R26 |
| 手写 `.mjs` 范围 | 仅页面/图表设置 + 一根 settled bar 的更新 | `docs/RULINGS.md` R16 |
| JS 图表库 | 采用；优先 Gleam 源码 → 生成 `.mjs` | `docs/RULINGS.md` R17 |
| Phoenix / webclient | 旧应用移 `deprecated/glibe_web/` 备考不删；`webclient/` 独立 JS-target package | `docs/RULINGS.md` R18 |
| 文档先行 / TDD | 代码内 `////` 模块文档（点名 `.planning` 计划）→ 类型 → `///` → `todo` → 测试 → 填体；`package-interface.json` 是防漂移检查 | `docs/RULINGS.md` R19 |
| 所有权链 / 命名 | `Desk ▸ Broker ▸ Instrument ▸ Timeframe` 必须有；名字是 `Desk`；构造子写全名带类型前缀 | `docs/RULINGS.md` R20 / R21 |
| 其它早期裁定 | 下轨一个 `1e-6·bb_m` 地板、闭集是类型、`src/` 只放 Gleam、IB 仅历史股票/ETF | `docs/RULINGS.md` R12–R15 |
| 决策 B（管道交接点） | `sourcebar_gate(sourcebar)` → `sourcebar_to_databar` → `databar_processing` → `working_databar_archived`；gate 只接 sourcebar | `docs/RULINGS.md` R95（2026-12-11 owner 伪代码） |
| 决策 D（小周期合成归属） | **关闭**：IB 五秒 → 目标周期的合成在门**之前**，归 IB provider 模块 `ib/sourcebar.accumulate(..)`（21-08-2 已落，替代九个 `five_second_to_*`） | `docs/RULINGS.md` 「2026-12-29 — 决策 D 关闭」 |

## R.2 实测数字（背景，不是结论）

- 04-03（R22/R23）：RED `gleam test` exit 1、**41 个编译错误**；GREEN
  `--warnings-as-errors` 0 / 0 warnings、**50 passed**、`format --check` 0、
  `guards.sh --all` 0、`gleam docs build` 0；6 个被改模块的
  `package-interface.json` 都带 `04-03-PLAN` 链接；24 个模块里 15 个模块文档
  仍为空（如实保留）。`config.gleam` 删掉 131 行复合字符串表。
- 采用 JS 图表库的**额外成本 = 手写外来源码行数**：整页照搬 glib `priv/index.html` 760 行；保留库 + Gleam 重写 65–85 行（R16 已允许）；**Gleam 源码生成 `.mjs` 0 行**。series 定义 / 选项 / `DataBar → bar` 映射是固有工作，**不算额外成本**。
- 生成 `.mjs` 探针（Gleam 1.19.2）：`chart.gleam` → 154 行 `chart.mjs`，`src/` 下零手写 `.mjs`。`gleam build` **不解析 npm 依赖**，构建绿 ≠ 能跑；LightweightCharts v5 的 `addSeries` / `updateSeries` 是实例方法，带点号的 `@external` 编译期被拒 → 落地要 2–5 行转发（R16 范围内）。**以后要加运行时导入检查。**
- glib 除图表库外无别的运行时依赖：`priv/index.html:7` 是唯一 `<script src>`；760 行内联 JS 是页面工作。JS-target 的成本是 `glib/src/` 下 14 个手写 `.mjs`，**glibe 纯 erlang 引擎不付**。
- R20 / 04-01 循环：RED 26 passed / 10 failures，GREEN 36 passed。R21 / 04-02 循环：RED 37 passed / 7 failures，GREEN 44 passed。
- WASM：Popcorn 1.0 把完整 OTP/BEAM 跑进浏览器，但 DOM/canvas 仍走 JS、Gleam 无 WASM 后端。**不采用、不排期**。`psipi` 未核实，只作 example-level 线索。
- SVG vs JS：**「不需要 JS 库」是依赖声明，不是能力等价**；真实数据试验要测 15 条 series 的值、DOM 节点数、每 bar patch 延迟、crosshair 响应、是否要有界窗口。

## R.3 原话与全文指针

owner 原话（逐字引用、`[user 日期]`、UC 编号）及全部论证在：
`docs/RULINGS.md` R12–R25、`docs/REVIEW_ROUND5.md` §10 / §12 / §13（含 §13.8 /
§13.9 / §13.10）/ §14 / §15、`glib/docs/RULINGS.md` §1.17 / §1.30、
`glib/docs/reference/domain-hierarchy-2026-10-22.md` §1、
`glib/.planning/HANDOFF-2026-11-03.md` §1 / §2、`docs/DEVELOPER_GUIDE.md`。
本文件不重复抄录。

## R.4 已撤回项

`docs/QUESTIONS.md` 只保留 2026-10-04 版清单里 5 个已撤回条目与 1 个假前提，
以及撤回理由。本文件不重复。

## R.6 `Symbol` 的归属 —— 按 R28 已定，不是待裁决项（2026-11-17）

owner 逐字（2026-11-17）：*"Symbol 分开定义根本不可能出错，也不可能增加
负担，因为各自使用的 Symbol 永远随着某一个broker 数据源跑，根本不存在串门
的情况，而系统则是定义一个标准的Symbol，这跟个自定义自己的外部sourcebar，
然后定义系统标准SourceBar type逻辑完全相同"*。

这是**裁定，不是问题**——R28 已经定过的形状，Symbol 照抄。`api/symbol.gleam`
的 human 注记里那句 *"you should compare the two approaches to see which is
more suitable"* 至此关闭：答案不是「比较后选一个」，而是「没有取舍，与
sourcebar 同构」。

**R28 在代码里已实现的同构（核对过，不是想象）：**
- `api/sourcebar.gleam:106` 标准 `SourceBar`：9 个变体按时段，**不含任何
  provider 名**；标准层不知道各家原生 bar 长什么样。
- `binance/kline.gleam:108` 原生 `BinanceKline`：带 Binance 字段名，
  `:250` 的 `to_sourcebar` 是它唯一的出口，转进标准 `SourceBar`。
- `ib/sourcebar.gleam` 同理（IB 自己的名字、自己的转换）。

**Symbol 照此：**
- 每家 broker 在自己的模块定义**自己的原生 symbol**，随自己的数据源跑；
  各家 `to_symbol` 转成系统那一个标准 `Symbol`。
- 原生 symbol **从不进** `Broker.instruments` 的字典，字典 key 只有标准
  `Symbol` ⇒ **串门无从发生**。owner 的关键判据就是这句：*"各自使用的
  Symbol 永远随着某一个broker 数据源跑，根本不存在串门"*。
- 因此「哪种形状能挡住串门」是个伪命题——我为它造过 accessor 错配探针，
  是虚构战场，作废。

**我制造并已作废的三件错事（诚实保留，防止复发）：**
1. symcmp_b 把 `Broker` 写成泛型 `Broker(k)` → 断言「B 逼 Desk 变形、要加
   union」。owner：*"Desk dict is for Brokers, why should it have anything to
   do with how Symbol type is defined?"* —— 自造的耦合，结论错。
2. owner 问「哪种情况 type 让错误无可遁形」，我答「B 的 accessor 错配」——
   答的正是那个不存在的串门场景。错。
3. 把「Symbol 归属」登记进决策区当第 4 项待裁决——它按 R28 已定，不该进。
   决策区已恢复为 3 项。

**仍未定、但不阻塞的**：变体命名需 R15 / R21 核（IB 仅历史股票/ETF，
`IbOptionSymbol` / `IbForexSymbol` 疑似超范围）。这是命名，不是归属。

## R.5 待做工作（不需要裁决）

- ~~web 层 demo 对比（R24）~~ 已完成；实测数字与结论在 `docs/DESIGN.md`、
  `.planning/phases/04-domain-cleanup/04-04-SUMMARY.md`、`probes/web-layer/`。
- ~~依该结论采用 A（04-05）~~ 已完成；根包加入 `mist` / `wisp`，
  `src/glibe/web/server.gleam` 服务真实 `Desk`。这是我按 R24 自己该做的决定，
  细节在 `.planning/phases/04-domain-cleanup/04-05-SUMMARY.md`。
- 真实数据源的实时到达接入、行情流、退役
  `data_generator.ex`、`no_minute_trading.sh`：输入边界工作；
  历史批次不是重放（R38）。
  **没有并发机制 / actor / 调度前置**（R33），也没有「让结构活起来的运行时」：
  数据不来系统就睡觉等待，这是正常状态。
- 真实数据图表对比试验（时机见上面「不需要你决定」）。

- ~~04-06 标准 bar 时间类型化~~ **已完成**（R27–R29）：标准 `SourceBar` 用
  unix time `Timestamp`；provider 原生结构与名字各自保留，各自 `to_sourcebar`。
- R29 市场日历（US/Eastern 夏令时、09:30 开盘的桶网格）：等美股消费方出现时
  单独立计划，用 `tzif` 2.0.0，**不是待裁决项**，是 R26 的按序工作。
- R30 web 界面本地时间显示（IANA 时区 / 夏令时）：owner 已裁定，本轮只在相应
  模块的 `////` 文档里写好规格，实现是 04-07 的按序工作，**不是待裁决项**。
  见 `docs/RULINGS.md` R30 与
  `.planning/phases/04-domain-cleanup/04-07-PLAN.md`。
- 04-08 多品种 × 多周期同时监控的类型结构（地址 / 到达 bar / 领域错误 /
  纯 `advance`）：已完成，是 R26 按序工作，**不是待裁决项**，见
  `.planning/phases/04-domain-cleanup/04-08-PLAN.md` 与 `docs/DESIGN.md`。
- R31 / R32（2026-11-09 / 11-10）：并发框架与「每个 `Timeframe` 各自活起来」的
  措辞**已由 R33 作废**；R32 的花园方法论（新事物 = 已有 Type 定义
  里的一个 field、倒推隶属、集合形状对比、R26 不预设层级）仍然成立。
  04-09 的「6 份 partial `Desk` / 合并属所有权」结论形状错误，已作废。
- **R33（2026-11-10 owner 指示）**：系统本来就活 —— *"api provider / data
  sources → history + live data → sourcebar_gate → databar_processing →
  model ↔ view"*；`Desk` 是唯一顶层 Value，每一个 type 随数据而动；
  数据会因订阅实时数据源而不断到来，无数据则睡觉等待；`monitor.advance`
  等 type 非本系统设计；「叶子」特指 `YinLeaf` / `YangLeaf`；glib 不是权威。
  **不是待裁决项**，全文在 `docs/RULINGS.md` R33、`docs/DESIGN.md`
  「The system is already live」。

- **R19④ 填 body 进度（2026-11-17）**：doc-tdd 空架子逐模块填实。
  已填 `id` / `interval` / `sourcebar` / `symbol` / `databar` / `signal` /
  `desk` / `broker` / `kline` / `ib/sourcebar`（9 个合成函数）/
  `instrument`（Dict 读写 + compose 分派）/ `leaf`（8 个）/ `branch`（10 个）/
  `timeframe`（3 个）。测试 **46 passed**。
  - **`sma_tiny` 字段已落 `DataBar`**（R3 owner 逐字 *"CMA 当然同样是选定
    均线的均值呀"* 点名的 selected MA）。此前写成「无均线字段、等消费方」
    是我把 R46 误读成「字段也被删」——R46 删的是 `TimeframeSettings` 和
    12 个窗口大小数字，不是 `sma_tiny` 这个测量值；骨架 `///` 早已写明这些
    函数读它，glib 也有现成实现。`to_databar` 出生时种 `0.0`，writer 是
    `timeframe.indicator`（仍是 todo）。
  - **已填的 3 个新 body**（R3 规格自足，glib 有参考实现）：
    `leaf.leaf_depth`（yin 顶=start、yang 顶=corner，取 share 不是差）、
    `branch.move_between`（`(to-from)/from` + idx 两端 inclusive 的 bar 数）、
    `branch.recognised_move`（enter→exit 窗口，无 exit_bar 则 `None`）。
    > **2026-11-23 更名注**：`recognised_move` 现名 **`enter_exit_move`**，
    > `branch_stat` 现名 **`start_end_move`**（owner 当面指出「命名不当」）。
    > 上面是 2026-11-20 的历史记录，旧名如实保留；现行名以
    > `src/glibe/branch.gleam` 模块头的 RENAMED 段为准。
  - **真实规格缺口（不是待裁决项、不臆造），12 个 todo = leaf 3 + branch 5 +
    timeframe 4**：
    - ~~`leaf.leaf_cma` 需要「twin 的均值 reader」——`yin_leaf_cma` /
      `yang_leaf_cma` 两个字段在本设计里未声明（R46 把携带它们的 settings
      容器删了，没说这两字段落在哪）；不猜。~~ **2026-11-20 更正**：这两个
      字段已按 glib 原始 DataBar 补进 `databar.gleam`（本轮，chart 是真实消费方），
      writer 是 `timeframe.indicator`；「R46 删了携带它们的容器」是错误泛化——
      R46 只删空壳 `TimeframeSettings`，config.gleam 是 must（owner 逐字）。
    - ~~`leaf.next_yin_leaf` / `next_yang_leaf` 需要叶子何时死亡/转向的判据~~
      **2026-11-23 已填**：判据在冻结 glib `leaf.gleam:207-247` 完整给出（yin 死在新高
      sma_tiny、corner 跟新低；yang 镜像），阈值读 leaf 自己 start_bar 的 sma_tiny。
      02-02 按 GDLTDD 用 5 个测试 RED→GREEN 填入。R38 说的是 glib 不作「设计正确」的
      证据，不等于 02-02-PLAN「用冻结实现规则填」这条授权失效。
    - ~~`branch.branch_size` / `branch_stat` 的签名问题~~ **2026-11-23 已解决**：
      growing branch 无 exit_bar / end_bar，签名改 `Option(Int)` /
      `Option(#(Float,Float,Float))`，body 返回 `None`；无真实调用方，无需改调用点。
      此前写作「属架构决策、保留 todo 不擅自改签名」是过度谨慎——owner 逐字
      *"这些东西不需要我确认，你需要的是为这些东西的质量和准确性负责"*，
      `02-02-PLAN` Task 3 本就授权「必要时改成 Option，属类型修复不是新机制」。
      见 `02-02-SUMMARY.md` 续篇。
    - ~~`branch.next_yang/yin_branch`~~ **2026-11-23 已填**：关闭规则在冻结 glib
      `branch.gleam:346-424` 完整（按 recognition 出生、leaf_size>=exit_size 关闭、
      growing 原样 carry），签名已带 `branch_exit_leaf_size: Int` 参数（R40-A 消费方传入）。
      02-02 用 5 个测试 RED→GREEN 填入。
    - ~~`branch_exit_leaf_size()` 无参~~ **2026-11-23 已删除**：零调用方，计数已在
      `config.branch_exit_leaf_size` 表 → `config.for_interval` → `IntervalSettings`
      → `timeframe.branches` → `next_yang/yin_branch`（真实消费方）。无参函数表达不了
      interval，且 R49/core §5 不留死机制。
    - ~~`timeframe` 4 步~~ **2026-11-23 全部填实**：`indicator`（完整指标集）、
      `leaves`/`branches`/`strategy` 按冻结 glib 规则补齐，规则来源与 RED→GREEN 见
      `02-01-SUMMARY.md` 续篇。domain 层 todo 清零。
  - 这些不是「需要你决定」项：owner 的原则是字段与值随真实消费方一个一个加
    （R26/R32），不预造、现在不臆造实现。**domain 层 R.5 todo 已于 2026-11-23 全部清零**
    （原 branch 3 + timeframe 3 = 6 已填/删除；leaf helper 0；indicator、4 个
    leaf/branch helper 见上）。  WAE 实测 21 Todo 现全部在 app 层（dashboard/wire/
  publish/runtime/message），domain 层 0。Phase 02 完成，下一步才 Phase 03。
  **2026-11-27 更正**：上述 app 层与其 21 个 Todo 已随 VU 清理整层删除；当前 domain 层
  Todo 也是 0，六门禁全绿（109 passed）。这是 2026-11-17 的历史记录，不是当前状态。
