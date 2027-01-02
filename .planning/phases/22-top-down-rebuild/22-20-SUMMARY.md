# 22-20 SUMMARY — R121 BEAM `spawn` law 与 R120.4 `desk_runtime` 撤并（DONE 2027-01-02）

## 落地结论
- **R121（owner law）**：BEAM `process.spawn` 不禁止（禁的是 Node.js `spawn` 资源耗竭）；文档已清理「不 spawn 新进程」的误导性强调。
- **R120.4（评估自裁）**：`desk_runtime.gleam` 无单独成模块必要，已删除合并：
  - `src/glibe/desk.gleam`：`TimeframeSlotUpdate`（:84）、`MergeError`（:96）、`merge_timeframe`（:107）与 `Desk`/`put_broker` 同模块（`Desk` 纯更新同归属；只组合下层公开 `put_*`，非 R50 批的越层代劳）。
  - `src/glibe.gleam`：私有 `desk_loop`（:26）与 `main`（:38）同文件，`desk_loop` 在 `main` 进程内尾递归执行（R33 禁止把 actor 循环放 `desk.gleam`）。worker 只需 `import glibe/desk` 拿消息类型，不碰入口模块。

## 实测门禁
- `gleam test` **229 passed, no failures**；六门禁全过；WAE **11**；四个 `bash` 机制脚本全 0：G2 **34** / allowlist **35**、R107 **22**、DELETED-SYMBOLS 无残留、provider 边界 **31** 文件。
- `UNUSED-SYMBOLS.md` §2 **25 → 24**（`TimeframeSlotUpdate` 获跨模块引用移出，`MergeError` 留 §2 改行号），`DEBT-REGISTER.md` 索引同步。
- M1 变异在最终 `desk.gleam` 上跑出 **`226 passed, 3 failures`**（日志确认 `Compiling glibe` 真重编），恢复字节一致并 touch 重编后回 **`229 passed, no failures`**。
- 未触碰工作区既有的 `.gitignore` 未提交改动。

## 下一步
- 同前：L6 Timeframe worker 泵（BEAM `process.spawn`）与 `main` 启动接线，worker `import glibe/desk` 发送 `TimeframeSlotUpdate`。
