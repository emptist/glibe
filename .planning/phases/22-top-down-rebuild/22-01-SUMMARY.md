# 22-01 SUMMARY — 内层禁引 provider import 守门机制

完成：2026-12-29。机制 commit：`a5b28b3`。

## 交付

- `scripts/check-provider-boundary.sh`（一次 `awk` 扫完全部 27 个 `src/**/*.gleam`，`< /dev/null` 防空列表挂起，空扫描 exit 2 拒绝假绿）。
- 不用 `package-interface.json` 的原因：它只记录公开签名引用的模块，抓不到函数体内的私有 `import`。
- 规则：
  - `src/glibe/ib/**` 只许引 `glibe/ib/…`；`src/glibe/binance/**` 只许引 `glibe/binance/…`（禁跨 provider）；
  - 其余 `src/**` 一律禁引 `glibe/ib/…` 与 `glibe/binance/…`，唯一例外 = `src/glibe/broker.gleam` 可引两家的 `account`（R85）。

## 变异测试证据（R109）

干净树：exit 0（`PROVIDER-BOUNDARY: 内层零 provider import（扫描 27 个源文件）`）。
四处注入均 **exit 1** 且精确指到 `file:line: 原行`，注入后全部还原、`git status --short` 无源码残留：

| 注入位置 | 注入行 | 结果 |
|---|---|---|
| `src/glibe/timeframe.gleam` | `import glibe/ib/sourcebar` | exit 1（:112 命中） |
| `src/glibe/instrument.gleam` | `import glibe/binance/kline` | exit 1（:76 命中） |
| `src/glibe/broker.gleam`（有 `ib/account` 例外仍越界） | `import glibe/ib/sourcebar` | exit 1（:39 命中） |
| `src/glibe/binance/history.gleam`（跨 provider） | `import glibe/ib/sourcebar` | exit 1（:80 命中） |

三既有机制复核：`check-split-types.sh`（29）· `check-dead-code.sh`（34）· `check-dead-symbols.sh` 全绿。

## 闭环台账

- `instrument.gleam:1-7` 批注的「机制防复发」部分落地（批注原文按总纲 §6 保留）。
- 后续通用验证命令追加 `bash scripts/check-provider-boundary.sh`（已同步进 `22-00-MASTER-PLAN.md` §7）。
