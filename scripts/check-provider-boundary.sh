#!/bin/bash
# 22-01 守门机制（总纲 `.planning/phases/22-top-down-rebuild/22-00-MASTER-PLAN.md` §3.2 / §7 任务 22-01）：
# **provider 原生 bar 类型不得进入分析内层**。
#
# 出处：
# - owner `<**human:>` 批注（`src/glibe/instrument.gleam:1-7`）：instrument 内引用数据源内部
#   sourcebar 类型是越界（要求机制防复发）。
# - 总纲 §3.2：provider 原生 bar 类型（`IbSourceBar` / `BinanceKline` 等，住在 `glibe/ib/*` 与
#   `glibe/binance/*`）不得进入 `Instrument` / `Timeframe` 及更深内层；R108 原生形状在边界转换。
#
# 规则（一次 awk 扫完全部 `src/**/*.gleam`，零逐文件子进程）：
#   1. `src/glibe/ib/**` 只许 import `glibe/ib/…`（不许跨 provider 引 `glibe/binance/…`）；
#   2. `src/glibe/binance/**` 只许 import `glibe/binance/…`（不许跨 provider 引 `glibe/ib/…`）；
#   3. 其余所有 `src/**` 文件一律不得 import `glibe/ib/…` 或 `glibe/binance/…`，
#      **唯一例外** = `src/glibe/broker.gleam` 可 import 两家的 `account` 模块
#      （R85：各 provider 自己的 Account type 挂 Broker）。
#
# 为什么不用 `package-interface.json`：它只记录公开类型/签名引用的模块，抓不到模块内部私有 import。
#
# 退出码：0 = 干净；1 = 有越界 import（逐条打印 `file:line: 原行`）。

set -uo pipefail
cd "$(dirname "$0")/.." || exit 2

files=$(find src -name "*.gleam" | sort)
if [ -z "$files" ]; then
  echo "PROVIDER-BOUNDARY: 找不到任何 src/**/*.gleam（拒绝空扫描假绿）" >&2
  exit 2
fi

# shellcheck disable=SC2086
violations=$(awk '
  /^[[:space:]]*import[[:space:]]+glibe\/(ib|binance)\// {
    line = $0
    sub(/^[[:space:]]*import[[:space:]]+/, "", line)
    sub(/[[:space:]].*$/, "", line)   # 去掉可能的 `.{...}` 或 ` as ...` 尾巴，只留模块路径

    is_ib_file      = (FILENAME ~ /^src\/glibe\/ib\//)
    is_binance_file = (FILENAME ~ /^src\/glibe\/binance\//)
    is_ib_target      = (line ~ /^glibe\/ib\//)
    is_binance_target = (line ~ /^glibe\/binance\//)

    bad = 0
    if (is_ib_file) {
      if (!is_ib_target) bad = 1
    } else if (is_binance_file) {
      if (!is_binance_target) bad = 1
    } else {
      # R85 唯一例外：broker.gleam 持有 provider 各自的 Account type
      if (FILENAME == "src/glibe/broker.gleam" && (line == "glibe/ib/account" || line == "glibe/binance/account")) {
        bad = 0
      } else {
        bad = 1
      }
    }

    if (bad) {
      printf "%s:%d: %s\n", FILENAME, FNR, $0
    }
  }
' $files < /dev/null)

if [ -n "$violations" ]; then
  echo "PROVIDER-BOUNDARY: 发现越界 provider import（内层禁引 ib/binance 模块）：" >&2
  printf '%s\n' "$violations" >&2
  exit 1
fi

echo "PROVIDER-BOUNDARY: 内层零 provider import（扫描 $(printf '%s\n' $files | wc -l | tr -d ' ') 个源文件）"
exit 0
