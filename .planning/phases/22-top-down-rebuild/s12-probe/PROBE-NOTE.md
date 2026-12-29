# S12 双骨架探针（22-05 证据附件，不在主仓 `src/` 内编译）

用途：保留 22-05 的 S12 空骨架实验原始代码（GDLTDD 步①②③，全部 `todo` 无工作 body），供复核与上下文压缩后重跑。
不要把这个目录拷进 `glibe/src/` 编译；它是一个独立 Gleam 包。

## 复现方法（2026-12-30 实测环境：Gleam 1.19.2 / OTP 29）

```sh
export PATH="/opt/homebrew/bin:$PATH"
cp -r .planning/phases/22-top-down-rebuild/s12-probe /tmp/glibe_s12_probe_repro
cd /tmp/glibe_s12_probe_repro
gleam check   # 预期 exit = 0，0 error（只有 skeleton 的 Todo / unused arg 提示）
```

`gleam.toml` 用 `path = "/Users/jk/gits/hub/tools_ib/glibe"` 引用本仓；若仓路径不同请改这一行。

## 探针文件与各实验对应

| 文件 | 实验 | 结论 |
|---|---|---|
| `src/probe_settings.gleam`、`src/probe_steps.gleam` | 每步 settings 切片 + 部分应用后内管 `fn(Timeframe, Slice) -> Timeframe` | 编译通过，0 R107 候选 |
| `src/probe_sma_a.gleam` | SMA 方案甲：3 个函数闭包收进 `SmaRule` record | 编译通过；函数闭包藏进 record 属包装游戏 ⇒ 否决 |
| `src/probe_sma_b.gleam` | SMA 方案乙：纯 `sma_mean(SmaMeanInput) -> Float`（1 参 0 函数参）+ 各模块自写字段 | 编译通过，0 R107 候选 ⇒ 采纳 |
| `src/probe_kdj_extrema.gleam` | `KdjExtrema` record 取代 `#(Float, Int, Float, Int)`，`KdjWindow` 收窗口三要素 | 编译通过；契约表选定的 `fold_window`/`fold_extrema`/`batch_window` 签名 ≤2 参无 tuple |
| `src/probe_ingest_a.gleam` | `desk_ingest` 方案甲：并入 `desk` 模块跨三层读写 | 编译通过 ⇒ 证明「编译器绿 ≠ 归属对」，被 R50 原文否决 |
| `src/probe_ingest_b.gleam` | `desk_ingest` 方案乙：薄路由，`interval` 取自 `sourcebar`，`missing_broker` 替代 `broker_at` todo，domain `IngestError`，无 tuple 返回 | 编译通过，0 R107 候选 ⇒ 采纳 |

2026-12-30 实测 `gleam check`：exit = 0，错误计数 = 0；对目标模块函数跑与 `scripts/check-split-types.sh` 相同的 `awk` 参数计数规则，方案乙全部目标函数 **0 候选**。
