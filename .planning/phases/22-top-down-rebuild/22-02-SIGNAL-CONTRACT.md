# 22-02 SIGNAL / 手动价格把关契约核查（只读核查，不改 `src/`）

日期：2026-12-29。依据：总纲 `22-00-MASTER-PLAN.md` §3.3 与 §7 任务 22-02。
引用纪律：**owner 逐字** 与 **对方 AI 总结 / AI 代码块** 严格分开；每条给 `文件:行号`。

---

## 1. 辨声基线（先分清谁在说话）

`docs/conversation_wechat.md` 是微信导出文本：**owner 的话是独立一段纯文本**（不带 `>` 引用前缀）；
紧跟其后的「是的，你这个判断是对的…」、缩进的 `text` / `gleam` 块、以 `>` 开头的引文块，**都是对方 AI 的回复与代码**。

⇒ 以下曾被旧文档当「代码形状依据」引用的内容，**全部是对方 AI 写的，不是 owner 逐字**：
- `pub type Action { Buy Hold Sell Watch }`（`conversation_wechat.md:5647`，`gleam` 代码块）；
- `pub type Signal { Buy Hold Sell Watch }`（`conversation_wechat.md:6395`、`:6896`，AI 代码块；`:6890` 的 `Use Signal, not Action` 也是 AI 的建议）；
- `Hold`/`Watch` 语义表（`Hold = 继续维持当前判断`、`Watch = 暂不交易，等待确认`，`:5824-5833`、`:6312-6319`，AI 总结）；
- `SignalRef`（`:7097`）、`StrategyContext`、`Databar.values`、`StrategyId`、`MaStrategy` 等（AI 代码块/总结）。
  **骨架一律不预造这些类型名**（与总纲 §3.2 用词警戒一致）。

---

## 2. Signal 四态：已核到的 owner 逐字

| 结论 | owner 逐字 | 出处（文件:行号） |
|---|---|---|
| **四态闭集 = `Buy / Hold / Sell / Watch`**（四个值，无 `Call`/`Put`） | `strategy is just a module of funtions, which produce a special "indicator" which is of type Action { Buy Hold Sell Watch } , it is not a container` | `docs/conversation_wechat.md:5579` |
| **`Action` 与 `Signal` 是同一个东西，代码里只建一个 type** | `Action itself is the same as Signal, but a different name.`（同句后文还有 `Neither signal nor action is perfect` 见 :7182） | `docs/conversation_wechat.md:6375` |
| **不恢复 glib 六态里的 `Call`/`Put`** | `glib六态源自ibOptions目前不再需要那样划分策略信号了。` | `docs/RULINGS.md:8366`（R94 §3） |
| **四态不缺第五态 `NoSignal`** | L5579 只列 `Buy Hold Sell Watch` 四值；`SignalNoSignal` 来自 deprecated 转录的三态（`docs/RULINGS.md:2194` 已记该转录为错；R13 只规定闭集是 type，不规定数量） | `docs/conversation_wechat.md:5579` · `docs/RULINGS.md:2190-2194` |
| **`DataBar.signal` 字段承载策略决定**（非独立 `SignalRef`） | R39：`数据来到我们的系统，合格的sourcebar变成working databar，从头到尾所有运算处理决策都在这个databar working中完成，之后他就被working databar archieved`；L7182：`strategy function now is given the subject timeframe which it will process on, in fact the working_databar field in that timeframe being its focus` | `docs/RULINGS.md:1681` · `docs/conversation_wechat.md:7182` |

**`DataBar.signal` 现状位置**：`src/glibe/databar.gleam:88`（`signal: Signal`）；
写入方 `src/glibe/timeframe.gleam:755` `strategy(..)`（`:785` 写回 `working_databar`）。
多策略并存时是否改存「每策略一个值」：owner 未给逐字载体形状（`Databar.values` 是 AI 发明），**本阶段不预造多策略容器**，保留单字段 `DataBar.signal`。

### 仍未定（→ 已登记为待裁决 **决策 S1**、**决策 S2**；此处只列证据与问题，不猜）

- **决策 S1 — type 名与构造子拼写**：
  - owner L5579 写的是 `Action { Buy Hold Sell Watch }`（构造子**无前缀** `Buy` 等），L6375 只说 `Action == Signal`，**没有逐字指定代码里用哪个 type 名**；`Signal` 是现状名与 18-01 PLAN 选定名。
  - R21 规则（`docs/RULINGS.md:560`）：`构造子 = 类型名前缀 + 用英文写全的值`。
  - 候选甲（沿用现状 + R21 前缀）：type `Signal`，构造子 `SignalBuy / SignalHold / SignalSell / SignalWatch`；
  - 候选乙（L5579 字面）：type `Action`，构造子 `Buy / Hold / Sell / Watch`（若选乙且要求带前缀，则 owner 需指定 `ActionBuy` 等或豁免前缀）。
  - **已写入待裁决文档，一句话可答（回 `Signal` 或 `Action`）。**
- **决策 S2 — `Hold` 与 `Watch` 的产生条件（含 `manual_signal` 第三分支与出生默认值）**：
  - 现有 `manual_signal`（`src/glibe/timeframe.gleam:796-801`）：recognised yang → `SignalBuy`，exited yang → `SignalSell`，否则 → `SignalNoSignal`（`True, _` / `_, True` / `_, _`）。四态去掉 `NoSignal` 后，第三分支填 `Hold` 还是 `Watch` **无 owner 逐字**。
  - bar 出生默认 `signal`：glibe 现填 `signal.SignalNoSignal`（`src/glibe/api/sourcebar.gleam:315`）；glib 冻结代码填的是 `SignalHold`（`glib/src/glib/sourcebar.gleam:469`）与 `manual_signal` 第三分支 `SignalHold`（`glib/src/glib/timeframe.gleam:798-802`）——**但那是 glib 44-01 批次 AI 写的实现**（其注释 `:462-468` 自述是「构造子里凑一个表示 nothing was decided」），**不是 owner 逐字**。
  - `Hold` vs `Watch` 的语义区分只出现在对方 AI 总结（`conversation_wechat.md:5824-5848`、`:6312-6319`），18-01-PLAN:44-45 已明确警告不得当作裁决。
  - **已写入待裁决文档，一句话可答（给一个默认态 + 有区分时各由什么条件产生）。**

### 22-04 骨架在 S1/S2 未答前的写法（不猜映射）

- 若总纲 Checkpoint A 时 owner 已答 S1/S2：按答复直接建 type 与行为 RED。
- 若尚未答：**不预造错名字** —— 22-04 骨架只写不依赖 S1/S2 结论的交易部门契约与价格把关骨架；
  `trading/signal.gleam` 的 type 改造与 `strategy` 映射留到 S1/S2 答复后执行（或骨架内按候选甲写 `todo` 但 `manual_signal` 第三分支**保持编译期留空 `todo`**，绝不悄悄填 `Hold` 假绿 —— 遵循 R48 与总纲 §3.3「绝不靠猜填 Hold」）。

---

## 3. Strategy 身份（供 22-04/22-05 契约引用，全部 owner 逐字）

| 性质 | owner 逐字 | 出处 |
|---|---|---|
| **函数模块、非容器** | `strategy is just a module of funtions … it is not a container` | `docs/conversation_wechat.md:5579` |
| **窄义、像 indicator、不含交易管理**（调用方式/输入/处理/结果存放四相似） | `strategy here is narrowly used, not including trading management. so it is more like an indicator, the likeness is in: how the function is called, what is the input, how the input is processed, where the result is stored.` | `docs/conversation_wechat.md:5966` |
| **不按指标建策略类型**；账户系统在 `Broker >>> Account` | `we will not build a mastrategy, macdstrategy, etc.`；`the Account managing system must find its place in Broker >>> Account, so Account module` | `docs/conversation_wechat.md:6375` |
| **跑在 last closed state**，subject = `Timeframe`，焦点 = `working_databar`，其余辅助；`desk` 消费端兜底 | `the strategy use the last closed state of the timeframe … strategy function now is given the subject timeframe which it will process on, in fact the working_databar field in that timeframe being its focus, others as assistances … Neither signal nor action is perfect, desk watches and decides` | `docs/conversation_wechat.md:7182` |
| **timeframe-local**，跨周期冲突归 desk | `a strategy in a timeframe … will not care about any other timeframe … if 1 minute result in buy and 1 hour result in sell … the desk will decide what to do` | `docs/conversation_wechat.md:7536` |

⇒ 对签名的约束：内管策略步保持 R95 owner 伪代码里的名字 `apply_manual_strategy`（`docs/RULINGS.md:8399` 伪代码块）或 `timeframe` 上的策略步，`subject = Timeframe` 在前、返回更新后的 `Timeframe`（R40/R95），信号写回 `working_databar.signal`。
注意：**`strategy` 独立函数模块 vs `timeframe` 内管步** —— L5579 说 strategy 是「module of functions」，而 R95 伪代码把 `apply_manual_strategy` 画在 `databar_processing` 的内管里：两者不冲突（`trading/` 下的函数模块提供策略函数，`timeframe` 内管以 `fn(Timeframe) -> Timeframe` 步调用它；具体薄适配/模块文件归属在 22-05 GD 契约定，字段/签名届时写进 `////`/`///`）。

---

## 4. 手动价格把关（价格过滤 / price checker）：原话核查结果

**重要发现**：`docs/QUESTIONS-2026-12-08-trading-path.md` 的 Q3 把「拒绝 vs 修正 vs 标记」与「归属」当成完全未答，
但 **2026-11-01 的 owner 原话已在 glib `docs/RULINGS.md` §1.32/§1.33 与声控边界文档里给出了大部分答案**。
glib 的 `src/glib/execution/price_checker.gleam`（AI 在 58-01 写的未接线实现）**在树里真实存在**，但其 type 名是 AI 命名。

### 4.1 有 owner 逐字支撑的结论

| 事项 | owner 逐字（或明确标注的整理） | 出处（均在 `glib` 冻结仓，除另注外） |
|---|---|---|
| **只针对手动交易，自动路径不用**；非声控 app 独有 | *"注意价格过滤，是针对手工交易的，无论手工交易是来自声控 app端还是 web 端，目前 web 端并未设计交易模块，暂时也不必设计），但是概念上是这样的，这是手工交易需要的。不仅声控 app 需要"* [user 2026-11-01] | `glib/docs/RULINGS.md:2716` |
| **系统侧把关、在下单到 broker 之前「先拦住」**（不是客户端礼貌，不是只打标记） | *"手工交易需要系统把关，不合适的命令，会被价格过滤修正，其实就是先拦住。"* [user 2026-11-01]；执行顺序「check → 不过则不下单」见 `glib/src/glib/paper_trading_ffi.mjs:390-395`（代码事实） | `glib/docs/RULINGS.md:2739-2740`；`glib/docs/DESIGN.md:3096-3106` |
| **两种结果：通过 = 静默执行；发现问题 = 语音确认（先拦住等确认）** | *"并且以上价格都会利用strategy设定和 leaf cma等技术指标把控，滤除错误价格（发现问题则语音确认，否则静默执行）"*；*"因此，会最大限度确保操作正确，减少互动确认要求，加快操作速度"* | `glib/docs/reference/swift-voice-app-boundary-2026-11-01.md:73`、`:171` |
| **buy 看 yang leaf CMA、sell 看 yin leaf CMA，容差是「略高/略低」** | *"买入一般是借助某个周期的 yangleaf_cma低于等于或略高于他，卖出则是借助某一个周期的 yin_leaf_cma 高于等于或略低于他"* [user 2026-11-01] | `glib/docs/RULINGS.md:2717`（boundary doc `:78` 作 `yinleaf_cma`，同源） |
| **容差 0.2% ±（对 CMA 的百分比，± 指双向「略」的范围）** | owner 逐字回选项：**`"b) 0.2% +/-"`** [user 2026-11-01]（「是 CMA 的百分比、非 tick 数」是 `RULINGS.md:2715` 记录者的解释，方向与 owner 「略高/略低于 CMA」一致） | `glib/docs/RULINGS.md:2715` |
| **参考周期由用户当下切换（作为参数，不是死配置）** | *"操作具体依据哪一个 interval 是用户根据当时需要随时切换的"*；*"根据1小时数据，挂单购买SPY价格低于500"* [user 2026-11-01] | `glib/docs/RULINGS.md:2714` |
| **层级：今天只有顶层，内层未建；多层同时存在时任一命中即可，不作决策维度** | *"某周期，某层级的 cma"* [user 2026-11-01]；*"我们都不需要知道到底是高于顶级还是次级的yin_leaf_cma呢，因为高于其中一个足够了"* [user 2026-11-01] | boundary doc `:90`、`:447-449` |
| **临时依据：有些情况先用均线与 7 条布林线** | *"有些情况要暂时先用均线和增强的布林线（7条线）来作为价格过滤依据"* [user 2026-11-01] | `glib/docs/RULINGS.md:2650-2651` |

**整理出来的不等式（标注：公式是 `glib/docs/RULINGS.md:2717` 左栏的整理，owner 原话是上面的中文「低于等于或略高于 / 高于等于或略低于」）**：
- buy 通过条件：`price <=. leaf_cma *. (1.0 +. tolerance)`；
- sell 通过条件：`price >=. leaf_cma *. (1.0 -. tolerance)`。
（glib `price_checker.gleam:56-66` 即此两式；默认容差常量 `0.002` 见 `:33`。glibe 骨架里 `tolerance` 作参数传入，可给 `0.002` 默认常量并注明出处级别，不在逻辑里写死裸数。）

### 4.2 名字出处级别与明确不做的事（防 F4 / 越界）

- **`PriceCheck`（`Silent`/`VoiceConfirmation`）、`Side { Buy | Sell }`、`PriceFilter`、`check`**：全部出自 glib 58-01 的 AI 实现（`glib/src/glib/execution/price_checker.gleam:17/25/46`）或其模块名，**owner 未逐字给过英文 type 名**（owner 用的是中文「价格过滤」「系统把关」，及 leaf 字段英文名 `yangleaf_cma` / `yin_leaf_cma`）。
  ⇒ 22-04 建价格把关骨架时：**类型与构造子名在 `///` 明确标「按 owner 2026-11-01 中文规则命名（无 owner 英文逐字 type 名）」**；构造子若含方向，注意与 Signal 四态构造子拼写区分（R102/R21）。纯函数返回**两变体闭集裁决**（「放行（静默执行）」与「拦下待确认」两态），**不返回音频、不碰 Account、不碰 `Timeframe` 字段**（S7）。
- **不编造的规则**：
  1. 「临时改用均线/布林线」的**具体触发条件与选哪条线** —— owner 未给逐字公式 ⇒ 22-04 价格检查纯函数只收**调用方给定的参考值（如 `leaf_cma`）+ 价格 + 容差参数**，不在检查函数内部挑均线/布林线；「选哪根参考线」是调用侧欠账，记入 22-05/后续批次。
  2. **确认之后按什么价格成交** —— 即 glib Question 64，owner 2026-11-02 亲口 parked：*"这个问题等到你做交易模块之前再说"*（`glib/docs/QUESTIONS.md:20`）⇒ Phase 22 **不实现确认后的下单/成交价逻辑**，纯检查函数只产出「拦下待确认」这个裁决值。
  3. **手动命令 type / `Order` / `Fill` / `Execution`**：owner 未给 `Order`/`Fill`/`Execution` 逐字（`QUESTIONS-2026-12-08-trading-path.md` Q2/Q4/Q5 仍未答部分）⇒ 22-04 **不建 `Order`/`Fill`/`Execution` type**，价格把关输入只收纯值（方向、价格、参考 CMA、容差）或 leaf/branch 已有值，不预造命令容器。

---

## 5. 给后续任务的直接输入

- **22-04**：新建价格把关纯骨架（`todo` body + 两变体结果闭集 + 显式 `tolerance` 参数 + 形状测试）；Signal type 改造按 §2 的 S1/S2 答复状态决定。
- **22-06（四态 RED/GREEN）**：构造子以 S1 答复为准；`manual_signal` 第三分支与出生默认值以 S2 答复为准；`to_string`/`from_string` 四态往返、wire 词 `"buy"/"sell"/"hold"/"watch"`（四态 wire 拼写无 owner 逐字指定，按值英文小写 + codec-only R21 处理，不留空串）；删除/替换钉 `SignalNoSignal` 与 `""` wire 的旧断言（清单届时写进 22-06 PLAN/SUMMARY，手算 KDJ/SMA 期望不动）。
