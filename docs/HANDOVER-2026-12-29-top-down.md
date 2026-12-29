# HANDOVER — 2026-12-29：模型切换 kimi-k3.2-Flash，转向自上而下骨架重建（Phase 22）

> **新会话第一件事**：按 §4 的顺序读文件，然后直接执行 Phase 22 的任务。
> 本文是**交接与会话总结**；设计总纲与任务卡在
> **`.planning/phases/22-top-down-rebuild/22-00-MASTER-PLAN.md`**。

> **⚠ 关于 glib「冻结」的更正（owner 2026-12-29 当场纠正，已写进 RULINGS 末尾与总纲 §0）**：
> `glib` 的 `src/`、`.planning/`、**`docs/` 散文**都可能包含 owner 的指示，**都可以引用，不是禁用 `docs/`**。
> 冻结的真因是：① JavaScript target 环境下之前的 AI 受 JS/TS 影响，导致 Gleam 代码和设计走岔路；
> ② 没有采用 GDLTDD 流程 ⇒ 文档记录的 owner 设计与 AI 实际写的代码经常脱节、命名混乱。
> 所以纪律是 **文档与代码对照着读、核到 owner 原话**（R38/R42），不是不看文档。
> （owner 2026-11-20 逐字：*"你引用 glib 文档和代码都可以，因为他们已经冻结了"*。）

---

## 1. 会话脉络（这段时间发生了什么，按时间顺序）

1. **上午/凌晨：全局垃圾代码清理（21-07～21-08）与 R110（21-09）**
   - 前面几轮在清理局部垃圾：IB 五秒合成收敛为一个三参 `accumulate`（21-08-2）、Binance 解码改取构造子一次填字段（21-08-3）、
     注释引用修正（21-08-4）、已删符号残留 + `check-dead-symbols.sh` 机制与 R109（机制必须先变异测试证明会红，21-08-5）。
   - owner 给 law **R110**：*"如果你保存 archived_databar, 那么不仅idx有了，而且很多其他信息也不用去查询dict了"* /
     *"archived_databar 就是刚刚已经存入 databar_dict 的那个原来的 working_databar"* /
     *"when you need the previous databar indicators … you just use archived_databar to get it with 0 cost."*
   - 当批（21-09-1，`e5facc8`）删了 `desk_ingest.feed` 把 `archived_databar` 按 idx 查回 dict 的多余查表，立 R110。
   - 期间我犯了一次 **looping**（owner 两次点明同一事实，我还在反复核验别的文件），被 owner 批评 *"你是傻了？循环思考？"* 并因预算耗尽暂停。
     教训已记 **F12**：owner 给了答案/判据 ⇒ 直接把话变成判据去找命中点，**不重新论证 owner 的结论**。

2. **2026-12-29 晚：模型切换与工作方针调整（owner 本轮指令）**
   - owner 切换到 **kimi-k3.2-Flash**（"以后都以你为主；其他限时免费的模型仅用来做简单工作"）。
   - owner 判词（总纲 §0 有逐字全文）：之前的低智商 AI 在**整体布局没做好**时就开始了**局部 implementation**；
     要求：**现有实现先暂时保留 → 快速清理明显错误并在文档记清 → 自上而下 skeleton 搭建和 unit test 编写 → 自上而下实现 → 最后按处置结果处理现有实现**
     （采纳 / 部分采纳 / 替换 / 局部替换 / 移到过期代码目录 / 测试完成后删除废弃代码）。
   - **gl-center 规则修改（law R111）**：未来项目以 **BEAM** 为主，主用 **Gleam 与 Elixir**；Elixir 经测试 AI 不容易犯错，
     Gleam 对人类更清洁极简 ⇒ **Gleam 为主要语言**；本项目是 **Gleam + BEAM**；**glibe 开发成功就不再继续开发 exib**，
     否则根据本项目积累让 AI 用 **Elixir + BEAM** 开发 exib。

---

## 2. 本轮已经做完的事（全部已提交/可核）

### 2.1 代码清理（GDLTDD 测试与实现分开提交）

| 批次 | 内容 | Commit |
|---|---|---|
| **21-09-2 RED** | `test/fixture.gleam` 的 `timeframe_with(..)` 改忠实于生产（`archived_databar` = settled 中 `idx == working_databar.idx - 1` 的那根，无则 `None`）⇒ 旧测试 174 passed 不变；新增 2 条 RED（`archived_databar=None` 时 `sma` 与 `leaves` 不得查 dict 里的 `idx−1`）⇒ 实测 **`174 passed, 2 failures`** | `77ff0a5` |
| **21-09-2 GREEN** | 删 `sma.sma(..)` 的 `previous_mean` idx−1 查表 fallback、`timeframe.leaves(..)` 的 idx−1 查表 fallback（及撒谎注释）⇒ **`176 passed, no failures`** | `73ffb3d` |
| **空壳清退** | 根级 `src/glibe/account.gleam`（`pub type Account { Account }` 零字段零引用占位，且 `////` 虚构了 `broker.get_account` 读者）移 `deprecated/2026-12-29-placeholder-cleanup/`；`src/plushie_view/`、`src/plushie_update/`（各仅 0 字节 README）一并 `git mv` 移入同目录并 `rmdir` 空目录 ⇒ `src/` 现在只有 `glibe/` 和 `glibe.gleam` | 本轮清理 commit |

### 2.2 文档与注释的明显错误清理（R83：活动文档只写真实发生的事）

- `.planning/GDLTDD.md`：删掉"WAE 必须立即 0 warning"与基线 9 的自相矛盾（写明**基线 9 = 4 todo + 5 unused argument，全在 `ib/sourcebar.gleam` 的 SKELETON 函数**，目标最终 0）；
  P 指针从 `09-clean-up-vu` 改为 Phase 22 总纲；plan skill 写明用 `planning-and-task-breakdown`（`create-plans` 在 WorkBuddy 禁用）。
- `docs/PENDING_DECISIONS.md`：收敛到**真正待答的 2 项** —— **决策 C**（`closed` 由 provider 给还是用时钟，R33 张力）与
  **决策 E1**（`SmaSeries` 改名：`甲` = `MovingAverage` + 去前缀构造子 / `乙` = 保持 `SmaSeries` 不动；回一个字母即可）。
  已把关闭的决策 B（R95 已裁）和决策 D（合成归属已收敛落地）从活跃区删除、结论入 `RULINGS.md` 与 R.1 索引；
  决策 E 的旧陈述（说 `sma_value`/`set_sma_of` 还在）已按代码实况重写（它们早已删除，E2 归属已落 `bollinger.gleam`）。
- `README.md`（109 tests/plushie 目录等过时说法）、`.planning/BRIEF.md`（`create-plans` 约束）、
  `src/glibe/kdj.gleam` `////`（"K/D/J 从 idx−1 读缓存"的旧说法，实际已读 `archived_databar`）、
  `src/glibe/timeframe.gleam` `sourcebar_gate` `///`（"The gate reads its OWN field" 等乱句）均已改为正面真实陈述。
- **`src/` 内 7 处 owner `<**human: ...>` 批注一条未删**，全部登记在总纲 §6 台账（含现状事实与闭环任务号）。

### 2.3 gl-center 规则修改（in place，硬链接 inode 全部不变）

- 修改 4 份 canonical：
  1. `gl-center/README.md`：standing rule 1 重写（owner 2026-12-29 逐字 + 5 条规则 + exib 条件开关）；顺带修第 6 条旧的 `create-plans` 引用。
  2. `gl-center/AI-GLEAM-BEAM-WORKFLOW.md`（**硬链接 5 处，同一 inode `344050065`**，含本仓 `docs/AI-GLEAM-BEAM-WORKFLOW.md`）：
     §0 路线前提更新为 R111；§2.1/2.2 标注 `create-plans` 在 WorkBuddy 自带禁用声明（不加载）；新增 §2.3「WorkBuddy 中的落盘与自上而下计划顺序」。
  3. `gl-center/knowledge/SKILL.md`（= `~/.workbuddy/skills/gl-center/SKILL.md`，同 inode）：新增 `TARGET AND LANGUAGE CHOICE` 段并更新 frontmatter description。
  4. `gl-center/knowledge/elixir-document-led-tdd.SKILL.md`：顶部加 `exib` 条件开关 route note（同一 inode `350755701`）。
- gl-center repo commit：**`5a7a8d5`**。原地写回用 `cat tmp > target`，`stat` 核对 4 个 inode 与链接数全部未变，`cmp` 核对硬链接副本一致。
- **exib 仓库本身未碰**（它工作区里原本有 owner 的未提交改动；且 R111 规定 glibe 未失败前不推进 exib 实现）。

### 2.4 新总纲与计划落盘

- **总纲**：`.planning/phases/22-top-down-rebuild/22-00-MASTER-PLAN.md`
  - §0 起因与策略（保留现有实现、自上而下立骨架、最后处置）；
  - §1 渊源与 R111 路线；§2 当前实测基线；§3 概念与边界宪法（两个时代/两个部门/信号出处警戒）；
  - §4 **GDLTDD 在"已有 body 的代码"上的并存改造法**（不另起 `TimeframeV2` 平行名、不一把梭全改 todo 毁掉 176 个测试参照、测试与实现分 commit 测试在前）；
  - §5 **逐模块处置表**（28 个原模块与目录全覆盖，每格给六种处置档位之一与依据；初判，GD 步可凭编译器证据改判并记录 SUMMARY）；
  - §6 owner 7 处 `<**human:>` 批注台账；
  - §7 **Phase 22 原子任务序列 22-01～22-12**（含 Acceptance / Verification / Dependencies / Files / Size XS–M 与三个 Checkpoint，其中 Checkpoint B 停给 owner 看骨架）；
  - §8 风险与机制防线（F2/F4/R48/双写漂移/越界推 exib 等）。
- `.planning/ROADMAP.md` 已加 Phase 22 条目与 21-09-2 完成勾项；`docs/ISSUE-2026-12-27-global-cleanup.md` 已补 §16 并把 21-08 未完成局部批次并入 Phase 22。
- `docs/RULINGS.md`：追加 R110 落地补记（三处命中全清零，A 类"上一根查表"生产代码为 0，class B/C 保留位置写清）、决策 D 关闭记录（含 owner 11-30 后半句"标准 SourceBar 之间跨周期合成"与 IB 五秒门前合成不是一回事的辨析）、**R111** 全文。

---

## 3. 当前状态与验证数字（2026-12-29 本轮收尾实测）

- 分支 `some-list-to-dict`；`src/` **27 个 `.gleam`**（`src/glibe/` 下 26 + 根 `glibe.gleam`），`test/` **23 个 `.gleam`**。
- **`gleam test` = 176 passed, no failures**。
- 六门禁：`format --check` 0 · `check` 0 · `docs build` 0 · `export package-interface` 0 · `test` 全绿 ·
  **WAE 汇总 = 9（基线未变：4 todo + 5 unused argument，全在 `ib/sourcebar.gleam` SKELETON）**。
- 三机制：`check-split-types.sh` 绿（29 条已登记）· `check-dead-code.sh` 绿（34 条）· `check-dead-symbols.sh` 绿（无残留）。

---

## 4. 新会话怎么开始（读什么、先做什么）

### 阅读顺序（只读必要的，别全仓乱扫）
1. `docs/HANDOVER-2026-12-29-top-down.md`（本文）— 知道来龙去脉与本轮已做了什么；
2. `.planning/phases/22-top-down-rebuild/22-00-MASTER-PLAN.md` — **执行依据**（§4 方法 + §5 处置表 + §6 批注台账 + §7 任务卡）；
3. `.planning/GDLTDD.md`（已更新的基线与顺序）+ `.planning/ROADMAP.md` 的 Phase 22 段；
4. 执行到哪个任务，再读该任务点名的代码文件（**先 load `gl-center` skill 并按其协议读 `docs/gleam-thinking-core-to-memory.md`**；plan 用 `planning-and-task-breakdown`；**不要加载 `create-plans`**）。
   判 Gleam 行为前遵守 R104：只按 Gleam 官方规则实测，不拿 Erlang 推（`/.` 除零 = 0.0，无 NaN/Inf）。

### 第一个执行任务
从 **任务 22-01（守门机制：内层禁 provider import + 变异测试证明会红）** 开始，接着 **22-02（Signal 四态与价格把关原话核查）**、**22-03（文档对齐核验）**，
到 **Checkpoint A** 按总纲处置待 owner 项，再进 Phase 22 阶段 B 的空骨架搭建。

### 可直接粘贴到新会话的开场指令

> 继续 glibe（工作目录 `/Users/jk/gits/hub/tools_ib/glibe`，分支 `some-list-to-dict`）。
> 先读 `docs/HANDOVER-2026-12-29-top-down.md` 和 `.planning/phases/22-top-down-rebuild/22-00-MASTER-PLAN.md`（含逐模块处置表与 owner `<**human:>` 批注台账）。
> 工作方针按 owner 2026-12-29：现有实现暂时保留；自上而下 skeleton → unit test → 自上而下实现；最后按处置表处置旧实现（采纳/部分采纳/替换/局部替换/移入 deprecated/测试绿后删除）。
> 严格遵守 `.planning/GDLTDD.md` 六步与六门禁（WAE 基线 9，非 IB 骨架不许新增 warning）；测试与实现分开 commit、测试在前、及时 commit。
> 用 `planning-and-task-breakdown`（禁用 `create-plans`），Gleam 判断前加载 `gl-center` 并读 `docs/gleam-thinking-core-to-memory.md`。
> 从任务 22-01 开始按 Phase 22 总纲执行，已完成计划内工作不用逐项问我（遇到意外/危险或总纲 Checkpoint 处停下汇报）。
