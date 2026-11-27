# Phase 09-04 SUMMARY — 补测试审查发现的真实缺口（2026-11-27）

## 计划逐条落实

| Task | 要求 | 落实 |
|---|---|---|
| 1 | `bar_error_text` 输出格式 | ✅ `test/indicator_codec_test.gleam` 1 测，精确断言字符串 + `string.contains`；零覆盖 → 直接行为钉子 |
| 2 | Welford add/remove 反演 | ✅ `test/bollinger_stream_test.gleam` 2 测：add→remove 回原态、add 序列匹配朴素均值 Σ(x-mean)²=8 |
| 3 | `sma_stream` 三分支 | ✅ `test/sma_stream_test.gleam` 3 测：空 settled=自身值、未满窗取均值、满窗减离开值 |
| 4 | 复查提交 | ✅ 六门禁全 0、115 passed、分支不变、issue 已登记 |

## RED→GREEN 如实

- 新增 6 测均先写断言再跑；`sigma_add_then_remove` 初版期望 "remove 后 mean=0" 失败
  （实测 10.0），核查为测试期望错（Float /0 = 0，n=0 时 mean 不消费），修正期望后 GREEN。
  生产代码未改一行。
- 测试数 109 → 115，无失败。

## 发现与上报

- 补测中发现 `sma_stream:135/140` 的 `list.split`/`list.length` 与 O(1) 声称可能矛盾（I1），
  及 `sigma_stream:49` 的同类遍历（I2）。按 owner "怀疑即报" 指令，立即写入
  `docs/ISSUE-2026-11-27-perf-and-tests.md`；核定/纠正留后续 issue 分析与 fixing 阶段。

## 门禁与边界

- format / check / docs / export / WAE / test 全 0；**115 passed**。
- 只改 glibe；分支 `clean-up-model`；其他项目 HEAD 未动。
