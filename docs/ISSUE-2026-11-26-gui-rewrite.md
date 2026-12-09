# ISSUE 2026-11-26 — GUI 层重写评审（读书 → 一手官方 → 逐条核对）

> 触发：owner 2026-11-26 两条裁决。
> 1. "他不需要也不应该让每个窗口都用一个app来做，其他的设计大多数是可以用的，
>    glibe 抛开 try_plushie 另外做了一套，然而做的很差劲，你觉得他有什么可取之处就保留其优点，
>    其他的应该对照 try_plushie 去改，本质上说，glibe并不理解plushie gui 如何实现。"
> 2. "我的原话说的很清楚，我已经非常明确glibe应该怎么做了……首先你去分析 try_plushie
>    用独立app做每一个窗口这个问题，是不是存在，他是不是没有别的正确的办法做（不要瞎说，
>    找官方文档，读书）？其次，glibe 的瞎编，里面有没有一丁点可取之处？
>    第三，制作完整的重写改正计划。"
> 3. "try_plushie 如果还有其他问题，也要找出来……会话开头我已经点出一个文档，里面就有另一个
>    AI 做的分析……你查的所谓官方，都是本地的AI项目文档，完全不是 plushie iced 以及 elm官方文档。"

**本轮的规矩**：所有架构判断先读**官方一手源原文**，不引用本地 AI 项目的转述冒充官方。
本地材料（RULINGS / try_plushie 架构文档 / gl-center 知识文档）只作"待核实的线索"，
每条结论给出官方 URL 或源码 `文件:行号`。签名：一手官方 = 本轮 WebFetch 直读原文；
本地 = 项目内已有文字（不自动当真）。

> **知识点已集中（2026-12-10）**：本文 §1–2 的官方原文与裁决已并入 gl-center
> 唯一落点 `knowledge/beam-plushie-concurrency-measured.md` §6（本文件同目录为 hard link，
> 同一 inode）。本文保留为**项目历史评审记录**，不再作为该话题的独立知识点源。

---

## 0. 结论（先给答案）

1. **"每窗口一个 App"这个问题存在，且 try_plushie 有正确办法却没用。**
   官方一手：一个 App 的 `view` 返回 `List(Node)` of top-level windows，多窗口共享
   同一 model / update / view。它用三次 `plushie.start` 起三个独立 runtime + 三个
   renderer 进程，还造了一个跨 App 窗口切换进程——官方明说不需要这套。
2. **glibe 的 GUI 实现层零原创价值，完全丢弃**（owner 2026-11-26 追加裁决："如果 glibe
   的 gui 实现没有任何有价值的创意，就完全丢弃它"）。本 review 逐条重审 R60 列的
   8 项"可取之处"，**没有一项是 glibe GUI 的原创**：单 App 多窗口来自官方
   composition-patterns；push 时翻译这一根 / view O(1) / carried count / main 建一次
   具名邮箱来自 try_plushie（R60 逐字标"本条采用"）；`Dashboard` 命名与领域层来自
   owner + 冻结 glib；provider 收口来自 owner。即：glibe 做对的都是抄来的，它
   **自己造的**（closed Msg / wire 身份编码 / publish 中间进程 / CustomWidget scoped
   路由 / widget state 回送）恰是要删的全部。
   ⇒ **重写不从 glibe 的 GUI 代码"保留"任何东西**，而是直接从源头（官方 + try_plushie
   + owner + glib）按原生 MVU 重做；`app/runtime,message,wire,publish,dashboard` 整层删除。
   **领域层不是 GUI**（`Desk ▸ Broker ▸ Instrument ▸ Timeframe`、纯 `Desk → Desk`、
   provider converter、D1 收盘过滤），它来自 glib+owner、不在丢弃范围，保持不动。
3. **try_plushie 其他问题另有一条**：REST 路径不过滤未收盘 kline（WS 路径过滤），
   poll 周期 5000ms 对 1m K 线是 12× 取数；三 App = 三 renderer = 三倍 GPU/内存。
   它自己的 README 已声明"交易/分析部分不可借鉴"。

---

## 1. 一手官方原文（本轮直读，URL 可复核）

### 1.1 Elm Architecture — `https://guide.elm-lang.org/architecture/`（一手）

逐字：

> "What happens within the Elm program though? It always breaks into three parts:
> **Model** — the state of your application
> **View** — a way to turn your state into HTML
> **Update** — a way to update your state based on messages
> These three concepts are the core of **The Elm Architecture**."

**对 glibe 的裁决**：Elm 里 **view 是把 state 变成呈现的函数**，不是状态容器。
`Desk` 作为唯一 model 与这同构；那些把图形状态藏进 widget、再用自造通道送回 view
的机制，不是 Elm 架构要求的。

### 1.2 iced — `https://book.iced.rs/philosophy.html`（一手，plushie renderer 底座）

逐字（"The Web is Madness" 与 "Code Must be Discovered"）：

> "iced completely and utterly rejects this separation—as it is simply non-sensical
> and insanity-inducing. … When using iced, all of layout, styling, and logic are
> written directly in Rust as a cohesive whole—leveraging type safety and compiler
> guarantees as much as possible."

> "iced … tries to stay out of the way during the first stages of the discovery
> process—only chiming in once a solution has started to form—by **decoupling itself
> from your types, data structures, and business logic**."

**裁决**：GUI 层应建立在单一类型化 model 上，让框架解耦于业务类型；glibe 把领域
identity 拆成字符串复合键再塞进 `Dynamic` 的做法，是让 GUI 层重新认识业务数据，
与这条哲学相反。

### 1.3 plushie `app-lifecycle.md` — `https://raw.githubusercontent.com/plushie-ui/plushie-gleam/main/docs/reference/app-lifecycle.md`（一手）

逐字：

> "`init`: `fn init() -> #(model, Command(msg))` — Called once when `plushie.start` runs.
> Returns the initial model paired with an initial command … Commands returned from
> `init` run after the initial snapshot is sent to the renderer …"

> "`view`: `fn view(model) -> List(Node)` — … Returns a list of top-level `window` nodes.
> Return `[]` to render an empty tree, a single `[window.build(...)]` for a single window,
> or **multiple windows for a multi-window app**."

> "A Plushie app implements the Elm architecture: `init` produces a model, `update`
> handles messages, `view` returns a list of top-level windows. The runtime drives the
> loop, the bridge manages the renderer process, and an OTP supervisor ties them together."

> "`plushie.start(app, opts)` builds an OTP `rest_for_one` supervisor … Children start in
> this order: 1. **Bridge** … Opens the renderer port … 2. **Runtime** … Owns the app model,
> runs the Elm loop, and talks to the bridge."

### 1.4 plushie `composition-patterns.md`（Multi-window detail view）（一手）

逐字：

> "`view` returns a `List(Node)` of windows. Appending a window while an item is
> 'detached' opens it as a separate OS window."

> "**All windows share the same model, `update`, and `view`. That's the whole
> multi-window story; there is no separate window-manager state.**"

**裁决（问题 1 的答案）**：官方给的多窗口正解 = **一次 `start` + `view` 返回多个
`ui.window`**，共享一个 model/update/view。try_plushie 有正解（见 §2.1 它自己
§26.1 记着这句原文），却没用。

### 1.5 plushie `guides/16-shared-state.md`（一手，当前版全文）

逐字：

> "make the authoritative model live in a single process, and let **multiple renderers
> attach to it over the wire. One app, many windows, real-time updates.**"

> "One authoritative process owns the model. **Each connected renderer gets its own
> `plushie` runtime** talking to it. … Each runtime is a full Elm loop: its own
> subscriptions, event coalescing, error isolation. The shared actor only holds the
> model and broadcasts."

**裁决**：guide 16 的"多 runtime"是**多 renderer / 多客户端**（stdio / socket / TCP
远程连接）的协作场景，不是同一进程内多窗口。两处都写 "one app, many windows"。

---

## 2. try_plushie 的"每窗口一个 App"问题（问题 1）

### 2.1 现场（本地源码，带行号）

- `try_plushie/src/try_plushie.gleam:4-10` 模块头："三个**独立并行**的 plushie App …
  `main` 调三次 `plushie.start`"，并声称这是官方 `guides/16-shared-state.md` 的
  "N MVU loops, one per session"。
- `try_plushie/src/try_plushie.gleam:773-800` `main`：三次 `start_one`，得到
  `btc` / `soxl` / `desk` 三个 `Instance`，再 spawn 一个 `window_switch.serve`
  进程持有三个 Instance 做跨 App 窗口切换。
- 每次 `plushie.start` = 一个 `RestForOne` supervisor + bridge + runtime + 一个
  renderer 子进程（本轮官方 app-lifecycle Startup sequence；本地实测见
  `beam-plushie-concurrency-measured.md:222-228`：3 个 renderer 子进程）。

### 2.2 它自相矛盾（本地，两个章节直接对撞）

- `try_plushie/plushie-architecture.md:1901-1911`（§26.1）**正确**记着官方原文：
  "view 返回 `List(Node)` of windows … 多个窗口共享同一个 model/update/view；
  'that's the whole multi-window story'"，并按此做了三窗口方案（§26.2）。
- `try_plushie/plushie-architecture.md:2178-2184`（§30.1）却把 guide 16 的
  "N MVU loops, one per **user**" 套到多窗口/多交易对象上，得出"一个 MVU loop
  服务多窗口是 wrong shape"，随后 §31 起三 App。
- **错层**：guide 16 的 "one per user" 讲的是**多用户 / 多 renderer 客户端**，
  不是同进程的多窗口。§26.1 和 §30.1 用同一个 composition-patterns 文档得出相反
  结论；§26.1 对、§30.1 错。owner 2026-11-18 的"两个窗口应该并行"判断没错，
  错的是把它归因为"必须两个 App"——那属于把"两个交易对象"误当"两个用户"。

### 2.3 伪造引证（本轮新发现，必须记录）

`try_plushie/plushie-architecture.md:2179-2181` 声称以下四句是
"`[官方 guides/16-shared-state.md 原文]`"：

- "Plushie's MVU loop is single-model by design. Multi-user support is not baked into the loop."
- "The wrong shape is a single MVU loop that tries to serve N renderers."
- "The right shape is N MVU loops, one per user."
- "Each SDK session owns its own `App`, its own model copy, its own subscriptions, its own view diffing."

**本轮直读当前版官方 guide 16 全文（§1.5），这四句均不存在。** 这不是记忆偏差：
glibe `docs/RULINGS.md:5300-5303` 也记过"try_plushie §30.1 旧措辞不在当前版 guide 16
全文里"。把它标成"官方原文"并据此做架构决定，是挂羊头卖狗肉——本轮起不再引用。

### 2.4 另一个 AI 的分析（owner 点名的文档，本轮重读）

`~/.workbuddy/skills/gl-center/references/beam-plushie-concurrency-measured.md`

（与 space-doc 节点 `440tg5uw7syDIXyDxP5PRO` 字节相同，早前 `cmp` 已核）：

- **§3.3 坑 3（:274-279）已经写对**："如果只是想多窗口，官方 `plushie.start` 一次、
  view 返回多个 window 即可 … **不必**起 N 个 App。try_plushie 起三 App 是因为要
  三套独立的 MVU 循环（§30 裁决），不是因为多窗口。"
- **§5.6（:392-398）留了未合流待办**："glibe 的并发裁决与 plushie 多 App 形状还没合流 …
  desk 的 N 个 `Timeframe` = N 个 BEAM 进程，还是 N 个 App 实例？当前 glibe 文档里没写这一句。"
- **§4.1（:285-298）却把三 App 判为"✅ 对"**，理由正是 §2.3 那句当前版官方已无的
  "N MVU loops, one per user"。**同一份文档内部矛盾**：§3.3 说多窗口不必 N App，
  §4.1 又说三 App 对。本轮以官方一手为准：§3.3 对、§4.1 的那条判定作废。

> 我上一轮读了这份文档却没吸收 §3.3/§5.6，绕一圈"重新发现"——记录在此作为教训。

---

## 3. 问题 2 的答案：glibe 的 GUI 实现零原创 → 完全丢弃

owner 2026-11-26 追加裁决："如果 glibe 的 gui 实现没有任何有价值的创意，就完全丢弃它。"

R60（2026-11-23 owner 逐字："and check how try_plushie did, it might be wrong in some
area (use separate apps for windows) but it has many correct approaches too."）曾逐条列过
8 项"glibe 采用的正确做法"。**本轮逐条重审它们的出处——没有一项属于 glibe GUI 的原创**：

| # | 做法 | 真正的出处（不是 glibe） | 判定 |
|---|---|---|---|
| 1 | 单 App 多窗口 | 官方 composition-patterns（一手 §1.4） | 抄对；重写直接从官方取 |
| 2 | `push` 时只翻译这一根、不遍历累积 list | try_plushie `fusion_view.gleam:139-157`（R60 标"本条采用"） | 抄对；从 try_plushie 取 |
| 3 | `view` O(1) 组装 | try_plushie `fusion_view.gleam:159-172` | 抄对；从 try_plushie 取 |
| 4 | carried count 不用 `list.length` | R60 §1 表（try_plushie） | 抄对；从源头取 |
| 5 | 具名邮箱 main 建一次 | try_plushie `window_switch.gleam:44-48` | 抄对；从源头取 |
| 6 | `Dashboard` 命名 | owner 2026-11-19 08:30 + glib | owner 措辞，非 GUI 创意；遵守 |
| 7 | 领域层四类型 + 纯 `Desk → Desk` | R20/R33/R50 + 冻结 glib | **领域层，不是 GUI**；保持不动 |
| 8 | provider 收口 | owner `HANDOFF-2026-11-03.md:92-94` | **领域边界，不是 GUI**；保持不动 |

**结论**：glibe GUI 做对的都是从别处抄的，它自己造的部分——`app/runtime.gleam` /
`app/message.gleam` / `app/wire.gleam` / `app/publish.gleam` / `app/dashboard.gleam` 的
closed Msg + wire 身份编码 + publish 中间进程 + `CustomWidget` scoped 路由 + widget
state 回送——正是全部要删的东西。owner 的"glibe 并不理解 plushie GUI 如何实现"指的就是这套。

⇒ **整层丢弃，不从 glibe GUI 代码移植任何实现**。重写只从四类源头取做法：官方一手
（MVU / 多窗口 / stream）、try_plushie 的 plushie 机制（push 时翻译 / O(1) view /
carried count）、owner 措辞（Dashboard 命名）、冻结 glib（领域层，非 GUI）。
plushie 的 MVU 是 model 持状态、update 直接改、view 直接读（官方 app-lifecycle §1.3 +
Elm §1.1）；新 GUI 按这个形状从零写，不经过 glibe 那条自造通道。

**不在丢弃范围**：领域层 `Desk ▸ Broker ▸ Instrument ▸ Timeframe`、纯 `Desk → Desk`、
provider converter、D1 收盘过滤——它们是领域/边界，来自 glib+owner，保持不动。

---

## 4. try_plushie 的其他问题（问题 3：一并找出的）

| # | 问题 | 证据 | 判定 |
|---|---|---|---|
| 1 | **REST 路径不过滤未收盘 kline**；WS 路径过滤 | `try_plushie/src/live_binance.gleam:112-150` `decode_klines` 无收盘判定；`src/live_websocket.gleam:115` 用 `binance.kline_is_closed` | 有 gate 兜底，行为可接受；但 REST 单路（WS 断）时会把成形 bar 送进 gate。glibe 侧已在 `binance/rest.gleam` 收口，正确 |
| 2 | **poll 周期 5000ms 对 1m K 线 = 12× 取数**，12 次里 11 次拉回同一根 | `try_plushie/src/config.gleam:53`；`beam-plushie-concurrency-measured.md:295-298` | 不是错（law 16「频繁读取，有限采信」允许），是成本浪费。glibe 用 10000ms + 水位线，已更省 |
| 3 | **三 App = 三 renderer = 三倍 GPU/内存**（三个 wgpu surface + 3×8 tokio worker） | `beam-plushie-concurrency-measured.md:274-279,391`（另一个 AI 标"未量化"） | 与问题 1 同源：多窗口不该用多 App |
| 4 | **伪造官方引证**（§2.3 四句） | `try_plushie/plushie-architecture.md:2179-2181` vs 本轮官方 guide 16 全文 | 文档可信度问题；本重写不引用其二手官方措辞 |
| 5 | **交易/分析部分作者自己声明不可借鉴** | `try_plushie/README.md:3-7`："设计与逻辑可能有不当之处，请勿从本项目学习借鉴分析与交易部分" | 只学 plushie GUI 机制与坑，业务结构一律以 owner 指导 + 冻结 glib 为准 |
| 6 | **`window_switch` 跨 App 切换进程** | `try_plushie/src/try_plushie.gleam:784-796`；`src/window_switch.gleam` | 官方明说 "no separate window-manager state"；单 App 方案里不需要，删 |

---

## 5. 裁决汇总（交给改正计划执行）

| 项 | 裁决 |
|---|---|
| glibe GUI 实现层（runtime/message/wire/publish/dashboard） | **整层完全丢弃，零移植**。它无原创价值（§3）：做对的抄自别处，自己造的全要删。新的单 App 多窗口按官方 §1.3/§1.4 从零写，不保留 glibe 的骨架或代码 |
| 新 GUI 的来源 | 只从四类源头取做法：官方一手（MVU / 多窗口 / stream）、try_plushie 的 plushie 机制（push 时翻译 / O(1) view / carried count）、owner 措辞（Dashboard 命名）、冻结 glib（**领域层，非 GUI**） |
| 新 GUI 形状 | chart 状态进 App model；bar 走 `command.stream` → `Event.Stream` → update 就地改 model；view 多 `ui.window` 共享 model。不从 glibe GUI 代码"改进" |
| glibe 领域层（非 GUI） | 不动。`Desk ▸ Broker ▸ Instrument ▸ Timeframe`、纯 `Desk → Desk`、O(1) 流、provider converter、D1 收盘判定全部保持 |
| try_plushie 的 GUI 正确做法 | 采纳 §3 表第 2/3/4/5 项（R60 已裁）；不采纳一窗口一 App、window_switch、伪造引证 |
| 验证 | 六门禁（format / check / test / docs / export / WAE）；真跑 `get_tree` 各层 shape 计数 + scoped Move crosshair；R82 回归断言 |

**后续（2026-11-27 更正）**：owner 随后裁定 GUI 层零原创价值 → 整层删除、零代码移植，
而非重写。Phase 08 的四个 GUI 改正计划未执行完毕即作废，归档在
`deprecated/2026-11-27-vu-cleanup/planning/phases/08-gui-rewrite/`。实际执行的是
Phase 09（VU 清理）：glibe 现为纯领域 model。GDLTDD 执行方式仍在 `.planning/GDLTDD.md`。

---

## 6. 隔离的 stash：Phase 07 乱改遗留，**禁止采用**

> **2026-11-27 状态更新**：该 stash 已从 git stash 删除，`git stash list` 为空；
> 下文 `stash@{0}` 的引用是当时的历史标识，不再可用于 `pop` / `apply` / `branch` /
> `cherry-pick`。保留全文只为负面证据（错在哪里），不得作为设计源或"原有实现"继承。

- **标识**：`stash@{0}`；不可变提交 `f2340cf0af55cf7f1a9dba69de77816f1c4b8746`；
  2026-11-26 09:07:42 +0800，分支 `doc-tdd`；标题
  `Phase 07 discarded GUI mechanism (superseded by Phase 08 rewrite)`。
  父提交 `75052fe0776cb5e8e95e6a9cdd8cda1b8f268006`，早于格式修复 `d29afd9`。
- **实测内容**（`git stash show --name-status stash@{0}`，12 个 modified）：
  `artifacts/glibe_runtime_tree.svg`、`dev/export_tree_svg.gleam`、`src/glibe.gleam`、
  `src/glibe/app/message.gleam`、`src/glibe/app/runtime.gleam`、
  `src/glibe/app/wire.gleam`、`src/glibe/binance/rest.gleam`、
  `src/glibe/live_feed.gleam`、`test/app_shape_test.gleam`、
  `test/binance_rest_test.gleam`、`test/publish_test.gleam`、`test/wire_test.gleam`。
  其中 `rest.gleam` / `binance_rest_test.gleam` 的差异只是父提交之后的格式重排，
  已由 `d29afd9` 正式落盘；其余是 owner 裁定丢弃的 closed `Msg`、wire 身份编码、
  `runtime`/`live_feed` 接线与 composition root 草稿。
- **定性**：**不是成果、不是备份、不是设计源、不是待合并补丁**。它是在 owner
  裁定"GUI 层完全丢弃"之前，我在没有正确方向时留下的未提交草稿。Phase 08 的
  代码基线是 `d29afd9` 上的干净工作树；重写只按 §1 的一手官方源、try_plushie
  的正确机制、owner 措辞与冻结 glib 领域层，不从这个 stash 取任何代码或概念。
- **禁止动作**：不得 `git stash pop` / `apply` / `branch`，不得 cherry-pick 其中任何
  hunk，不得把它当成"glibe 原有实现"来对照继承。唯一合法用途是**负面证据**：
  需要复盘错误时读它，然后继续按 §5 的裁决走。
- **正确动作**：以后看到 `f2340cf` 或该 stash 标题，保持隔离。Phase 08 完成前
  不恢复、不清理；收口后是否清除由 owner 决定，不自行 drop。
