# DCA 怎么做 = GDLTDD（Gleam Document Led TDD）

> owner 原话（R56，`docs/RULINGS.md:6280`）："GDLTDD是非常有效的，能限制AI的缺陷，
> 让他扬长避短，对你来说也是一样需要的，必须严格遵守，这样才能保证你精益求精更上层楼。"
> owner 原话（R56，`:6342`）："违反 gdltdd，结果正确是侥幸，迟早会出现重大且广泛的错误，
> 然后被迫丢弃重来。"

PDCA 的 **P（Plan）** = 当前 `.planning/phases/` 下未归档的 PLAN。**当前总纲（2026-12-29 起）**：
`.planning/phases/22-top-down-rebuild/22-00-MASTER-PLAN.md`（Phase 22 自上而下骨架重建与现有实现处置）。
21 系列（`21-07` / `21-08` / `21-09`）是此前自下而上的局部清理批次，已完成项保留，未完成项**并入 Phase 22
统一处置**，不再按旧批次表逐条推进。已废弃的 Phase 07/08 GUI 计划归档在 `deprecated/2026-11-27-vu-cleanup/planning/phases/`，不得执行。
P 阶段 plan skill = **`planning-and-task-breakdown`**（owner 2026-11-26 点名；`create-plans` 自带 WorkBuddy 禁用声明，**不加载**）。
它治理**模块内的工作顺序**（R81），不治理"body 属于哪个模块"——后者由 R50/R80 的
ownership 决定，在 P 阶段就定好。

## 开工前先核对工作树

`git status --short` 必须干净，`git stash list` 必须为空。Phase 07 的废弃草稿曾隔离在 stash
`f2340cf…`，已于 2026-11-27 从 stash 中删除（ISSUE §6 保留其历史记录）；任何阶段都不得
从它取代码或设计。当前起点（2026-12-29 22-03 核正）：分支 `some-list-to-dict`，`src/` 下 **27 个**
`.gleam`（`src/glibe/` 含子目录 26 个 + 入口 `src/glibe.gleam`），`test/` 下 23 个 `.gleam`，**176 passed**。

---

## 每个 task 的六步（缺一步就不叫 GDLTDD）

| 步 | 名字 | 具体动作 | 产物 / 门禁 |
|---|---|---|---|
| ① | **Doc（D 的一半）** | 在**代码文件内**写 `////` 模块文档（点名它实现的 `.planning` plan item）、每个 type 和 fn 的 `///` spec、写清 READS/WRITES 谁的值（R47） | `////`/`///` 齐全；`gleam docs build` 把它渲进 `package-interface.json`（编译器自己的 anti-drift） |
| ② | **Types** | 先把 closed set 写成 custom type（R13），标识符 wrap 成专有类型；写错误类型（每个业务失败一个 ctor）。`case` 不许 `_` 兜底自己的类型 | 只编译类型定义的探针 0 error |
| ③ | **Skeleton（D 的另一半）** | 所有 fn 写完整签名 + `todo as "<plan item> …"`；所有参数真正出现（不 bulk `_` 静音，R48） | `gleam check` 0 error；WAE 会报 Todo/unused——逐条读，不归类为"骨架预期" |
| ④ | **RED（C 的开始）** | 写 `test/*.gleam`：`assert` / `let assert` / 类型绑定 pin 形状。然后**真跑** `gleam test`，必须看到失败（todo crash 或断言红） | **截图/日志里的真实 RED 数字**（R56：没跑过 RED 的测试不算测试）。若事后才补测试，用变异测试补证：先备份干净源码，注入真缺陷后**自然时钟单次跑** `gleam test` 证明会红，恢复备份并 `diff` 字节一致，复测全绿（相邻变异间隔 >20s；**永不删 `build/` 或 `build/dev`**，不人为改未来/过去 mtime） |
| ⑤ | **GREEN（D 的完成）** | 一次只填一个 body → compile → 下一个。不让 body 跑在它的 `///` 前面；不写 catch-all | `gleam test` 全绿；WAE 不超过当前已登记基线（见下，22-10 起为 **11**），且本模块骨架 Todo 清零（IB SKELETON 与 R115 修订后的账户入口骨架均处置完后总 WAE = 0） |
| ⑥ | **Check + Act** | 六门禁全跑（见下）；真跑证据（get_tree 各层 shape 计数 + 交互）；把偏差/发现写进 `*-SUMMARY.md`，更新 ROADMAP / docs；一个 concern 一个 commit | `*-SUMMARY.md` 存在 = 该 plan 完成 |

## 六门禁（每个 plan 的 verification，固定、不可裁剪）

```sh
export PATH="/opt/homebrew/bin:$PATH"
gleam format --check src test          # 0
gleam check                            # 0 error
gleam test                             # 全绿，测试数 > 基线
gleam docs build                       # 0
gleam export package-interface         # 0，//// plan 路径全部解析
gleam build --warnings-as-errors       # 目标 0；IB 基线 = 8（见下）
```

**WAE 基线（22-08 GREEN 后核正：`broker_at` 已删，基线 9 → 8）**：IB 骨架基线 `8` 条 = **3 条 `Todo found` + 5 条 `Unused function argument`**，
全部在 **`src/glibe/ib/sourcebar.gleam`**（IB SKELETON 下载/订阅函数）。
原第 9 条 `src/glibe/desk.gleam` `broker_at` miss Todo 已在 22-08 随 `broker_at` 整函数删除（miss birth 由 `ingest_sourcebar` 的显式 `missing_broker` 承担，契约 §4）消项。
22-08 GREEN 实测总 WAE = **13** = IB 基线 **8** + `trading/price_filter.gleam` `check` 骨架 **2**（22-10 消）+ `trading/trading_management.gleam` `account_entry_applied` 骨架 **3**（R115.1 暂停至 22-13 裁定）。
22-10 GREEN（`0e936d5`）后实测总 WAE = **11** = IB 基线 **8** + `trading/trading_management.gleam` `account_entry_applied` 骨架 **3**（R115.1 暂停至 22-13）；`price_filter.check` 2 条骨架 WAE 已全部消项，非基线已裁定骨架 WAE 清零。
22-15 GREEN（`bddcf63`）后实测总 WAE 维持 **11**（L5 `src/view/` 三模块 Step B 的 21 条临时骨架 WAE 逐行 gap list 见 `22-15-SUMMARY.md` §3，GREEN 已全部清零；`main` 的 `todo` 也换成真实 `plushie.start` 体）。
22-16 GREEN（`ee06de4`）后实测总 WAE 维持 **11**（Step B `9801c0b` 的 2 条 `databar_feed_event` 临时骨架 WAE 在 GREEN 全部清零，见 `22-16-SUMMARY.md` §1）。
（历史：2026-12-29 22-03 时基线为 9 = 4 Todo + 5 Unused，含 `broker_at` 1 条。）
规则：
- **基线不是"期望"**：R48 禁止把 warning 归类为"骨架预期"后不再看；骨架阶段的 Todo 必须逐条读（每条 todo 是一个未填 body），
  填一个 body 消一条；非 IB SKELETON 的新 warning **一条都不允许无登记新增**。
  **Phase 22 骨架阶段显式例外口径（总纲 22-04 任务卡批准）**：新骨架 `todo` 会产生成对的 `Todo found` + `Unused function argument`，
  允许临时超过基线，但**每一条必须逐条写进该批 `*-SUMMARY.md` 的 gap list（file:line + 对应批次），严禁 `_` 批量静音**；
  行为 GREEN 阶段只减不增，到 Checkpoint C 后非基线骨架 warning 清零（`trading_management` 那 3 条按 R115.1 留待 22-13 API 研究裁定后消）。
- **既有 IB 8 条在 IB 骨架填完前允许存在**（与 issue §4/§9 的口径一致，修正本文件此前"WAE 必须立即 0"与基线的矛盾）；
  当 IB SKELETON 填完、上述非基线骨架全部落成 body 后，WAE 回到 **0**。
- 计数陷阱：`grep -cE "^(error|warning):"` 会把汇总行 `error: 9 warnings generated.` 多算 1 ⇒ 看编译器汇总行的数字。

**注意**（实测教训）：`gleam format` 会重排代码使行号失效——不用行号盲改，用 editor
exact-string replace / `ed` / `awk`（owner 2026-11-23）。`sed -i '' '…'` 在本机是
toybox，静默不生效；不用 Python 做文件操作。每次结果与预期不符（含变异测试或批量改文件后），
**严禁删 `build/` 或 `build/dev`、严禁人为 `touch -t` 造未来/过去时间戳**：先确认脚本已用 `set -e`
与 `bash` 执行、恢复源码后用 `diff` 核对字节一致、在自然时钟下隔秒重跑一次 `gleam test`（观察日志含 `Compiling glibe`）再判断。

## 历史验收（Phase 08，已废弃 2026-11-27）

以下验收只针对已删除的 VU 层，保留作 R82 的教训记录，**不是当前验收项**：`gleam run`
的 `LIVE seed` 日志、`gleam run -m export_tree_svg` 的 shape 计数、scoped `Move` 的
crosshair 0→3、`dashboard#` scope 路由回归。当前 glibe 无 app/view/renderer；六门禁
（上一节）与领域测试是唯一的验收。R82 的通用教训——"单测绿 ≠ 端到端有结果，断言要能
在机制失效时转红"——仍适用于领域测试。

## 提交纪律（GDLTDD 的 Act）

- **测试文件与实现文件不在同一 commit**（R56 §3）；测试 commit 在前，实现 commit 在后。
- 一个 concern 一个 commit；FF push 可，force/rewrite 必问。
- 已在同 commit 的，在 SUMMARY 里写明"补证"，不假装合规。
