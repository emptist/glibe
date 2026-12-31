# 22-10 SUMMARY：price_filter.check 手动价格把关 RED→GREEN

## 1. 提交链（均已 push）

- PLAN：`eadefd3`（`22-10-PLAN.md`）。
- 纯测试 RED：`77e5084`（新增 `test/price_filter_test.gleam`，仅 `test/` 一个文件）。实测 `gleam test` = **`208 passed, 7 failures`**：7 个失败全部为 `todo` 崩溃于 `src/glibe/trading/price_filter.gleam:91`（日志中 7 行 `todo src/glibe/trading/price_filter.gleam:91`），其余 208 个测试全过。
  - 测试数说明：PLAN 原写 6 组场景，写测试时把 buy 与 sell 的上、下边界拆成独立小函数，共 7 个 `pub fn *_test()`，场景覆盖与 PLAN §3 完全相同（7 个全调 `check` 故 7 个 `todo` 崩溃）。
- 纯 `src/` GREEN：`0e936d5`（只改 `src/glibe/trading/price_filter.gleam` 一个文件）。

## 2. GREEN 实现与规则核对

`check` 体为两个穷尽 `case`（外层 `case request.side` 穷举 `PriceSideBuy` / `PriceSideSell` 两臂无 `_`，内层对布尔比较 `True`/`False` 两分支）：

- `PriceSideBuy`：`request.price <=. request.reference_cma *. { 1.0 +. request.tolerance }` 为 `True` ⇒ `PriceCheckSilent`，否则 `PriceCheckVoiceConfirmation`。
- PriceSideSell: when `price >=. reference_cma *. { 1.0 -. tolerance }` holds return `PriceCheckSilent`, else return `PriceCheckVoiceConfirmation`.

纯函数：不读 `Timeframe` / `Account` / `dict`，无 IO、无时钟、无 actor，不改请求价；参考 CMA 选线仍归调用方。同步把模块 `////` 中 `SKELETON ONLY` 与 `WRITES` 改为已填体事实（保留 R115.1：接手动下单路径待 22-13 之后）。

`docs/DEAD-CODE-ALLOWED.txt` **未改动**（按 PLAN 保留 `check` 行）：填掉 `todo` 字符串后，`check` 成为真实 G2 候选（G2 候选总数由 33 变 **34**），它恰在允许清单中，`check-dead-code.sh` 绿。

## 3. 门禁与四机制实测

- `gleam format --check src test`：通过。
- `gleam check`：0 error。
- `gleam test`：**215 passed, no failures**（22-09 GREEN 208 + 本批 7 新测试）。
- `gleam docs build`：通过。
- `gleam export package-interface`：退出码 0。
- `gleam build --warnings-as-errors`：**`error: 11 warnings generated.`**（较 13 消去 `price_filter` 的 1 Unused + 1 Todo 共 2 条）。
  - 剩余 **11 条** WAE 逐行核对位置：`src/glibe/ib/sourcebar.gleam` **8 条**（行 909, 910, 912, 919, 921, 977, 978, 980，IB SKELETON 基线）+ `src/glibe/trading/trading_management.gleam` **3 条**（行 76:30, 76:46 Unused 两参 + 77:3 Todo，`account_entry_applied` 按 R115.1 暂停挂账至 22-13）。
  - **已裁定落地的非基线骨架 WAE 全部清零**（符合总纲 R115 修订的 Checkpoint C 口径）；没有用 `_` 静音任何参数。
- 四机制全绿：`check-split-types.sh`（20 条）、`check-dead-code.sh`（34 候选 ⊆ 35 允许条目）、`check-dead-symbols.sh`、`check-provider-boundary.sh`。
- owner `<**human:` 批注：全 `src/` 共 **7 处**原字未动。

## 4. 变异测试（4 个全部精确打红，跨秒恢复，未删 build）

在 `src/glibe/trading/price_filter.gleam` 用 `cp` 备份与恢复，每次 `sleep 1.1` 后 `touch` 避开 mtime+size 缓存：

1. buy `<=.` 改 `<.`：`214 passed, 1 failures`，红于 `test/price_filter_test.gleam:34`（上边界等号点）。
2. buy `1.0 +. tolerance` 改 `1.0 -. tolerance`：`212 passed, 3 failures`（`test/price_filter_test.gleam:23`、`:34`、`:72`）。
3. sell `>=.` 改 `>.`：`213 passed, 2 failures`（`test/price_filter_test.gleam:52`、`:76`）。
4. sell 侧 `request.tolerance` 硬换成 `default_tolerance`：`214 passed, 1 failures`（`test/price_filter_test.gleam:76` 显式容差测试）。

全部恢复后 `diff` 确认与备份字节一致，复跑 `215 passed, no failures`。

## 5. 范围与挂账确认（R115.1）

- 未碰 `account_entry_applied` / `AccountEntry` body（留待 22-13 Binance API 研究裁定，对应 3 条 WAE 如实挂账）。
- 未在 `check` 中写死 `0.002`（只读 `request.tolerance`；`default_tolerance` 常量仅由调用方在 `PriceCheckRequest` 缺省构造时使用）。

## 6. 停点

**Checkpoint C 已到达**。按 owner 指令（计划内工作不逐项问，总纲 Checkpoint 处停下汇报）与总纲 Checkpoint C（R115 修订版）定义，在此停下交 owner 复核，不自行进入 Stage D（22-11a/b/c）或 22-13 交易研究编码。
