# DCA 怎么做 = GDLTDD（Gleam Document Led TDD）

> owner 原话（R56，`docs/RULINGS.md:6280`）："GDLTDD是非常有效的，能限制AI的缺陷，
> 让他扬长避短，对你来说也是一样需要的，必须严格遵守，这样才能保证你精益求精更上层楼。"
> owner 原话（R56，`:6342`）："违反 gdltdd，结果正确是侥幸，迟早会出现重大且广泛的错误，
> 然后被迫丢弃重来。"

PDCA 的 **P（Plan）** = 当前 `.planning/phases/` 下未归档的 PLAN（现为 `09-clean-up-vu/`）。已废弃的 Phase 07/08 GUI 计划归档在 `deprecated/2026-11-27-vu-cleanup/planning/phases/`，不得执行。
**D（Do）→ C（Check）→ A（Act）** 不是三个抽象词，是下面这条每个 task 都必须走完的顺序。
它治理**模块内的工作顺序**（R81），不治理"body 属于哪个模块"——后者由 R50/R80 的
ownership 决定，在 P 阶段就定好。

## 开工前先核对工作树

`git status --short` 必须干净，`git stash list` 必须为空。Phase 07 的废弃草稿曾隔离在 stash
`f2340cf…`，已于 2026-11-27 从 stash 中删除（ISSUE §6 保留其历史记录）；任何阶段都不得
从它取代码或设计。当前起点是 VU 清理后的纯领域树（23 模块、109 passed）。

---

## 每个 task 的六步（缺一步就不叫 GDLTDD）

| 步 | 名字 | 具体动作 | 产物 / 门禁 |
|---|---|---|---|
| ① | **Doc（D 的一半）** | 在**代码文件内**写 `////` 模块文档（点名它实现的 `.planning` plan item）、每个 type 和 fn 的 `///` spec、写清 READS/WRITES 谁的值（R47） | `////`/`///` 齐全；`gleam docs build` 把它渲进 `package-interface.json`（编译器自己的 anti-drift） |
| ② | **Types** | 先把 closed set 写成 custom type（R13），标识符 wrap 成专有类型；写错误类型（每个业务失败一个 ctor）。`case` 不许 `_` 兜底自己的类型 | 只编译类型定义的探针 0 error |
| ③ | **Skeleton（D 的另一半）** | 所有 fn 写完整签名 + `todo as "<plan item> …"`；所有参数真正出现（不 bulk `_` 静音，R48） | `gleam check` 0 error；WAE 会报 Todo/unused——逐条读，不归类为"骨架预期" |
| ④ | **RED（C 的开始）** | 写 `test/*.gleam`：`assert` / `let assert` / 类型绑定 pin 形状。然后**真跑** `gleam test`，必须看到失败（todo crash 或断言红） | **截图/日志里的真实 RED 数字**（R56：没跑过 RED 的测试不算测试）。若事后才补测试，用变异测试补证：注入一个真缺陷、先 `rm -rf build/dev`、证明测试会红、还原、再 `rm -rf build/dev` |
| ⑤ | **GREEN（D 的完成）** | 一次只填一个 body → compile → 下一个。不让 body 跑在它的 `///` 前面；不写 catch-all | `gleam test` 全绿，`gleam build --warnings-as-errors` = 0 |
| ⑥ | **Check + Act** | 六门禁全跑（见下）；真跑证据（get_tree 各层 shape 计数 + 交互）；把偏差/发现写进 `*-SUMMARY.md`，更新 ROADMAP / docs；一个 concern 一个 commit | `*-SUMMARY.md` 存在 = 该 plan 完成 |

## 六门禁（每个 plan 的 verification，固定、不可裁剪）

```sh
export PATH="/opt/homebrew/bin:$PATH"
gleam format --check src test          # 0
gleam check                            # 0 error
gleam test                             # 全绿，测试数 > 基线
gleam docs build                       # 0
gleam export package-interface         # 0，//// plan 路径全部解析
gleam build --warnings-as-errors       # 0 warning（0 Todo + 0 unused）
```

**注意**（实测教训）：`gleam format` 会重排代码使行号失效——不用行号盲改，用 editor
exact-string replace / `ed` / `awk`（owner 2026-11-23）。`sed -i '' '…'` 在本机是
toybox，静默不生效；不用 Python 做文件操作。每次结果与预期不符，先
`rm -rf build/dev` 排除增量缓存，再怀疑代码。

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
