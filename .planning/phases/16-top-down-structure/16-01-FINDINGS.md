# 16-01 FINDINGS — 变体 vs 独立的 GDLTDD 空框架实验（2026-12-07）

> 实验对象：provider 的 `Broker` / `Account` 形态。方法：owner 2026-12-07 逐字
> *"GDLTDD就是用来做这种复杂决策的…用空的框架去实验两种方案…很快就可以看出来哪一种更合理更正确"*。
> 隔离探针：`/tmp/glibe-shape-probe/{variant,separate}/`（Gleam 1.19.2，target erlang）。
> 真实字段取自 `src/glibe/binance/kline.gleam`（12 native 字段）与
> `src/glibe/ib/sourcebar.gleam`（8 官方字段）。只到 GDLTDD 步③骨架，不写 body。

## 实测结果（编译器原话，非推断）

> **补测（同日）**：初版只测 A/B 两案，A 里我把 `Account` 做成了 union 才判它违反 R85。
> 这是实验缺陷——Gleam 允许变体的同名字段**不同类型**，存在方案 C（混合）：一个 `Broker`
> variant type（满足 L5077 单 Dict），每个 variant 持有各自独立的 Account type（满足 R85）。
> 按"实测优先"补建 `/tmp/glibe-shape-probe/hybrid/` 并编译，结果并入下表。**结论因此修正**。

| 项 | 方案 A（变体 + union Account） | 方案 B（各 provider 独立 type + 模块） | 方案 C（混合：变体 Broker + 各自独立 Account） |
|---|---|---|---|
| `gleam check` | **exit 0** | **exit 0** | **exit 0**（骨架）；直读 `broker.accounts` 时 **exit 1** |
| `gleam build --warnings-as-errors` | exit 1，4 warnings（3 未用参数 + 1 Todo） | exit 1，6 warnings（4 未用参数 + 2 Todo） | exit 1（骨架 Todo/未用参数，同前逐条记） |
| L5077 单 `Dict(BrokerId, Broker)` | ✅ 成立 | ❌ 不成立——Desk 被迫改成 `binance:` / `ib:` 两字段 | ✅ 成立 |
| R85 账户不通用 | ❌ 违反——Account 做成 union | ✅ 满足 | ✅ 满足——各 variant 持独立 Account type |
| 读 `broker.accounts` | 可直读（统一 union type） | n/a（字段在各自 type） | ❌ **不可直读**：编译器 `Unknown record field`，*"not defined consistently across all variants"*；只有同型同位的 `.instruments` 可直读 |
| sourcebar 归一化入口 | 一个 `normalize_any` 接两种原生 bar | 各自 `binance_to_broker` / `ib_to_broker` | 各自归一化 |
| WAE 里的 Todo | 1 | 2 | 1 |

**编译器原话（方案 C 直读字段失败，`/tmp/probeC-field.out`）**：
> `error: Unknown record field` … *"The field you are trying to access is not defined
> consistently across all variants of this custom type. To fix this, ensure that all
> variants include the field with the same name, position, and type."*

这验证了 `gleam-core.md §3`：字段只有**在所有 variant 同名/同位置/同类型**时才可直接访问，
否则必须先 match variant。这是方案 C 的真实成本——不是我推断的，是编译器说的。

### 补测 2：R86"各自 folder"与变体的语言约束（gleam-core §1）

R86 判据 3 owner 逐字 *"BinanceBroker / IBBroker 在各自的 folder 里面定义"*；判据 1 引用
glib 设计源 `Binance | IB`（变体语法）。实测语言事实（gleam-core.md:57）：
**`extensible variants` 永久不存在** —— 一个 custom type 的所有 ctor 必须在同一文件、
同一 type 定义里；无法在 `binance/` 文件给 `broker.gleam` 的 `Broker` 加构造器。

因此方案 C 只能这样落地：
- `Broker` 的变体 ctor（`BinanceBroker` / `IBBroker`）**集中在 `broker.gleam`**（语言强制）；
- provider 专属的 **Account 类型落各自 folder**（`binance/account.gleam` / `ib/account.gleam`，
  满足 R85 判据 4 的"各自文件"）；
- 这与 R86 判据 3 的"Broker 定义落各自 folder"**有一处真实偏离**，原因是语言不允许，
  不是我偷懒。**记入 SUMMARY 给 owner 抽查**——若 owner 坚持 Broker 也分文件，则只能走
  方案 B（放弃 L5077 单 Dict），这是语言层面的二选一，无第三条路。

### 补测 3：方案 C 的实现成本（`/tmp/variant-api*.out`，编译器实测）

把方案 C 的读写函数写成探针，实测三条 Gleam 约束（都来自 gleam-core，编译器确认）：
1. **忽略字段的变体模式也必须写全或 `..`**：`IBBroker -> …` → `Incorrect arity`（期望 2 参数）。
2. **带标签构造器的变体，位置模式按声明顺序**：`IBBroker(accounts, ..)` 取到的是
   `instruments`（Symbol key），不是 accounts → `Type mismatch Symbol vs AccountId`；
   必须用标签模式 `IBBroker(accounts: accounts, ..)`。
3. **共同字段仍可直读**：`broker.instruments` 因两变体同名同位同型，✅ 可直接访问
   （与补测 1 的 `accounts` 不可直读形成对照，正是 gleam-core §3 的完整说明）。

**实现成本结论**：方案 C 的 `get_account`/`put_account` 必须按 provider 拆成
`get_binance_account`/`get_ib_account` 等（返回各自 Account type，非 provider 变体返回
`Error(Nil)`），且要 match variant。`desk.broker_at` 的 miss birth 需显式 provider 身份——
owner 原话未指定默认 provider，**不编造默认值**，把 provider 作为显式参数传入（R64：
值在拥有它的地方构造）。这是 16-02 第二增量的设计依据，不在此拍板别的。

WAE 的 Todo / 未用参数都是**骨架预期**，但按 `.planning/GDLTDD.md:27` 逐条记录，
不归类为"预期形状"就放过——它们将在填 body 时消除，不靠 bulk `_` 静音。

## 判据逐条（DESIGN §5，标推断，结果由实测给出）

1. **是否需 adapter/shim**：A 用一个 Dict 但需要把 Account 做成 union（见下）；
   B 不需 union 但 Desk 失去统一 Dict。**各有代价**。
2. **裸 String + parser + panic**：两方案都没有——身份是 wrap type（`BrokerId(Int)` 等），
   符合 gleam-core §2。平局。
3. **一文件一 ownership（R50）**：B 天然契合（provider 各自模块读写自己的 Dict）；
   A 把两个 provider 塞进一个 `broker` type，读写点会集中，弱化 ownership 边界。
   **B 更优**（推断）。
4. **调用点签名自然度**：B 的 `binance_to_broker(BinanceKline, BinanceBroker)` 与
   `kline.gleam` 现有 `to_sourcebar` 签名同构；A 的 `normalize_any` 要同时接两种
   原生 bar，是为迁就 union 而造的参数。**B 更自然**（推断）。

## 决定性 owner 逐字（不是我的偏好）

- **R85**（2026-12-01）：*"难道BinanceAccount以及她的若干变体，和IBAccount以及她的若干变体，
  两个账户可以通用？？？？"* → 答案**不通用**。方案 A 把 `Account` 做成
  `BinanceAccount | IBAccount` 的 union，正是 owner 否定的"通用账户"。
- **`kline.gleam:63` 的 owner R28 落码**：*"there is no union of providers and no
  generic raw bar here"* —— provider 层已明文拒绝 union。
- **S11**（2026-12-07）：变体与独立**都允许**，按实际情况定、不凭记忆。

## 结论（带 tradeoff，不掩盖）

三方案都 `gleam check` 0（骨架层），差别在**满足哪些 owner 逐字 + 代价**：

| 方案 | L5077 单 Dict | R85 账户独立 | 读 accounts 代价 |
|---|---|---|---|
| A 变体 + union Account | ✅ | ❌ 违反 | 低（但形状本身违规，淘汰） |
| B 全独立 | ❌ 违反 | ✅ | 低（各 type 内直读） |
| C 变体 Broker + 独立 Account | ✅ | ✅ | **高**：每次读需 match variant（编译器实测） |

- **A 淘汰**：union Account 直接违反 R85 逐字（*"两个账户可以通用？？？？"*）。
- **B vs C 是真实 tradeoff**：B 满足 R85 但放弃 L5077 单 Dict；C 两者都满足但
  每个 accounts 读/写都要先 match broker variant（编译器强制，无法直读）。
- **推荐（推断，非裁决）**：**方案 C**——它是唯一同时满足两条 owner 逐字的形状；
  match variant 的成本恰是"显式承认 provider 差异"的地点，与 R28 *"各自标准化"*
  一致，且这不是 O(n²)、不是 parser、不是抽象泄漏。B 的"放弃单 Dict"会偏离
  L5077 的 `you can imagine` 伪代码，代价更明确。
- **未替 owner 决定的**：C 里 `broker.accounts` 需 match variant 才能读写——
  这会改变 `broker.get_account`/`put_account` 的现有实现（当前是直读 `Broker.accounts`）。
  16-02 落骨架时按 C 走，并在 `///` 写明编译器约束；owner 抽查若偏好 B，改动集中在
  Desk 持有方式，不影响 provider 各自独立的账户类型（R85 在两案都守住）。

## 证据可追

- 探针源码：`/tmp/glibe-shape-probe/{variant,separate,hybrid}/src/*.gleam`
- 编译输出：`/tmp/probe{A,B,C}-{check,wae,field}.out`
- 真实字段源：`src/glibe/binance/kline.gleam:120-190`、`src/glibe/ib/sourcebar.gleam:80-120`
- 权威：`docs/EVIDENCE-INDEX-2026-12-07.md` §1/§4、`docs/RULINGS.md` R85/R86
