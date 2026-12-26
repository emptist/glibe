#!/bin/bash
# G2「无读者」的机制：列出全仓"定义了却没有生产读者"的 pub fn，与允许清单比对
# —— **出现任何新的候选 ⇒ 退出码 1**。
#
# 为什么需要它：owner 2026-12-27 指令 *"全局扫除垃圾代码是你的使命"*。
# 而 R105 判据②说 **"没人用" ≠ "垃圾"**（*"暂时无应用，说明本来有，但是后来重写遗漏了
# 应用"*）⇒ 所以本脚本**只报候选，不删**；每一处候选都必须在
# `docs/DEAD-CODE-ALLOWED.txt` 里登记理由（欠账 / 骨架 / 入口），
# 否则门禁红。
#
# 判定口径：
#   * 只看 `pub fn`（私有函数没人用 ⇒ 编译器自己报 unused warning）；
#   * 排除**注释**里的提及（注释不是读者）；
#   * 排除函数自己的声明行；
#   * `main` / `read` / `export` 这类入口单独登记。

set -uo pipefail
cd "$(dirname "$0")/.."

allowed_list="docs/DEAD-CODE-ALLOWED.txt"

candidates=$(
  for f in $(grep -rhoE "^ *(pub )?fn [a-z_0-9]+" src/ | awk '{print $NF}' | sort -u); do
    readers=$(grep -rn -w "$f" src/ --include="*.gleam" \
      | grep -v "fn $f(" \
      | grep -vE ":[0-9]+: *//" \
      | wc -l | tr -d ' ')
    if [ "$readers" -eq 0 ]; then
      echo "$f"
    fi
  done | sort -u
)

if [ "${1:-}" = "--list" ]; then
  printf '%s\n' "$candidates"
  exit 0
fi

if [ ! -f "$allowed_list" ]; then
  printf '%s\n' "$candidates" >&2
  echo "FAIL: 允许清单 $allowed_list 不存在" >&2
  exit 1
fi

extra=$(comm -23 <(printf '%s\n' "$candidates") <(grep -v '^#' "$allowed_list" | sort -u))

if [ -n "$extra" ]; then
  echo "G2 —— 新的「无读者」候选（每个都必须登记理由：欠账 / 骨架 / 入口）：" >&2
  printf '%s\n' "$extra" >&2
  exit 1
fi

echo "G2: 无新的无读者候选（$(printf '%s\n' "$candidates" | grep -c . ) 个已登记）"
