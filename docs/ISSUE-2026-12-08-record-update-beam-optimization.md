# ISSUE — 连续 record update 在 BEAM/Gleam 上到底慢不慢（2026-12-08）

> **⚠ 本文件全部实测口径已作废（owner 2026-12-08 18:23）**
> owner 原话：*"多次update的时间消耗到底如何，需要在正确代码的基础上重新测评。
> 你之前的测评完全不可靠，因为代码本身不是纯净的。"*
> 本文件的 26 字段模拟 `Bar`、黑箱 `compute_bar` 形态、inline 8 次对照，以及
> **8× / 9–11× / "流末组装不多余"** 的结论，全部建立在当时不纯净的代码形态上，数字不作依据。
> **以此刻真实生产代码重测为准**：`docs/RETEST-2026-12-08-record-update-on-clean-code.md`。
> 下方内容仅保留为取证过程档案，不再作为任何设计判断的输入。

## owner 的问题（原话，两轮）

轮一：

> gleam 的 `DataBar(databar, some_field_to_update: some_field)` 其实是有意义的，
> 是为了 BEAM 的高效率并发或分布式计算，这是一个重要的设计，所以用 dict 中间状态组装，
> 也许是多余的步骤，你要分析研究，最好找到官方文档或案例，加以判断抉择。

轮二（澄清，把两类 dict 分开）：

> 计算技术指标如 kdj 可能有一个中间状态作为辅助数据，是可能提升效率或者方便写出合理的代码的，
> 跟我说的先用 dict 装一个一个的技术指标计算结果，最后进行组装，不是一回事。

轮三（对实测结果的质疑）：

> 所以连续的 update 还确实是一个耗费时间的操作？按理说，不应该这样。
> 难道 BEAM 或 gleam 没有对此进行优化？或者你的比较代码本身隐藏了不公正比较？

## owner 澄清后锁定的议题边界

- **过程状态**（KDJ 缓存极值 / Welford `n,mean,m2`）：计算辅助，`state_dict_for_indicators`
  归它用，无限制（`ISSUE-2026-12-06-state-dict-feasibility.md:149-160`）。**不在本 issue 范围**。
- **结果组装**：把一个个算好的指标结果先存起来、流末一次性构造 DataBar。owner 质疑的是
  "这层是否多余"。**这才是本 issue 的对象。**

## 实测环境

- Gleam 1.19.2 / OTP 29 / ERTS 17.1.1（`/opt/homebrew/bin`）。
- 隔离工程 `/tmp/glibe-record-probe`，26 字段 record（对齐 `databar.gleam` 的 DataBar 宽度）。
- 计时 `erlang:monotonic_time()`，预热 1000 次，N=200,000，同一进程同一次运行内交替跑两遍。

## 三个决定性发现

### 1. BEAM **有**优化 —— owner 的直觉对

用**原生 Erlang record 语法**写 8 次连续 update，BEAM 反汇编只有 **1 条 `update_record`**
指令（`eight/1`）；一次合并 update 也是 1 条。OTP 29 把连续 record 更新合并成一条原地更新。

### 2. Gleam **没有**生成能触发该优化的代码

同一个 26 字段 record，用 **Gleam** 写 8 次连续 update，反汇编是
**9 次 `put_tuple` + 147 次 `get_tuple_element`，零 `update_record`**。
Gleam 把 `Bar(..b, f: v)` 编译成"取旧 tuple 各字段 → 构造新 tuple"的显式表达式
（见 `/tmp/probe-ac.txt:78`、`combined` 在 `:298`），编译器看不到"这是记录更新"的意图，
于是 OTP 的 `update_record` 合并优化无从触发。

### 3. 计时对齐代码生成，8 倍差距真实存在

| 写法（同一 OTP 29） | 8 次连续 update | 1 次合并 update | 比值 |
|---|---|---|---|
| 原生 Erlang record 语法 | 3.09 ms | 3.11 ms | **1.0×（优化生效）** |
| 显式 tuple / `setelement`（= Gleam 生成形态） | 30.3 ms | 3.75 ms | **8.1×** |
| Gleam 源码（本工程实测） | 75.9 ms | 9.2 ms | **8.2×** |

Gleam 与显式 tuple 的比值一致（~8×），证明差距**来自代码生成形态，不来自测量污染**。
`read_only` 基线 2.2 ms，排除循环/闭包开销。

## 与旧实测的关系（口径更正）

`ISSUE-2026-12-06-perf-state-dict.md` 的 **27–31×** 用纯 Erlang `setelement` 对照，
且是**非公平对照的附带发现**。本次用当前工具链的真实 Gleam 生成代码测得 **~8×**。
27–31× 数字作废，8× 为当前可信值。方向不变：在 Gleam 里连续 update 确实更慢。

## owner 追问："根因会不会是 tuple 造成的问题"

两种读法，都用实测回答：

### 读法 A：tuple 这种数据结构天生更新慢？——**否**

Erlang record 的底层**就是 tuple**（`R#b{a=V}` 即 `{b, ...}` 的 update）。
同一台 OTP 29、同一批字段，原生 record 语法 8 次 update = **3.09 ms**，
一次合并 = **3.11 ms**，比值 **1.0×**。tuple 没造成任何浪费——
BEAM 用 `update_record` 把连续更新合并了。**慢的不是 tuple，是 Gleam 发出的指令。**

### 读法 B：换掉 tuple、用 map 装字段就能快？——**否，更慢**

`/tmp/glibe-record-probe/map_bench.erl`：12 字段 map（≤32 键 = OTP flat map），
8 次 `maps:put` vs 一次合并 `put_map_assoc`：

| 容器 | 8 次连续 update | 1 次合并 update |
|---|---|---|
| 原生 record（tuple） | **3.09 ms** | 3.11 ms |
| map（flat map） | 12.9 ms | 11.9 ms |
| 显式 tuple 重建（Gleam 形态） | 30.3 ms | 3.75 ms |

map 比**优化后的 record 慢 ~4×**，即使它只写 12 字段（record 探针同 12 字段）。
原因：map 更新是 `put_map_assoc`，无 `update_record` 类合并优化；
读是 `maps:get` 而非 `element/2`。这也印证 `ISSUE-2026-12-06-databar-indicator-dict.md`
的 dict 对照结论。**换容器不是解法。**

### 代码生成层的事实（为什么 Gleam 没走上 record 路径）

Gleam **确实**为每个自定义类型生成了 `.hrl` 里的 `-record(bar, {...})` 声明
（`build/.../include/glibe_record_probe_Bar.hrl`），但生成的模块体**零 `include`、零 `#bar{}`**
（`probe-ac.txt` 中 `include.*hrl|#bar{` 计数 = 0）。模块体用 `-type bar() :: {bar, ...}`
加裸 `element/2` 与 `{bar, ...}` 构造。record 声明只为外部 Erlang 互操作而存在，
Gleam 自己的 codegen 不用它。于是 OTP 的 record 合并优化对 Gleam 代码完全不可用。

### 官方文档 / 源码取证（owner 要求查 gleam 官方与 hexdocs）

1. **Gleam v1.7.0 发布博客**（2025-01-05, gleam.run/news/improved-performance-and-publishing，
   "Faster record updates" 段，逐字）：
   *"The compiler now instead **monomorphises** record updates, meaning it generates exactly
   the most efficient code to **construct the new record** on a case-by-case basis..."*
   官方用词是 **construct the new record**（构造新 record），不是 `setelement` / `update_record`。
   标题是 "Faster"——相对旧的"运行时动态代码"更快，但仍是**构造**，不是原地更新。
2. **编译器源码**（`compiler-core/src/erlang.rs`, `TypedExpr::RecordUpdate` 分支，逐字）：
   ```rust
   // Then a record update is simply a call!
   self.call(builder, *location, constructor, arguments);
   ```
   `call()` 对 record constructor 走 `FunctionCall::BuildRecord`，
   落到 `build_record()`：
   ```rust
   let tuple = builder.start_tuple(location);
   builder.atom_expression(location, &to_snake_case(record_name));
   for argument in arguments { self.maybe_block_expr(builder, &argument.value); }
   builder.end_tuple(tuple);
   ```
   即：**每次更新 = 构造一个完整 tagged tuple**。全文件无 `setelement` / `update_record`
   用于 record update。这是有意设计，不是 bug。
3. **OTP 29.1.1 编译器发布说明**（github.com/erlang/otp, `lib/compiler/doc/notes.md`,
   Compiler 10.0）：
   *"Native records as described in EEP-79 has been implemented... considered experimental in
   Erlang/OTP 29..."*，以及 *"the compiler will never emit code that uses the `set_tuple_element`
   instruction"*——`update_record` 优化针对的是**原生 record / `setelement` 链**，
   Gleam 发出的 `{tag, ...}` 构造不在其适用范围内。
4. **hexdocs**：`gleam_stdlib` v1.3.1 文档只声明兼容 OTP 26+，
   **无任何** record update 代码生成/性能的说明。语言层 codegen 不在 stdlib 文档范围。

**结论**：官方文档与源码一致支持实测——Gleam 的 `Bar(..b, f: v)` 按设计构造完整 tuple，
与 BEAM 的 `update_record` 优化路径正交。这不是测错，也不是可配置开关。

## owner 再追问："连续 update 是针对单 value 的，因此被 BEAM 优化，不耗时"

这句指出了我先前 probe 的**形态错误**，必须用真实形态重测。

### 真实代码形态（源码取证）

`indicator.gleam:75-100` 的 `compute_bar` 是 **8 次跨函数的单字段 update**：
5 次 `sma.sma_series(...)` + `write_band` + `kdj.kdj_stream`（内部 k/d/j 与 m 各一次）；
每次 `sma.gleam:91-95` / `kdj.gleam:64` 只改**一个字段** `DataBar(..bar, f: v)`。
我先前 probe 写的是"一个函数内连续 8 次 inline update"，**不是真实形态**。

### 重测结果（26 字段，N=200,000，同次运行交替）

| 形态 | 耗时 |
|---|---|
| `read_only`（无 update） | 2.0 ms |
| `one`（单次单字段 update） | 13.6 ms |
| `combined`（一次改 8 字段） | 9.5–12.3 ms |
| `eight_inline`（我先前 probe，单函数内 8 次） | 81 ms |
| **`real_shape`（8 次跨函数单字段 update = compute_bar 真实形态）** | **91–107 ms** |

**真实形态比 inline 形态更慢**（跨函数调用额外阻断了任何可能的合并）。

### 单字段 update 生成的指令

反汇编 `probe2-dis.txt`：**294 次 `get_tuple_element` + 17 次 `put_tuple`，零 `update_record`**。
Gleam 的 `Bar(..b, a0: v)` 无论改 1 个还是 8 个字段，都重建整个 26 字段 tuple。

### 判定

owner 这句在**原生 Erlang record 语法**下成立（§发现 1：单 value update 被合并到 1.0×）；
在 **Gleam 下不成立**——Gleam 从不发 `update_record`，每次单 value update 都是一次完整
tuple 重建，8 次就是 8 次。我先前"比较公正"的说法**只在代码生成层成立，在形态层不成立**：
先前 probe 低估了真实代价（81ms vs 91–107ms）。这使"流末一次组装"的收益**更大**，不是更小。

## 结论

1. **owner 问"按理说不应该这样"——对**：BEAM 层面确实优化到 1.0×，没有浪费。
2. **根因不是 tuple**（读法 A 已否证：record 底层就是 tuple，却 1.0×），
   **也不是容器选择**（读法 B：map 更慢 ~4×）。
   **根因是 Gleam codegen**：生成显式 `element/put_tuple` 重建，
   既没用自己发出的 `.hrl` record 声明，也没有等价的 `update_record` 合并。
3. **比较在代码生成层公正，在形态层曾不公**：同工具链、同字段数成立；但我最初用 inline 8 次
   （81ms）低估了真实跨函数形态（91–107ms）。已按 `compute_bar` 真实形态重测。
4. **对"结果组装是否多余"的判断**：在 Gleam 现状下，真实形态 ~91–107ms vs 一次组装 ~10ms，
   约 **9–11×** 收益，**不多余**。
   但收益的根因是 Gleam 代码生成的欠缺，不是 BEAM 或 tuple 的固有限制。
   若将来 Gleam 生成 `update_record`，这层优化会变得无意义——待观察项，不是现在改的理由。
5. **本 issue 零 `src/` 改动**，仅实测与记录。

*状态：实测完成。待 owner 就"是否据此调整 17-01/17-02 的组装改动"做裁决。*
