# RETEST — 在正确代码基础上重测连续 update 的真实耗时（2026-12-08）

## 为什么要重测（owner 原话）

> 这样做以后，gleam和BEAM就有可能支持我们多broker多instrument多interval timeframe的需要，
> 进行分布式计算了。而多次update的时间消耗到底如何，需要在正确代码的基础上重新测评。
> 你之前的测评完全不可靠，因为代码本身不是纯净的。

前一份 `ISSUE-2026-12-08-record-update-beam-optimization.md` 的所有数字用 26 字段**手写模拟
`Bar`** + 黑箱 `compute_bar` + inline 8 次对照得到——形态不纯净，已整份作废（文件首已标注）。
本文件只在**真实生产代码**上测，形态由生产代码保证。

## 测什么、怎么测（可复现）

- **代码**：直接调用真实 `glibe/timeframe.indicator` 与真实 `glibe/databar.DataBar`（33 字段），
  不重新实现管道、不手写模拟 record。benchmark 为临时模块 `src/glibe/bench_probe.gleam`，
  测完即删（不在 `src/` 留测量代码）。
- **依赖顺序**（owner 同轮提醒："布林线依赖前面的sma系列结果，顺序不要错"）已核实：
  真实管道 = `calc_sma_tiny → small → medium → large → huge → calc_bb → calc_kdj`。
  `calc_bb` 第一步 `sma.sma_of(bar, settings.sma_for_bbm)` 读的就是刚算好的 SMA 字段；
  `calc_kdj` 的 M 读本 bar 新算的 K。顺序由生产代码固定，benchmark 无法搞错。
- **数据**：`databar_dict` 预置 idx 0–599 共 600 根真实 `DataBar`；working bar idx=600。
  settings = `config.settings_for(IntervalOneMinute).indicators`。
- **环境**：Gleam 1.19.2 / OTP 29 / ERTS 17.1.1，`erlang:monotonic_time()`，
  预热 1000 次；隔离 update 用 N=200,000，端到端管道用 N=100,000；同次运行内重复取稳定值。

## 数据（真实代码）

### 1. 隔离 update 成本（真实 33 字段 DataBar）

| 形态 | 耗时 | ns/op |
|---|---|---|
| `read_only`（无 update） | 1.82 ms | **9.1** |
| 单次单字段 update | 6.84 ms | **34.2** |
| 一次合并 8 字段 update | 6.04 ms | **30.2** |
| **8 次跨函数单字段 update（真实管道形态）** | 34.9 / 33.8 ms | **169–174** |

- 单次 update 净成本 ≈ 34.2 − 9.1 = **25 ns**（含跨函数调用）。
- 8 次跨函数 update ≈ **170 ns**；一次合并 ≈ 30 ns → 本轮比值约 **5.6×**，
  不是旧文档的 8× / 9–11×（那些数字作废）。

### 2. 真实 `indicator` 管道端到端（8 步计算 + 8 次 update + dict 查询）

| 指标 | 值 |
|---|---|
| 端到端 | **1311.8 ns/bar ≈ 1.31 μs/bar** |
| 8 次 update 占管道比 | 170 / 1312 ≈ **13%** |
| 折算单核吞吐 | 1 s / 1.31 μs ≈ **76 万 bar/s** |

## 结论（按 owner 的五级阶梯判定）

1. **第 1 级"老实写 Gleam"已完成**：`indicator` 内层管道、纯函数只收裸值、update 在
   timeframe 侧新生 value、依赖顺序正确。没有任何自作聪明的优化。
2. **第 2 级"老实写后问题是否自动消失"——是**：
   - 多次 update 的真实绝对成本是 **~170 ns/bar**，不是之前说的毫秒级灾难。
   - 放到端到端看，整条指标管道才 **1.31 μs/bar**，update 只占 ~13%。
   - 单核每秒可处理约 **76 万根 bar**。多 broker × 多 instrument × 多 interval
     的分布式需求下，指标计算**不是瓶颈**。
   - 所以所谓"优化"确实是**自己制造、又解决不来的伪问题**——印证 owner 的判断。
3. **五级阶梯后三级不进入**：不需要查 hex.pm、不需要 `@external`、更不需要 dict 组装
   或换语言。dict 组装方案（第 5 级）继续冻结。
4. **"9–11× 收益"旧结论作废**：那是孤立 microbenchmark 里只看比值的结果；放到真实
   端到端，8 次 update 只占 13%，把整条管道复杂化去换这 13% 不划算，也不是 BEAM 的真实瓶颈。

## 边界（不过度外推）

- 这是**单进程计算成本**；真正的分布式还含消息拷贝与调度开销，本测不含。但 owner 的问题
  是 update 本身耗时，此项已回答。
- 数据用固定 seed（600 根/idx 连续），窗口取 `IntervalOneMinute`；换窗口大小会改 dict
  get 的命中分支，但不改 update 成本（update 只与字段数有关，字段数固定 33）。
- 本测**零 `src/` 残留**：benchmark 模块已删除，六门禁 format/check/test/docs/export 全 0，
  155 passed，WAE 仍为原有 9 条 IB skeleton 警告（无新增）。
