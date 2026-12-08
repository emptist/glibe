# 交易两路径：需要 owner 回答的五个具体问题（2026-12-08）

> 性质：`.planning/phases/16-top-down-structure/16-03-PLAN.md` 的**唯一阻塞点**。
> 按 owner 2026-12-07 *"不清楚的地方，专门文档问我"* 落文，不在会话里反复追问。
> 每条先写 owner 逐字 / 已有裁决（证据），再写我**不猜**的那一个问题。
> 未回答前：16-03 不动 `src/`；Phase 17（四条批注修复）、18（Signal 四态）照常推进。

---

## Q1 · 自动路径的终点是什么？

**证据**：L6375 逐字 *"Action itself is the same as Signal, but a different name"*；
L7182 逐字 *"Neither signal nor action is perfect, desk watches and decides"*；
L7536 逐字：1m Buy vs 1h Sell 时 *"the desk will decide what to do"*。

**问题**：自动路径是否**止于 `Signal`**（desk 直接消费分析链产出的 Signal，中间不再建新 type）？
还是 desk 之后另有一个"已裁决"的值（若是，它的名字与构造子是什么、归哪个文件）？
—— 我不会凭 `Action` 这个名字另造一个 type。

## Q2 · 手动命令的形状

**证据**：R11 + 2026-10-31 逐字：branch 的 `enter_bar` / `exit_bar` **就是**手动进出；
`manual_enter` / `manual_exit` **字段**已被否（R38）；UC-62 `manual … enter/exit points`。

**问题**：手动路径的输入就是 branch 上的这两个 bar（**不新建命令 type**），
还是需要独立的手动命令 type？若需要：构造子名、字段、以及它写在哪个文件？

## Q3 · 价格把关的"先拦住"落在哪个动作上？

**证据**：glib DESIGN §17.5/§17.6 `[user 2026-11-01]` 逐字：
*"价格过滤，是针对手工交易的…不仅声控 app 需要"*、
*"手工交易需要系统把关，不合适的命令，会被价格过滤修正，其实就是先拦住"*。

**问题**：价格检查不通过时，结果是
(a) 拒绝该命令（返回 `Result(_, PriceRejection)`）、
(b) 把命令**修正**成另一个值、还是
(c) 只做标记仍交 desk 裁决？
这个检查函数归在 `desk` / `account` / 独立 price 模块中的哪一处？

## Q4 · 两条路径与 Account 的写入关系

**证据**：16-01 编译器实测结论 C：`Broker` 变体持各自 provider 的 Account type；
`get_binance_account` / `get_ib_account` 已落码（`594dabb`）。
L7171-7172（参考层）：`Broker/Account = trading management`。

**问题**：自动与手动两条路径是否**都写入同一 provider Account**？
还是手动路径另有独立入口（例如不经过 Account，只写回 bar）？

## Q5 · `Order` / `Fill` / `Execution` 是否采纳

**证据**：这三个词出自对方总结（L6387 / extract §3 3.1），**owner 未逐字采纳**，
已记入 `docs/DESIGN-2026-12-07-top-down-app-structure.md` §1 参考层 R3。

**问题**：是否把这三个词作为正式 type 名落地？
若不采纳，执行反馈这一层**目前是否根本不需要建 type**（保持空架子到有逐字依据为止）？

---

## 我不会做的事（等答复期间）

- 不造 `Order` / `Fill` / `Execution` / `MaStrategy` / `MacdStrategy`（R3 参考层，L6375 逐字否）。
- 不往 `Timeframe` 加 `manual_enter` / `manual_exit`（2026-10-31 逐字否）。
- 不把"desk 裁决"当成削减 Signal 构造子的理由（四态已定，Phase 18）。
- 不因为等待就停在原地：Phase 17 的 G1–G3 有 owner 逐字批注，按 GDLTDD 连续推进。
