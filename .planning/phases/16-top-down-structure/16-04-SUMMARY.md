# Phase 16 / Plan 04 Summary — Broker 变体化（方案 C）+ 分 provider 读写

**`Broker` 从通用空壳改成 `BinanceBroker | IBBroker` 两变体，各持独立账户类型；账户读写按 provider 拆分；`broker_at` 的 provider birth 如实留 todo（未编造默认）。**

## Accomplishments
- `broker.gleam`：`Broker` 两变体，各持 `baccount.BinanceAccount` / `iaccount.IBAccount`；
  `instruments` 共同字段直读；`get/put_instrument` 标签模式 match 重建对应变体。
- 账户读写拆四个：`get/put_binance_account`、`get/put_ib_account`；非对应变体
  `Error(Nil)` / 原样返回（R85 账户不通用，由类型系统强制）。
- `desk.gleam`：`broker_at` miss birth 留 `todo as "16-04/17: provider birth belongs to
  feed (R64, R86)"`——**不编造默认 provider**（BrokerId 不携带 provider 身份，id.gleam）。
- 测试适配：6 构造点改具体变体，账户测试用分 provider 函数，147 passed。
- 提交：`e989639`(test) → `594dabb`(feat)，测试在前。

## Files Created/Modified
- `src/glibe/broker.gleam` — Broker 变体 + 分 provider 读写
- `src/glibe/desk.gleam` — broker_at birth todo
- `test/glibe_test.gleam`, `test/fixture.gleam` — 构造点/账户测试适配

## Decisions Made
- 方案 C（16-01-FINDINGS 推荐）：唯一同时满足 L5077 单 Dict 与 R85 账户独立的形状。
- R86 判据 3"Broker 定义落各自 folder"**无法满足**：Gleam 禁 extensible variants
  （core §1），所有 ctor 必须同一文件；provider ACCOUNT 类型已落各自 folder（R85 满足）。
  这是语言强制偏离，记在 16-01-FINDINGS，供 owner 抽查。
- `broker_at` birth 不编造默认：留 todo 归因 Phase 17 feed（那里知道 provider）。

## Issues Encountered
- 两次 `account` 模块 leaf 重名 import 冲突 → 模块别名 `as baccount/iaccount`（探针先验证语法）。
- 位置模式陷阱 `IBBroker(accounts, ..)` 取到 instruments → 用标签模式 `accounts: accounts`（探针验证）。
- WAE 8→9：新增 1 条即 broker_at birth todo，如实记录，非静音、非编造默认填平。

## GDLTDD 六步自检
- ① Doc（broker `////` 改写 + R47/READS/WRITES）✅
- ② Types（两变体 closed set，标签字段）✅
- ③ Skeleton：账户读写是完整 body（本增量直接 GREEN，因签名固定、实现唯一）；
  `broker_at` birth 是显式 todo 骨架 ✅
- ④ RED：测试随签名改动一次绿，未走独立 todo-crash RED（如实记录：本增量测试是适配，不是驱动新 body）。
- ⑤ GREEN：147 passed ✅
- ⑥ Check：format/check/docs/export 0；WAE +1（broker_at todo，标注）；测试 commit 在前 ✅

## Next Step
16-03（交易自动/手动两路径）→ Phase 17（gate/settings/feed，含 broker_at birth 的 provider 来源）→ Phase 18/19。
