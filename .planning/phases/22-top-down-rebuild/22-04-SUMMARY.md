# 22-04 SUMMARY — `Action` 四态与交易部门纯骨架（22-04 完成，待 Checkpoint B 与 22-05 一起呈 owner）

日期：2026-12-30。总纲任务 22-04。前置输入：22-02 契约稿 + **R112 / R112 补正**（S1=`Action` 四态；S2=`Buy/Hold` 上一根 ⇒ `Hold`，否则 `Watch`，第一根 `Watch`）。

## 1. Commits（`src` 骨架与 `test` 形状测试分开）

- `src` 骨架 + 机制登记 + 22-04-PLAN：`3249f64`（`src/glibe/action.gleam`、`src/glibe/trading/price_filter.gleam`、`src/glibe/trading/trading_management.gleam` 全新建，`docs/DEAD-CODE-ALLOWED.txt`、`docs/DEBT-REGISTER.md` §5 同步登记）。
- `test` 形状测试（只含 `test/`）：`dca3146`（`test/trading_skeleton_shape_test.gleam`，4 个测试，零 `todo` 调用）。
- 顺序说明：GDLTDD 骨架期形状测试须引用已存在的模块才能编译，故骨架 `src` commit 在前、形状 `test` commit 在后，**每个 commit 都独立编译通过**；真正行为 RED（22-06 / 22-10）严格测试 commit 在前、填体 `src` commit 在后。

## 2. 验收与门禁实测

- `gleam check` = **0 error**；`gleam docs build` = 0；`gleam export package-interface --out /tmp/glibe-iface.json` = 0。
- `package-interface.json` 用 `jq` 逐一核过：三个新模块的 `documentation` 非空，全部 4 个新函数、全部 6 个新 type 的 `documentation` 均非空（0 个缺失）。
- `gleam test` = **180 passed, no failures**（原 176 + 新增 4 形状测试；无旧测试改动、无手算期望改动）。
- `gleam format --check src test` = 0；四个机制脚本全绿（R107 29 条、G2 33 个候选全部已登记、DELETED-SYMBOLS 0 残留、PROVIDER-BOUNDARY 0 违规）。
- WAE：从基线 **9** 变为 **18** = 基线 9 + 本批骨架 **9**（4 `Todo found` + 5 `Unused function argument`）。**未用任何 `_` 静音参数**（R48），逐条登记见 §3 gap list。

## 3. 骨架 WAE gap list（逐条登记，填体时划掉；文件:行号对应 `3249f64` 快照）

| # | 文件:行 | 类别 | 参数/位置 | 对应 plan item / 消除批次 |
|---|---|---|---|---|
| 1 | `src/glibe/action.gleam:59` | Unused function argument | `action` in `to_string` | 22-06 `Action` codec GREEN |
| 2 | `src/glibe/action.gleam:60` | Todo found | `to_string` body | 22-06 `Action` codec GREEN |
| 3 | `src/glibe/action.gleam:65` | Unused function argument | `word` in `from_string` | 22-06 `Action` codec GREEN |
| 4 | `src/glibe/action.gleam:66` | Todo found | `from_string` body | 22-06 `Action` codec GREEN |
| 5 | `src/glibe/trading/price_filter.gleam:90` | Unused function argument | `request` in `check` | 22-10 价格过滤 RED→GREEN |
| 6 | `src/glibe/trading/price_filter.gleam:91` | Todo found | `check` body | 22-10 价格过滤 RED→GREEN |
| 7 | `src/glibe/trading/trading_management.gleam:76` | Unused function argument | `broker` in `account_entry_applied` | 22-10 交易管理 RED→GREEN（依赖 Checkpoint B 账户字段裁决） |
| 8 | `src/glibe/trading/trading_management.gleam:76` | Unused function argument | `entry` in `account_entry_applied` | 同上 |
| 9 | `src/glibe/trading/trading_management.gleam:77` | Todo found | `account_entry_applied` body | 同上 |

基线既有 9 条不变（IB 文件 8 条 + `desk.gleam` `broker_at` miss 1 条）。

## 4. 骨架期自我审查（R43 回读与 R47 三问，非事后粉饰）

1. **为什么 `Action` 不放 `trading/` 下而放 `src/glibe/action.gleam`**：owner S1 原话给了归属理由——`signal属于 trading phase, this is analysis phase, action is telling what action will the strategy will take`。`Action` 是分析部门策略步写在 bar 上的结果（与 `leaf`/`branch`/`move` 同级平铺），`trading/` 只放 `Broker ▸ Account` 侧消费它的交易管理部门。
2. **`price_filter.check` 只收 1 个 record 参数**：把 `side/price/reference_cma/tolerance` 放进 `PriceCheckRequest`（4 字段 record，有真实消费者 `check` 与 22-10 测试，非 R46 空壳），`check` 只有 **1 个参数**，因此 **R107 拆骨脚本 0 新增登记**，也没有裸 Int 游戏。
3. **`PriceSide` 用 R21 前缀构造子 `PriceSideBuy/PriceSideSell`**：避免与 `Action` 的裸构造子 `Buy/Sell` 在同一调用点撞名或混用；`PriceSide` 闭集使 `Hold/Watch` **在类型上无法传给价格检查**（type-reflex：错误值构造不出来）。
4. **价格过滤只返回两态纯裁决**：不发音、不读写账户、不选参考均线（选线归调用侧；owner「有些情况要暂时先用均线和增强的布林线」的具体触发条件仍无逐字公式，已在 `////` 记清为调用侧欠账）。
5. **刻意不编的代码**：
   - 未给 `AccountEntryStrategy` 编数量比例/下单数量（`BinanceAccount`/`IBAccount` 当前 0 字段，owner 半仓数量规则需要账户余额/持仓字段）；`account_entry_applied` 留 `todo` 并在 `////` 明写这是 Checkpoint B 要请 owner 定的结构缺口，没写假 body 凑绿。
   - 未实现 Q64（语音确认后按什么价成交）——owner 亲口 parked。

## 5. 交 Checkpoint B 的待确认项

与 22-05 契约稿一起呈给 owner 过目（完整清单同时维护在 `22-04-PLAN.md` §4）：
① `DataBar.signal` → `DataBar.action`（字段改名推断 vs 保留字段名）；
② last action 直读 `archived_databar.action`、**不加** `Timeframe` 重复字段（S2 条件句未触发查 dict，且 R93 字段原话本就含策略分析）；
③ `BinanceAccount`/`IBAccount` 账户余额/持仓字段与数量比例参数的归属（22-10 填体前必须定）；
④ `Action` 裸构造子 `Buy/Hold/Sell/Watch` 特例（R112 S1）确认。
