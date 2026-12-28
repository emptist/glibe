#!/usr/bin/env bash
# 已删符号的残留检查（R83 第 4 条：活动文档只写系统里真实发生的事）。
#
# 清单：docs/DELETED-SYMBOLS.txt
# 命中 = 活动文档里还提着一个已经不存在的符号 ⇒ 那是撒谎，必须改。
#
# 例外：清单里的 `allow <文件> :: <片段>`（owner 逐字、或明说"已删"的行）。
# 历史档案（RULINGS.md / ISSUE-*.md / HANDOVER-*.md / PENDING_DECISIONS.md）
# 允许记录被删的东西 —— 它们的工作就是记住历史。
#
# 退出码：0 = 干净；1 = 有残留（打印 file:line:内容）。
#
# ⚠ 实现要点：这台机器上**每个进程启动约 0.2 秒** ⇒ 绝不能"每个符号 × 每个文件"
#   各跑一次 grep（那是几百个进程 ⇒ 几分钟）。做法是**一次 grep 扫全部**，
#   用合并正则匹配所有符号，再在 shell 里逐行判定 allow 规则。
#   同理：所有读取都用数组 —— `while read < <(...)` 在子 shell 里跑，计数会丢。

set -uo pipefail
cd "$(dirname "$0")/.." || exit 2

LIST="docs/DELETED-SYMBOLS.txt"
if [ ! -f "$LIST" ]; then
  echo "DELETED-SYMBOLS: 找不到清单 $LIST" >&2
  exit 2
fi

# ---- 读清单：符号与 allow 规则（各解析一次，不在命中行上重复解析）----
symbols=()
allow_files=()
allow_frags=()
while IFS= read -r raw; do
  case "$raw" in
    '' | '#'*) continue ;;
  esac
  if [ "${raw#allow }" != "$raw" ]; then
    rest="${raw#allow }"
    allow_files+=("${rest%% :: *}")
    allow_frags+=("${rest#* :: }")
    continue
  fi
  # 清单的行是 "<符号> —— <说明>" ⇒ 按 " —— " 切（**不是**两个空格）。
  sym="${raw%% —— *}"
  [ -n "$sym" ] || continue
  # 符号里若有点（限定名），转义成正则的字面点。
  sym="${sym//./\\.}"
  symbols+=("$sym")
done < "$LIST"

if [ "${#symbols[@]}" -eq 0 ]; then
  echo "DELETED-SYMBOLS: 清单是空的 —— 没有任何符号被登记"
  exit 2
fi

# ---- 一次 grep 扫全部（合并正则）----
# 范围只有 src/ 与 test/：docs/ 下的文件全是**历史档案**（设计记录、对话摘录、
# 批次报告、STATE 快照）—— 它们的工作就是记住历史，包括被删掉的符号。
# 真正会撒谎的是活动代码与活动测试里的注释。
pattern=$(IFS='|'; echo "${symbols[*]}")
matches=()
while IFS= read -r line; do
  matches+=("$line")
done < <(
  grep -rnE "\b($pattern)\b" src test \
    --exclude-dir=deprecated \
    2>/dev/null
)

# ---- 逐行判定 allow 规则并计数 ----
# 注意：`${!arr[@]+...}` 这种保护写法在 bash 3.2 里不合法（`!arr[@]` 不是
# 变量名，展开恒为空 ⇒ allow 规则永远不会生效）⇒ 这里用下标计数的 while。
hits=0
allow_count=${#allow_files[@]}
for entry in ${matches[@]+"${matches[@]}"}; do
  file="${entry%%:*}"
  rest="${entry#*:}"
  lineno="${rest%%:*}"
  content="${rest#*:}"
  allowed=0
  i=0
  while [ "$i" -lt "$allow_count" ]; do
    if [ "${allow_files[$i]}" = "$file" ]; then
      case "$content" in
        *"${allow_frags[$i]}"*) allowed=1 ;;
      esac
    fi
    i=$((i + 1))
  done
  [ "$allowed" = "1" ] && continue
  echo "  $file:$lineno: $content"
  hits=$((hits + 1))
done

if [ "$hits" -gt 0 ]; then
  echo ""
  echo "DELETED-SYMBOLS: $hits 处残留 —— 活动文档提着一个已经不存在的符号（R83 第 4 条）"
  echo "  改法：改成正面陈述，或在 $LIST 里登记 allow（owner 逐字 / 明说已删的行）"
  exit 1
fi

echo "DELETED-SYMBOLS: 无残留"
exit 0
