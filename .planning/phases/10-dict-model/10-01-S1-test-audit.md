# Phase 10 / S1 — 测试修正核对清单（事后补做，GDLTDD 纪律）

> 背景：S1 实施时先改 body 再追测试，违反 `10-00-PLAN.md` 的 tests-RED→bodies-GREEN。
> 本清单把该计划第 17-22、32 行落到**具体文件 + 唯一 idx 规则**，用来审查已改测试
> 是否正确、有无遗漏。不新增设计，只是把 owner 2026-11-28 的 idx 裁定钉到 fixture。

## 唯一规则（dict 化后 fixture 必须遵守）

owner 2026-11-28：`key 就用 idx`、`根据 working_databar.idx 确定区间始末 idx`。
代码据此用 `dict.get(dict, working_databar.idx - 1)` 取前一根、
`:idx - size` 取离开窗口的 bar。因此 **fixture 的 idx 必须从 0 连续递增、无跳号**：

- settled 里必须有 idx `0..working_databar.idx-1` 的每一根（按需要的窗口）；
- "前一根" = `working_databar.idx - 1`；"离开窗口" = `working_databar.idx - size`；
- 若某测试只需要"前一根"参与计算，settled 至少给 idx `working_databar.idx-1` 一根。

旧 fixture 用随意 idx（如 prev=1、last=2、working=4）靠 List 的 head 语义成立，
dict 化后不成立——这是测试红的唯一根因，不是实现 bug。

## 逐文件核对（改后期望）

| 文件 | 测试 | 改动 | 依据 / 期望值 |
|---|---|---|---|
| `test/fixture.gleam` | `timeframe_with` | 参数 `List(DataBar)`→`Dict(Int,DataBar)`，字段名 `databar_dict`，参数名 `working_databar`/`databar_dict` | owner 命名规则（type/field 名）；dict key = idx |
| `test/sma_stream_test.gleam` | 三个 stream 测试 | `bar(close,mean,idx)`；settled=`dict.from_list([#(idx,bar)])`；λ 参数写 `databar` | sma_stream 新签名 `Dict(Int,DataBar)`；空/部分/满窗分支期望 5.0/5.0/10.0 |
| `test/glibe_test.gleam` | `bars_listed_*` | 签名断言→`fn(Dict(Int,DataBar))->Int`；期望 size 0/1/2（非旧 idx+1=42） | `bars_listed = dict.size`，O(1) |
| `test/glibe_test.gleam` | `leaf_cma_recurrence` | `[]`→`dict.new()`、`[prev]`→`dict.from_list([#(9,prev)])`；λ 写 `databar` | cma_recurrence 读 `dict.get(idx-1)`；N=1 期望 15.0 |
| `test/glibe_test.gleam` | `timeframe_archived_*` | 改名 `*_inserts_by_idx_test`；断言改 `dict.get(dict,41)==Ok(working)`、size 1 | 归档 = dict.insert(key=idx)，不再 prepend list |
| `test/desk_ingest_test.gleam` | `feed_archives_*` | `databar_list`→`databar_dict`；head 比较→`dict.get(dict, archived.idx)==Ok(archived)` | feed 从 gate 后的 `working_databar.idx` 取键、归档后按该键读回最终 bar；不从 dict 猜 max_idx |
| `test/domain_steps_test.gleam` | `tf_working` helper | list→`dict.from_list(list.map(...#(idx,bar)))`；参数名 `working_databar`/`settled_databars` | 调用点仍传 list（可读），内部转 dict；idx 按 bar 自带 |
| `test/domain_steps_test.gleam` | 3 个 leaves 测试 | settled `last` idx=2（=working_databar.idx-1）；working idx=3；reborn 断言 idx=3 | previous=`dict.get(idx-1)`；叶子 end=last_bar(idx2)、size 2 |
| `test/timeframe_steps_test.gleam` | `with_working` helper | 同上 list→dict 转换 | 调用点传 list，内部转 dict |
| `test/timeframe_steps_test.gleam` | `indicator_sma_*`（3 个） | prev idx 1→0、working 2→1（连续）；满窗测试 prev2/old1/working3 不动 | warm-up：held=1<size=2 → (1·prev+close)/2；满窗测试已连续 |
| `test/timeframe_steps_test.gleam` | `leaf_cma_reads_twin` | `[]`→`dict.new()`、`[prev]`→按 prev.idx 建 dict | leaf_cma 读 `dict.get(idx-1)` |

## 审查结论栏（逐条打勾后才算完成）

- [x] grep 全 test/：`databar_list` 零命中（除 verbatim owner 引用）
- [x] grep 全 test/：缩写 `bar:`/`fn(b)`/`Ok(b)` 数据条零命中
- [x] grep 全 src/：同上；按 `working_databar.idx` 与 `databar_dict` 计算的 idx 表达式全部一致
- [x] 六门禁：format/check/docs/export/test 全 0，**131 passed**；WAE 仅 IB SKELETON 的 8 条 warning（与 S1 前一致）
- [x] docs 全量核对：活动模块文档已改为 dict 语义；`config.gleam` 中 `databar_list` 是 glib 冻结签名逐字引用，保留

## 验收
- 本清单每条与代码一致；测试绿是必要非充分（绿了也要确认期望值仍测原语义，未被"改期望值凑绿"）。
