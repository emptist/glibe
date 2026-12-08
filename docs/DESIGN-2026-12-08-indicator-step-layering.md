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

## 6. 第一性原理：BEAM 分布式计算是设计约束，不是事后优化（owner 2026-12-08）

owner 逐字：*"你那个一堆东西塞进一个function的写法，起因是你的习惯来自完全不同的语言设计，你如果首先想到BEAM的分布式计算，那么你就不会下意识的去写混乱混合混杂的庞大module混乱混合的庞杂function，你一旦把分布式计算放在心里面，就不会重蹈覆辙"*。

这条把 §1–§5 的分层从" cleaner code 的偏好"升级为**第一性设计约束**。映射如下：

| BEAM 分布式事实 | 对本设计的约束 | 违反时的形态 |
|---|---|---|
| 进程是计算单元，彼此不共享内存 | 每个指标的纯计算是一个独立、自包含的函数 | 8 个指标焊进一个 `compute_bar` |
| 进程间只传消息（值复制） | 纯函数只收裸值参数、只返回裸值——载荷要小、要自足 | 纯函数吃整个 `Timeframe` / `DataBar` / `Dict` |
| 一个进程跑一个计算 | 纯函数不知道承载它的容器，可搬到任意进程 | 函数命名 `Timeframe`，无法离开记录 |
| 状态机在本地转移 | `calc_xxx` 在 timeframe 侧拿到结果后完成 update、新生 value | 结果与状态混写，边界消失 |

**因此 "\"一堆东西塞进一个 function\" 不只是风格问题**：它把 8 个本可各自流动的计算单元压成一个搬不动、拆不开的巨型消息，与 BEAM 的运行模型正面冲突。owner `indicator.gleam:1` 的批注（*"why should you insert so many different things into one function"*）根因在此。

**这条与第一级阶梯一致**：先按 BEAM 的本分把代码写对（小函数、裸值、新生 value），再看是否需要优化。之前的性能焦虑建立在"先把它们焊成一个黑箱、再去测 8 次 update"的错误前提上——先制造了不符合 BEAM 的形态，再为它找优化。形态对了，那个"问题"就不存在。

推广时的硬约束：每加一个指标，先问"这个纯计算能不能单独发到一个进程、只带它要的裸值、把结果送回来"——能，才符合本设计。

## 7. 管道中套管道（owner 2026-12-08，本规格的顶层形态）

owner 逐字：*"databar_processing() 我在设计中就反复讲解，这是一个汇总，里面会有管道，把所有的工作（workings）functions 放在里面，而技术指标计算，是其中一个，而技术指标计算，概念上的一个东西，你可以用一个形式上的function去归总，目的是看上去清洁，然而实际上还是一个一个分别去call对应module的function完成计算，整个是管道中套管道，每一步都是清晰的，也是自然就可以分布式计算的"*。

层级（两层都是 `Timeframe |> step -> Timeframe` 的经典管道，R40/R41）：

```
databar_processing(Timeframe)          ← 外层汇总：所有 workings
  |> indicator(settings)               ← 一个 working；形式上的归总 function
       |> calc_sma_tiny(window)         ← 内层管道：一个一个分别 call 对应 module
       |> calc_sma_small(window)
       |> calc_sma_medium(window)
       |> calc_sma_large(window)
       |> calc_sma_huge(window)
       |> calc_bb(...)
       |> calc_kdj(...)
  |> bar_admitted                       ← 其余 workings
  |> leaves(...)
  |> branches(...)
  |> strategy
  |> working_databar_archived
```

**关键**：`indicator` 只是"看上去清洁"的形式归总，它自己就是一条内层管道；真正在算的是每个 `calc_xxx`，各自 call 对应 module 的纯计算函数（sma / bollinger / kdj），传实际需要的裸值，update 在 timeframe 侧完成。5 个 SMA 共用 sma 的一个通用纯函数，只是 window 不同——不写 5 个重复的纯函数。

这也回答了 §4 试点留下的抉择：不是"5 个独立纯函数 vs 一个通用纯函数"的二选一，而是**一个通用纯函数 + 5 个薄 calc 步骤**；`indicator` 作为内层管道的归总入口。

## 8. 状态

- [x] 规格写出（2026-12-08）
- [x] 临时项目 A/B 空框架实验（两者 check 0）
- [x] 主项目单指标试点 `calc_sma_tiny`（GDLTDD，RED `348f622` / GREEN `7dadabb`，对拍结果与旧 `sma_series` 完全相同，155 passed）
- [x] 顶层架构固化：管道中套管道（§7）
- [x] `indicator` 改为内层管道（删除 `compute_bar` 黑箱，`3f6db81`）：7 个 calc 步骤全接上，155 passed，六门禁 0
- [ ] 清理 `compute_bar` 残留：`sma.sma_series` 已无生产调用者（仅测试），待单独一步决定删除或保留为参照

本文件是设计规格，不制造新 ruling；R 编号仅引用既有裁定。
