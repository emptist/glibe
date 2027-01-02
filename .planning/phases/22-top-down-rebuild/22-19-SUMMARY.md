# 22-19 SUMMARY — R120.3 根 `Desk` 生成/更新落点复核与 `src/desk_runtime.gleam` 拆分（DONE 2027-01-02）

> **后续修订注记（22-20 / R120.4）**：本批短暂拆出的 `src/desk_runtime.gleam` 已于同日 22-20 经 owner 提问复核后合并回 `src/glibe/desk.gleam`（`TimeframeSlotUpdate`/`MergeError`/`merge_timeframe`），私有 `desk_loop` 放回 `src/glibe.gleam` 紧邻 `main`。本文保留作历史过程记录，当前模块结构以 R120.4 为准。

## 结论（详见 `docs/RULINGS.md` R120.3）
- **保留（合适）**：唯一根 `Desk` 在 `main` 进程作局部循环状态持有并串行合并（R120.1 owner 核心直觉正确）。`main` 直接调用 `desk_runtime.desk_loop`（普通函数调用尾递归、不 spawn 新进程），`desk` 在 `main` 栈上、收 `main` 邮箱。
- **修正（不合适的三处）**：
  1. `TimeframeSlotUpdate` 消息类型原先放在 `glibe` 入口模块内 ⇒ 下一批 worker 发消息必须 `import glibe`，与 `main` spawn worker import worker 形成反向依赖 ⇒ 迁到 `src/desk_runtime.gleam`。
  2. 跨层 spine 写回 `merge_timeframe` 与合并循环 `desk_loop` 一并迁出 `glibe.gleam` 模块体；`glibe.gleam` 只剩薄 `main`（构造初始 `Desk` + `new_subject` + 调 `desk_runtime.desk_loop`）。
  3. **明确未采用**「挪进 `desk.gleam`」方案：核 R50 原文（`docs/RULINGS.md:2624/2631`）禁 `Desk` 模块函数下钻 `Timeframe`，`desk.gleam` 保持只有 `get_broker`/`put_broker` 零改动。

## 变更与实测
- 新增 `src/desk_runtime.gleam`（模块 `desk_runtime`，组合根运行时层）；重写薄入口 `src/glibe.gleam`（`main` 在 `:26`）；`test/glibe/desk_commit_test.gleam` 仅机械改 import 与调用限定名 `desk_runtime.merge_timeframe`，断言零改动（纯归属重构，无行为变更）。
- 六门禁：`format --check` / `check` / `test` / `docs build` / `export package-interface` 全 0，`--warnings-as-errors` 恰为基线 **11** 条警告。
- `gleam test` = **229 passed, no failures**；四个 `bash scripts/check-*.sh` 全 EXIT 0：G2 **34** / allowlist **35**、R107 **22**、DELETED-SYMBOLS 无残留、provider 边界 **32** 文件（+1 新模块）0 违规。
- R56 变异补证：M1（`merge_timeframe` 返回 `Ok(desk)`）在新模块上跑出 **`226 passed, 3 failures`**；恢复 `diff` 字节一致后按当前时间 `touch` 源文件并确认 `Compiling glibe` 真重编，复测 **`229 passed, no failures`**（记录坑：`cp` 恢复 mtime 不变会让 Gleam 跳过重编）。
- 未触碰工作区既有的未提交 `.gitignore`（`.crush/`）修改。

## 下一步（已写入 STATE）
- L6 Timeframe worker 泵与 `main` 启动接线：启动 `put_broker` 预注册 `Broker`、spawn worker 传 `updates` Subject、闭包捕获 Plushie `Instance` 构造 `emit`；worker 现在可安全 `import desk_runtime` 引用 `TimeframeSlotUpdate` 而不碰根入口模块。接上后 `sourcebar_gate`/`sourcebar_ingested` 获得真实 `src/` 读者退出 G2。
