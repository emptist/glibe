---
phase: 08-gui-rewrite
plan: 08-02
status: complete
---

# 08-02 SUMMARY — input boundary GREEN

## RED → GREEN 数字
| 阶段 | `gleam test` |
|---|---|
| 08-01 结束（骨架） | 159 passed, 1 failure |
| 08-02 RED（写完 engine_stream_test，init/update 仍 todo） | **159 passed, 5 failures** |
| 08-02 GREEN（init/ingest/push/view 填完） | **164 passed, no failures** |

RED 是可归因的 todo crash（`engine.gleam` 的 init/update/view）。GREEN 后 5 个原 RED 全转绿。

## commit 序列（R56：测试先于实现，各自独立）
- `f59e268` feat(app): BarArrived payload + stream tag types — 类型（GDLTDD ②）
- `cc26886` test(app): stream input RED — 测试（④）
- `4d3f212` feat(app): SpecShape→PropValue adapter from source — chart_view（新模块）
- `dd92bcc` feat(app): stream input GREEN — init/update/live_feed/view（⑤）
- `19ef540` test(app): drop unused Command import — WAE 修正

## 新文件 / 改动
- `src/glibe/app/chart_view.gleam`（新）：SpecShape → PropValue 的 push-time 翻译 +
  O(1) affine_group。从 `try_plushie/src/fusion_view.gleam` 源头 + bar_stream_chart
  公开 API 重写，**不搬 glibe dashboard.gleam**（ISSUE §3 零原创）。
- `src/glibe/app/model.gleam`：`BarArrived(key: ChartKey, sourcebar)` + `stream_tag`。
  输入数据是纯数据、无 capability（R58）；BEAM 上 Dynamic 即 term，零 codec/parser。
- `src/glibe/live_feed.gleam`：新增 `stream(key) -> fn(fn(Dynamic)->Nil)->Dynamic`，
  保留 `newer_than`/`advance_boundary` 水位线纯函数与真实 fetch；首屏 seed + poll 循环，
  emit `BarArrived`。旧 pump/inject 保留到 08-04 删除。
- `src/glibe/app/engine.gleam`：
  - `init` → `command.stream(live_feed.stream(key), stream_tag)`（非 none）。
  - `update` 的 Stream 分支：from_dynamic → 纯 `Desk → Desk` ingest（broker_at →
    instrument_at → timeframe_at → config → gate → processing → 读 head bar → put 回写）→
    就地 push 那一根到 ChartState（四层 + carried count）→ `#(model, command.none())`。
    无 publish、无 CustomWidget、无 process.spawn。
  - `view` 填成每 chart 一个 `ui.window` + canvas（O(1) 组装；四层 affine group、
    axes/crosshair 来自 frame）。交互分支留 08-03。
- `test/engine_stream_test.gleam`：4 个测试（init Stream、bar→Desk+chart 同一次 update、
  错 tag 不改、非 Stream 不改）。

## 六门禁
| 门禁 | 结果 |
|---|---|
| format --check | 0 |
| check | 0 |
| test | 164 passed, no failures（> 08-01 的 159） |
| docs build | 0 |
| export package-interface | 0 |
| build --warnings-as-errors | 0 warning / 0 error |

## 领域层 / provider 零改动
`git diff --stat d29afd9..HEAD -- desk/timeframe/rest/config/instrument/broker/databar` 为空。
D1 收盘过滤保持：真跑日志 `LIVE seed 59 real bars`（旧版 60，forming bar 被过滤）。

## 真跑证据与其局限（如实记录）
- `gleam run`（timeout 25s）输出 `LIVE seed 59 real bars, newest 2026-11-26T20:37:00+08:00`。
- **局限**：此时组合根仍是旧的（`runtime.app` + publish + `live_feed.run` pump），
  这条日志来自旧 pump 的 fetch；新的 `live_feed.stream` / `engine.update` 尚未被组合根
  驱动。它证明 provider/D1 正常，不证明新引擎端到端。端到端真跑在 08-04 换组合根后做。

## 真跑抓到的缺陷（WAE 抓不到）
填 init/update 时我把 `command_none()` 的函数体误写成递归自调用（类型正确、WAE 0），
`gleam test` 时 `CommandNone` 栈溢出 → gleeunit Timeout（62 passed, 3 failures）。
真跑测试暴露后修正为 `cmd_none()`（plushie command.none 的 alias）。教训：类型绿 ≠ 行为绿，
GDLTDD ④/⑤ 的真跑不可省。

## 隔离物
`stash@{0}` = `f2340cf…` 原样隔离，未 pop/apply/branch/cherry-pick。

## 下一步（08-03）
交互分支 RED→GREEN：Scroll→zoom、Move/Press/Release→crosshair/drag、Key→导航，
全部按 `EventTarget.window_id`/scope 找到 ChartKey，只改 `model.charts` 的
viewport/mouse/dragging；R82 新断言（指错窗口不改任何 chart）。
