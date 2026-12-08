# 指标管道的分层：calc 步骤在 timeframe，纯计算函数在各自 module（2026-12-08）

## 1. owner 逐字（本轮对话）

> "calc_what_what(timeframe, args) 这个function的定义显然是在timeframe里面的，但是，她会call另一个定义在 indicator甚至是她自己的module里面的计算function，这样传递的是实际需要的参数，而不是笼统的整个timeframe，也就是说，具体计算的函数不需要知道timeframe，甚至不需要知道working_databar，具体她需要知道什么，要看技术指标计算过程来决定，而需要更新的timeframe 是在timeframe这一边完成的，就是在 calc_what_what 里面获得计算结果之后，完成update"

> "上面说到甚至她自己的module，比如 sma你可以单独一个module 这一点没关系，要看共享一个indicator module还是拆分更清洁方便也正确安全"

批注原文（`src/glibe/indicator.gleam:1`）：
> "why should you insert so many different things into one function, and why should this function be a separate module?"

## 2. 三层职责（本规格的硬边界）

| 层 | 定义位置 | 签名 | 知道什么 | 不知道什么 |
|---|---|---|---|---|
| 管道头 | `timeframe.gleam` | `databar_processing(Timeframe) -> Timeframe` | sourcebar_list、从它读出的 interval | 调用方传来的 settings bag |
| calc 步骤 | `timeframe.gleam` | `calc_xxx(Timeframe, args) -> Timeframe` | timeframe、working_databar、databar_dict；从其中**提取实际参数** | — |
| 纯计算函数 | `sma`/`bollinger`/`kdj` 各自 module | 收**裸值参数**，返回裸值/结果 | 技术指标计算过程真正需要的那些值 | `Timeframe`、`working_databar`、`DataBar`、`Dict` |

**关键区分**：`calc_xxx` 负责"从 timeframe 取参数 → 调纯函数 → 拿到结果 → 在 timeframe 侧 update（新生 value）"。纯计算函数只做算术/递推，不知道承载它的容器。这与 R92 的过程状态 dict 不冲突——后者是 O(1) 递推的辅助状态，此规格是**调用边界**。

## 3. module 归属判断（共享一个 indicator vs 各自独立）

**结论：保持 sma / bollinger / kdj 各自独立 module，不合并进共享 indicator module。**

证据（非偏好）：
1. **依赖方向**：`kdj → sma`（复用 `sma_stream`）是单向无环，已由 `gleam check` 验证；合并会破坏已验证的边界。
2. **R50 / R80 / R81**：一个 module 一条归属关系；`sma` 读写 5 个 sma 字段+窗口数，`bollinger` 读写 7 条带+sigma，`kdj` 读写 KDJ 字段——三条不同归属。R81 已因"同一归属函数散落多文件"立规，合并是反向错误。
3. **owner 批注**：明确质疑"为什么把这么多不同的东西塞进一个函数、为什么这个函数要单独一个 module"——指向的黑箱是 `indicator.compute_bar`（8 次 update 挤一体），解法是拆掉它，不是再造一个更大的共享 module。
4. **清洁/方便/正确/安全**：独立 module 让"改 sma 只看 sma.gleam"成立；纯函数签名收窄后，各 module 可独立编译、独立测试，变更影响面最小。

## 4. 试点计划（GDLTDD）

先用**临时 Gleam 项目**做空框架实验，验证两件事（不改主项目源码）：
- A：纯计算函数放独立 `sma` module，收裸参数 → `calc_sma_tiny` 在 timeframe 提取参数、调函数、update。能否编译、类型是否干净。
- B：同一纯计算函数合并进一个 `indicator` module → 同样的 `calc_sma_tiny`。对比两者。

判定：两者都能表达分层 ⇒ module 归属由 §3 的证据决定（独立），不由"能不能编译"决定。空框架只负责排除"某方案根本表达不了"的情形。

试点通过后，在主项目按 GDLTDD 逐指标落地：先一个 `calc_sma_tiny` 的 RED 测试（钉住"纯函数不接收 DataBar/Dict/Timeframe"），GREEN 一个，再推广到其余。

## 5. A/B 空框架实验结果（2026-12-08）

临时项目 `/tmp/glibe-layer-probe`，`gleam check` 两种形态均 **0**：
- **A**（`sma.gleam` 独立 module）：`sma_tiny_value(arriving, previous_mean, settled_count, leaving, window)` 收裸值；`timeframe.calc_sma_tiny` 提取参数→调纯函数→update。编译通过。
- **B**（共享 `indicator.gleam`）：同一纯函数签名；`timeframe_b.calc_sma_tiny_b` 做同样的事。编译通过。

两者都能表达同一分层边界 ⇒ **module 归属不由"能否表达"决定**，按 §3 证据选 A（各自独立）。空框架排除了"B 根本做不到"的情形，因此这是真实二选一，不是伪决策。

## 6. 状态

- [x] 规格写出（2026-12-08）
- [x] 临时项目 A/B 空框架实验（两者 check 0）
- [ ] 主项目单指标试点（GDLTDD）
- [ ] 全量推广 + 六门禁

本文件是设计规格，不制造新 ruling；R 编号仅引用既有裁定。
