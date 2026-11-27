# Gleam documentation 完整性与代码一致性复查（2026-11-27，`clean-up-model`）

> owner 指令：仔细看其中的 gleam documentation 是否完整，代码有没有与文档一致；
> 不一致判根因——代码错还是文档错。本文是复查证据，逐条带 file:line。

## 0. 方法

1. `gleam export package-interface --out /tmp/glibe-iface.json`（编译器自己的反漂移产物，
   `////`/`///` 被渲染为 `documentation` 字段）→ 机器核对覆盖。
2. `awk` 逐 pub 项检查紧邻上一行是否 `///`。
3. 数值型/裁定型文档抽查：读 `///` 承诺 → 读函数体 → 对照。
4. 与已归档审计文档的"缺口"陈述交叉核对，判谁过时。

## 1. 完整性结论（编译器实测）

- 模块数 **24**，`jq '.modules|length'` = 24；**24 个模块全部有 `////` 模块文档**
  （`jq` 查 `documentation == null` 的模块 = 0）。
- `jq` 查"函数/类型 `documentation` 为 null 或空" → **仅 1 项：`glibe.main`**。
- `awk` 逐 pub 项检查 → 除 `glibe.gleam:4` 的 `main` 外，全部有紧邻 `///`。
- **结论**：文档覆盖完整。`main` 是 owner 2026-11-27 新建的入口占位（函数体
  `echo "Hello, world!"`），模块级 `////` 已说明"将来 app 的 main 放这里"；
  函数级 `///` 缺失与占位性质相符，不是 model 契约缺口。

## 2. 一致性抽查（逐条带证据）

| 文档承诺 | 代码实测 | 判定 |
|---|---|---|
| `config.gleam:120-124` "SMA 7/70/140/252/504, KDJ 7/3/2/10, bb 1.99" | `config.gleam:128-137` 逐值对应 | 一致 |
| `api/interval.gleam:15` "nine constructors = nine SourceBar variants = nine Dict keys" | `interval.gleam:49-68` 9 构造器；`api/sourcebar.gleam:109-182` 9 变体；`config` 9 key | 一致 |
| `api/interval.gleam:41-43` "R19 status: 4 bodies filled, no todo" | 全文件无 `todo`；`all`/`to_string`/`from_string`/`sourcebar_closed` 均有体 | 一致（历史完成记录） |
| `trading/signal.gleam:14-23` "wire spellings buy/sell/"" only in codec" | `to_string`/`from_string` 唯一出现这些字面，case 穷尽 3 构造器 | 一致 |
| `move.gleam:76-79` "result is a Move whose three fields say what they are" | `move_between:83-88` 用标签构造 `Move(magnitude:, duration:, per_bar:)` | 一致 |
| `timeframe.gleam:224-233` "`bar_admitted` 调 `indicator.single_bar_test` 检 7 bands，拒绝则 working_databar→None" | `timeframe.gleam:234-246` 正是如此；`databar_processing:217` 把 `bar_admitted` 接进 pipe | 一致 |
| `databar.gleam:83-104` "DataBar 五 SMA + 七 BB 字段，O(1) 递推" | 字段齐全；`indicator.compute_bar` / `sma` / `bollinger` 用 O(1) | 一致 |
| `bars_listed:564-573` "head.idx+1，O(1)，不调 list.length" | `case [newest, ..] -> newest.idx + 1` | 一致 |
| `api/sourcebar.gleam` 文档 "closed bar 判定在 provider 合成层" | `binance/kline.gleam:decode_admits...` 与 `ib/sourcebar` 合成层判定 | 一致（测试钉住，见 test 审查） |
| `README.md` / `DEVELOPER_GUIDE.md` "src/glibe.gleam 是 app 入口，main 放这里" | 文件有 `pub fn main()`（占位 `echo`） | 一致（"将来"措辞 + 占位实现） |

## 3. 发现的不一致与根因

### 3.1 已归档审计文档过时（文档错，代码正确）

`deprecated/2026-11-27-doc-review/docs/timeframe-layer-audit.md` §2.1 称
"`single_bar_test` 生产调用 0，UC-60 坏 bar 拒绝是真实缺口"。**实测代码已补**：
`timeframe.gleam:238` 的 `bar_admitted` 调用 `indicator.single_bar_test`，
且 `databar_processing:217` 已把 `bar_admitted` 接进处理链；测试
`test/timeframe_steps_test.gleam` 与 `test/domain_steps_test.gleam` 钉住该行为。

- **根因**：审计是 2026-11-24 的快照，之后代码补上了防线，但审计文档（历史稿）
  未随之更新。RULINGS 早已记该缺口，代码后来 landed。
- **处置**：该文档本轮已归档到 `deprecated/`（见 DOC-REVIEW-2026-11-27.md §3.2），
  不作当前行动依据。当前代码与在役文档（timeframe.gleam `///`）一致。
- **不改代码**：代码是对的；不改已归档的历史原文（保持历史证据）。

### 3.2 `glibe.main` 无函数级 `///`（占位，非缺口）

见 §1。owner 新建的入口占位，模块文档已说明用途。若要严格补齐，可在
做 app 时随真实 main 一起写 `///`；本轮不臆造 app 契约。

## 4. 结论

- 在役文档（24 模块 `////` + 全部非 main pub 项 `///`）**完整且与代码一致**。
- 编译器接口（package-interface.json）与代码文档零漂移。
- 唯一"文档与代码不一致"出现在**已归档的历史审计稿**，根因是文档过时（代码已补防线），
  处置为归档而非改码。
