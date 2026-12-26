#!/bin/bash
# R107 的机制：把"把 type 拆了装"的候选点全部列出来，与允许清单比对 ——
# **出现任何新的候选 ⇒ 退出码 1**（新写的函数必须先登记理由）。
#
# 候选的定义（两条，都可机械判定）：
#   1. 一个函数收 **三个以上参数**（参数多 ⇒ 常常是把一个 record 的字段摊平了）；
#   2. 一个函数的返回类型里有 **tuple**（`#(...)` ⇒ 无名槽位 = R103 禁的形状，
#      除非那 tuple 里装的是完整 type）。
#
# 允许清单：`docs/SPLIT-TYPE-ALLOWED.txt`，每行一个 `文件:函数名`，
# 理由写在 `docs/ISSUE-2026-12-15-metric-layer-detour.md` §12。
#
# owner 2026-12-25 逐字：*"type 是最小单元，既然你设计了 type 就不要去拆分它，
# 既然你认识你爸爸，就不要把你爸爸拆成解剖台上的一堆肉，然后再去拼装。"*

set -uo pipefail
cd "$(dirname "$0")/.."

allowed_list="docs/SPLIT-TYPE-ALLOWED.txt"

candidates=$(awk '
  FNR == 1 { inf = 0 }
  {
    if (!inf && $0 ~ /^(pub )?fn /) {
      inf = 1
      name = $0
      gsub(/^pub fn /, "", name)
      gsub(/^fn /, "", name)
      sub(/\(.*/, "", name)
      sig = ""
    }
    if (inf) {
      sig = sig " " $0
      if ($0 ~ /\{$/) {
        inf = 0
        head = sig
        sub(/->.*/, "", head)          # 只看参数部分
        p = head
        sub(/^[^(]*\(/, "", p)          # 去掉函数名与开括号
        sub(/\)[^)]*$/, "", p)          # 去掉闭括号与尾巴
        sub(/,[[:space:]]*$/, "", p)    # 去掉多行参数列表的尾逗号
        n = gsub(/,/, ",", p) + 1       # 参数个数
        ret = sig
        is_tuple = (ret ~ /->[[:space:]]*#\(/) ? 1 : 0
        if (n >= 3 || is_tuple) {
          printf "%s:%s\n", FILENAME, name
        }
      }
    }
  }
' $(find src -name "*.gleam") | sort -u)

if [ "${1:-}" = "--list" ]; then
  printf '%s\n' "$candidates"
  exit 0
fi

if [ ! -f "$allowed_list" ]; then
  printf '%s\n' "$candidates"
  echo "FAIL: 允许清单 $allowed_list 不存在" >&2
  exit 1
fi

extra=$(comm -23 <(printf '%s\n' "$candidates") <(sort -u "$allowed_list"))

if [ -n "$extra" ]; then
  echo "R107 —— 新的「拆了装」候选（每个都必须在允许清单里登记理由）：" >&2
  printf '%s\n' "$extra" >&2
  exit 1
fi

echo "R107: 无新的拆骨候选（$(printf '%s\n' "$candidates" | grep -c . ) 个已登记）"
