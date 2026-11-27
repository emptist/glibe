---
phase: 08-gui-rewrite
plan: 08-01
status: complete
---

# 08-01 SUMMARY — native-MVU skeleton + shape tests

## 新文件
- `src/glibe/app/model.gleam` — `DashboardModel(desk, charts)`、`ChartKey(broker_id, symbol, interval)`、
  `ChartState(spec, candle_pv, overlay_pv, volume_pv, kdj_pv, viewport, mouse, dragging, drag_last_x)`。
  只有 `////`/`///` + 类型，零 body；`grep -c Dynamic` = 0。`ChartKey` 由领域 identity 类型直接组成，
  不从要删除的 `wire.ChartIdentity` 移植。
- `src/glibe/app/engine.gleam` — `init` / `update` / `view` 三个官方 `app.simple` 回调签名，
  `Event` 直接当 msg（无 closed Msg / wire 编码）；body 全是 `todo as "08-01 …"`。
- `test/engine_shape_test.gleam` — 5 个测试：三个签名绑定、`chart_state_readable_from_model_test`、
  `init_returns_stream_command_test`（RED）。

## 形状测试 commit（R56：与实现不同 commit）
- 实现骨架：`9556d14 feat(app): native-MVU model + engine skeleton (08-01)`
- 形状测试：`a0527db test(app): pin native-MVU shape, RED on init todo (08-01)`
- 门禁措辞修正：`e1c062d docs(app): drop literal Dynamic word from model doc (08-01 gate)`

## 实测门禁数字
| 门禁 | 结果 |
|---|---|
| `gleam format --check src test` | 0 |
| `gleam check` | 0 error |
| `gleam test` | **159 passed, 1 failures**（预期 RED） |
| `gleam docs build` | 0 |
| `gleam export package-interface` | 0 |
| `gleam build --warnings-as-errors` | 骨架预期 6 warnings（下逐条）；GREEN 阶段必须为 0 |
| `grep -c Dynamic src/glibe/app/model.gleam` | 0 |

## RED 数字（R56：真跑看到）
- 完整的 RED 是 `engine_shape_test.init_returns_stream_command_test`：
  `todo src/glibe/app/engine.gleam:27 — 08-01 init: pin signature; body in 08-02`。
- 该测试调用 `engine.init()`，当前 todo 崩溃；08-02 填 `init` 后转绿。
- 其余 4 个形状测试绿，`chart_state_readable_from_model_test` 证明 chart 状态可从 model 按类型 key 读到
  （view 不需要 widget state 参数）。

## WAE 逐条（骨架预期，逐条读到行，不静音）
1. `Todo found` — `engine.gleam:27`（init body）
2. `Unused function argument` — `engine.gleam:34`（update 的 model）
3. `Unused function argument` — `engine.gleam:35`（update 的 event）
4. `Todo found` — `engine.gleam:37`（update body）
5. `Unused function argument` — `engine.gleam:43`（view 的 model）
6. `Todo found` — `engine.gleam:44`（view body）

逐条都是 todo 骨架的必然后果，非隐藏缺陷：08-02 填 `init` 消掉 1/2 的一部分、
08-03 填 `update`/`view` 消掉其余。R48：未用 `_` bulk 静音，参数名保留以便 body 使用。

## 领域层零改动
`git diff d29afd9..HEAD -- src/glibe/desk.gleam src/glibe/timeframe.gleam src/glibe/binance/rest.gleam`
对领域层零改动（本 plan 只新增 `app/model.gleam`、`app/engine.gleam` 与测试）。

## 隔离物核对
开工前 `git stash list` 确认 `stash@{0}` = `f2340cf…` 原样隔离；未 pop / apply / branch / cherry-pick。

## 下一步（08-02）
RED→GREEN：`engine.init` 返回 `command.stream(live_feed.stream(identity), tag)`；
`update` 的 Stream 分支解 payload → 纯 `Desk → Desk` 领域链 → 就地更新 ChartState 四层。
测试与实现分 commit，领域层/provider 保持零改动。
