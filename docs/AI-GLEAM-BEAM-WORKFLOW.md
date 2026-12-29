# AI Gleam+BEAM 编程项目工作流

Canonical: `gl-center/AI-GLEAM-BEAM-WORKFLOW.md`（gl-center repo 根目录，与 `README.md` 平级）。

> **单一文件协议**：本文件用文件级硬链接（`ln`，无 `-s`）消费；canonical 在 gl-center，
> 谁用谁链接，编辑必须 in place，`stat -f '%i %l'` 验证同一 inode。禁目录链接、禁 symlink。
> 已知硬链接位置见文末 §6。README 六要点第 3 条只引用本文件，不复述对照表。

## 0. 适用范围与路线前提

**BEAM 为唯一运行时归宿**（Gleam `target = "erlang"` 或 Elixir/Erlang；不引入 JS/webclient/手写 `.erl`/`.mjs`）。
长期根据（owner 2026-11-21 逐字）：*"我用了几十年时间，从Smalltalk出发，归宿到BEAM，以后不会再变化了。"*
（`glibe/README.md:43-45`、`glib/docs/RULINGS.md:5757`）

**语言分工（owner 2026-12-29 裁定，逐字）**：

> *"我未来的项目都会以BEAM为主，主要采用Gleam和Elixir语言，其中Elixir语言经测试AI不容易犯错误，Gleam对人类来说更清洁极简，为主要语言。本项目是Gleam语言+Beam版。以此为主。如果能开发成功，就不在继续开发exib，否则会根据本项目积累，让AI开发exib，用Elixir语言+BEAM开发。"*

落到本工作流：
- **产品/领域代码主语言 = Gleam**（对人类更清洁极简）；**当前主线项目 = glibe（Gleam + BEAM）**。
- **Elixir 的角色**：① AI 写 Elixir 经 owner 测试**不容易犯错** ⇒ glibe 若未成功，备用产品 `exib` 改用 **Elixir + BEAM** 由 AI 按 glibe 的积累开发；② 程序化工具可用 Elixir（2026-12-18 裁决，方法 EDLTDD）。
- **`exib` 条件开关**：glibe 成 ⇒ **停 `exib`**；glibe 败 ⇒ **才**基于 glibe 积累开发 `exib`（Elixir + BEAM + EDLTDD）。在 glibe 成功之前，不在 `exib` 仓库推进实现。
- DCA 方法按语言选：**Gleam 项目用 GDLTDD，Elixir 项目用 EDLTDD**（两者同源，见 §3）。

## 1. 总览：PDCA → 与两个 skill 的分工

PDCA 的 P（Plan）在前，DCA（Do/Check/Act）在后；PDCA 不是口号，两个 skill 直接对应：
P 阶段用 plan skill `planning-and-task-breakdown`（owner 2026-11-26 点名，见六要点第 3 条），
DCA 阶段用 GDLTDD skill `gleam-document-led-tdd`。两者都要经常维护：有新经验追加到各自
canonical 文件（gl-center README §2/§5 in-place 规则），不另造平行版本。

一句话分工：**P 把工作拆成依赖有序、可验证的任务；DCA 用文档驱动的 RED→GREEN 把每个任务落地。**

## 2. P — 制定计划

### 2.1 两个 plan skill 对照表（唯一一份，README 不再复制）

| 维度 | `planning-and-task-breakdown` | `create-plans` |
|---|---|---|
| 定位 | owner 点名的 plan skill；任务拆解 | 计划即 prompt + 执行纪律 |
| 体量 | 单文件 224 行 | 489 行 SKILL + 10 refs + 8 templates + 11 workflows |
| 强项 | 依赖图定序、垂直切片、每任务 Acceptance/Verify/Deps/Files/Scope、每 2-3 task checkpoint、XS–XL 定尺寸、red flags + 开工清单 | files/action/verify/done 四要素（action 写"做什么+避免什么+为什么"）、2-3 task/context 50% 原子性、偏差 5 规则、BRIEF→ROADMAP→PLAN→SUMMARY 层级 |
| 计划落盘/执行纪律 | 不管 | 管（PLAN.md IS the prompt） |
| 本机实测缺口 | 无 | `~/.claude/skills/expertise/` 不存在、`/run-plan` 命令不存在、3 个 reference 文件缺失 —— 不得依赖 |
| 选用 | **WorkBuddy / 多 agent 环境的默认 plan skill**：拆依赖有序、可垂直切片的原子任务，定验收/验证/依赖/文件/尺寸 | **WorkBuddy 中禁用**（见 §2.3）：该 SKILL.md 顶部自带 owner 2026-12-21 的 SCOPE WARNING（"DO NOT USE in WorkBuddy / multi-agent environments"）；单人单机 Claude Code 环境外不选用 |

证据（行号来自各自 SKILL.md，实测 2026-11-26）：

- `planning-and-task-breakdown`：plan mode 只读不写码（`:24-33`）、依赖图自底向上（`:35-55`）、
  垂直切片（`:57-77`）、每任务 Acceptance/Verification/Dependencies/Files/Scope（`:79-104`）、
  每 2-3 task 一个 checkpoint 且高风险早做（`:106-123`）、XS–XL 定尺寸（`:125-141`）、
  red flags 与开工前 verification 清单（`:205-223`）。它不管计划怎么落盘、不管执行纪律。
- `create-plans`：PLAN.md 本身就是执行提示词（`:14-25`）、task 四要素 files/action/verify/done、
  action 写清做什么+避免什么+为什么（`references/plan-format.md` 的 `task_anatomy`）、
  "2-3 task / context 50% 上限"原子性（`:27-53`、`references/scope-estimation.md`）、
  偏差 5 规则（`:76-94`）、BRIEF→ROADMAP→RESEARCH→PLAN→SUMMARY 层级（`:377-400`）。
  本机实测缺口如上表，**不要依赖**这些能力，缺就 graceful degradation。

### 2.2 怎样算"计划严密但不啰嗦"

- 两者不互斥（**仅限允许使用 `create-plans` 的单机 Claude Code 环境**）；
  在 WorkBuddy 中只用 `planning-and-task-breakdown` 拆任务 + 定验收/依赖/尺寸，
  落盘格式直接沿用项目已有的 `.planning/` 目录结构（`ROADMAP.md` + `phases/NN-name/NN-MM-PLAN.md`），
  不需要加载 `create-plans`（见 §2.3）。
- **计划只写"做什么、按什么顺序、怎么验证完成"**。详细的代码形状、类型、每个 `///` 契约、
  算法与边界，不在计划里预写 —— 那些交给 DCA 的 GD 步在模块 `////`/`///` 里落地，
  避免计划与 GD 双写漂移。
- 开工前逐条对照 red flags / verification 清单（planning-and-task-breakdown `:205-223`）；
  每个任务必须可验收、可验证，任务粒度遵守 XS–XL，超尺寸就再拆。

## 2.3 补充（实测 2026-12-29，glibe 自上而下重建）：WorkBuddy 中的落盘与顺序

1. **`create-plans` 在 WorkBuddy 不加载**：它自己的 SKILL.md 顶部有 SCOPE WARNING 写着
   "DO NOT USE in WorkBuddy"，并指定用环境原生 skill（即 `planning-and-task-breakdown`）。
   若项目记忆或 `.planning/BRIEF.md` 里还写着"动 `.planning` 前先 load `create-plans`"，
   以该禁用声明与 owner 2026-11-26 点名（plan skill = `planning-and-task-breakdown`）为准。
   项目既有的 `.planning/` 目录**继续沿用**（不改成 `docs/planning/`），避免路径漂移。
2. **自上而下的计划顺序（不是自下而上改函数）**：
   ① 概念体系与名字（owner 逐字出处，三级以上分清楚：系统周期 / 系统 bar / provider bar）→
   ② 顶层 type 树与归属（谁持有谁、哪一层读写哪一层，R20/R37/R50/R80）→
   ③ 顶层入口与管道形状（subject 在前、返回同一 subject、事实走字段不走 tuple，R40/R41/R95）→
   ④ 模块级 `////`/`///` + 类型 + 完整签名 + `todo as` **空骨架**（GDLTDD 步①②③，不写 body）→
   ⑤ 编译器 gap list + 反向走 import 补齐上游类型 →
   ⑥ **空架子形状测试**（只绑函数引用到显式类型，不调用 `todo`，让编译器当裁判）→
   ⑦ **现有实现处置表**（逐模块判：采纳 / 部分采纳 / 替换 / 局部替换 / 移入 `deprecated/` / 测试绿后删废弃代码）→
   ⑧ 才进 RED → 自顶向下逐体填 GREEN。
3. **计划里不预写 type 字段和函数签名**：字段/签名/边界是 GD 步写进模块 `////`/`///` 的契约；
   计划写它们会造成双写漂移（owner 已在 R46 `TimeframeSettings` 上付过一次学费）。

## 3. DCA — 文档驱动执行（Do / Check / Act）

DCA 用 **GDLTDD skill `gleam-document-led-tdd`**（owner 口称 "gdltdd"）。

**DCA 的 skill 按语言分**：Gleam 项目用 **GDLTDD**（`gleam-document-led-tdd`），
Elixir 项目用 **EDLTDD**（`elixir-document-led-tdd`）。两者同源——EDLTDD 是从 GDLTDD
改写出的 Elixir 版本，按 Elixir 的语言特性重述了 gap list、`@spec` 非编译器强制、
`@behaviour` 骨架等差异，并补充了 BEAM 并发（进程边界、类型化消息、纯核/薄壳）
与"参数传整值、不做数字游戏"两条 Elixir 专属规则。canonical 分别是
`gl-center/knowledge/gleam-document-led-tdd.SKILL.md` 与
`gl-center/knowledge/elixir-document-led-tdd.SKILL.md`，同样以**文件级硬链接**消费、
**in place** 编辑（`stat -f '%i %l'` 核对同一 inode），不另造平行版本。

owner 2026-12-18 逐字：*"以后，你可以试试用Elixir写全部用到的程序化工具。同样采用
document led TDD做法，不过要在 gl-center gleam版本基础上做适合Elixir语言的改版。"*


- **GDLTDD skill 文档 URL**：
  - WorkBuddy 资料库（跨机器可访问）：`https://www.workbuddy.cn/space/d/8q0gSx7OQ0bHXVxRlL4Iuw`
  - canonical：`gl-center/knowledge/gleam-document-led-tdd.SKILL.md`
    （与 WorkBuddy skill `gleam-document-led-tdd` 的 `SKILL.md` 是同一 inode `341913160`，
    见 gl-center README §2 "The gdltdd skill, shared 2026-11-19"）。
- 该 skill 是**单文件完整 skill**：合法 SKILL.md frontmatter + 正文，无需 `references/` 树。
- Owner 逐字原话与 DCA 六步见 `glibe/.planning/GDLTDD.md:1-8,15-25`。
- **G/D 步**：GD = Gleam Documentation，即每个模块的 `////`（模块级，点名 `.planning` 计划项）
  与 `///`（每个类型/函数项）。先描述再写骨架、测试 RED、逐体 GREEN；详细的类型契约、
  算法与边界在这一步落地，而不是在 P 的计划里。
- **六门禁**固定：format / check / test / docs / export / `--warnings-as-errors`（WAE），
  均以 0 为通过；真跑证据 + SUMMARY 收口。
- 维护：GDLTDD 新经验追加进上面那个 canonical 文件（in place），不另造平行版本。

## 4. 与其他长期规则的关系

本工作流是 gl-center README「Owner standing rules for AI developers」standing rules（第 1–7 条）的执行展开：
第 1 条（BEAM 归宿 + Gleam 主语言 / Elixir 角色 + exib 条件开关）→ §0；第 2 条（持续学习总结 Gleam/BEAM）→ 知识中心与 skill 维护；
第 3 条（PDCA + 两 skill）→ §1–§3；第 4 条（硬链接）→ §6；第 5/6 条（try_plushie 实验室边界、
发现问题按 PDCA 修正）→ 仅适用于 plushie 相关技术，不把交易/分析纳入借鉴。

## 5. 记忆中的指向（URL）

用户级记忆 `~/.workbuddy/user-96be3382-fb14-490e-a678-7d1784ccb195-personal/MEMORY.md`
与项目记忆均保存本文件 URL，便于跨会话加载：

- 本工作流 WorkBuddy 资料库 URL（跨机器可访问）：`https://www.workbuddy.cn/space/d/4euNHm6siJkJIdsRpM2BWg`
- 本工作流 canonical：`gl-center/AI-GLEAM-BEAM-WORKFLOW.md`（GitHub repo `gl-center`）
- GDLTDD skill 文档资料库 URL：`https://www.workbuddy.cn/space/d/8q0gSx7OQ0bHXVxRlL4Iuw`
- GDLTDD skill 文档 canonical：`gl-center/knowledge/gleam-document-led-tdd.SKILL.md`

注意：资料库是上传时的快照，本地 canonical 才是权威（一处改处处改）；
新经验先改本地 canonical 文件，再视需要重新上传到资料库更新快照。

## 6. 硬链接位置（同一 inode）

Canonical 在 gl-center 根目录；以下为 `ln` 文件级硬链接（无 `-s`），编辑任一处即改同一 inode。
每次新增后用 `stat -f '%N | inode=%i | links=%l'` 核对 inode 与链接数一致。

- `gl-center/AI-GLEAM-BEAM-WORKFLOW.md`（canonical）
- `~/.workbuddy/skills/gl-center/references/ai-gleam-beam-workflow.md`（AI 加载 gl-center skill 的入口）
- `glibe/docs/AI-GLEAM-BEAM-WORKFLOW.md`（glibe 项目 docs）
