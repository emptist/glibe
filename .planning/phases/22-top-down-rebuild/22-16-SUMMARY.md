# 22-16 SUMMARY：L5 图表窗实时喂入接缝（Plushie `Stream` 事件通道）与连续 `idx` 守护

> 结果：**DONE，已 GREEN 并闭环 Step E**。
> 纯单测基线 **`229 passed, no failures`**（裸 `gleam test`、零 renderer 进程、零环境变量前提）；六门禁通过，WAE 维持基线 **11**；四机制全绿（`bash` 执行）。
> 运行时另在隔离临时 worktree 实测通过：① `plushie/testing` mock 会话完整驱动 `databar_feed_event`（`230 passed`）；② 真实 `plushie.start` **两个并发 `Instance`** 经 `plushie.dispatch_event` 喂数、隔离、防崩与 `get_tree` 全通（`LIVE_PROBE_OK`）。主仓 `build/` 与 `build/dev` 从未删除。

---

## 1. 提交链（全部已 push 到 `origin/some-list-to-dict`）

| 步骤 | commit | 内容与实测 |
|---|---|---|
| PLAN | `9490e4c` | `22-16-PLAN.md`（S 尺寸，只改 `src/view/chart_app.gleam` 与 `test/chart_app_test.gleam`） |
| Step B | `9801c0b` | 仅 `src/view/chart_app.gleam`：新增 `databar_feed_event` 签名与 `todo`、注释契约；纯 `gleam test` 225 passed 后提交。临时 WAE 恰 **13**（基线 11 + `databar_feed_event` 2 条：`src/view/chart_app.gleam:217:27` Unused argument `data_bar`、`:218:3` Todo found），GREEN 后清零 |
| 纯 `test/` RED | `edb7e9a` | 仅 `test/chart_app_test.gleam` 新增 4 测试；实测 **`225 passed, 4 failures`**（exit 1）：测试 1 真断言红于 `test/chart_app_test.gleam:226`（`assert databar_pushed(m0, bar1) == m0`），测试 2/3/4 均崩于 `todo`（`chart_app.gleam:218`） |
| GREEN | `ee06de4` | `src/view/chart_app.gleam` + `docs/DEAD-CODE-ALLOWED.txt`；实测 **`229 passed, no failures`**、WAE **11**、G2 候选 **32** / allowlist 非注释 **33**，四机制全绿 |
| R117.3 补正 | `67bb263` | 回应 owner「application in Elixir is very different」：修正 R117.1 静态 `.app` 偏重、落 R117.3 并同步 `chart_app.gleam` `////` 与 `DEVELOPER_GUIDE.md`（`229 passed`） |
| 变异补强测试 | `04ffa25` | 纯 `test/`：测试 3 增加「错误 tag + 合法连续下一根 `bar1` 的 ETF 载荷」断言，钉住独立 tag 隔离（`229 passed`） |

---

## 2. GREEN 实现契约（`src/view/chart_app.gleam`）

1. **发送端 `databar_feed_event(data_bar)`（`:265`）**：
   `Stream(StreamEvent(tag: chart_feed_stream_tag, value: dynamic.bit_array(term_to_binary(data_bar))))`，私有常量 `chart_feed_stream_tag = "chart_feed"`；零 JSON codec、零 `Dynamic` 强转 FFI，沿用 R89 `sourcebar_export.gleam` 的 ETF BIF。
   外部数据泵对特定窗口实例调 `plushie.dispatch_event(instance, databar_feed_event(bar))`（多实例隔离遵 R117，多实例各自 `plushie.start` 而非多个 OTP `Application`）。
2. **接收端 `update` 的 `Stream(StreamEvent)` 分支（`:209-224`）**：
   先比私有 tag → `decode.run(value, decode.bit_array)` → `platform.try_call(fn() { binary_to_term(bits) })`；任一环节 `Error` 或 tag 不符都返回 `#(model, command.none())`。
3. **连续 `idx` 守护 `databar_pushed`（`:135-147`）**：
   只在 `data_bar.idx == bar_stream_chart.len(model.chart)` 时调 `bar_stream_chart.push`（内部走 `chart_projection.databar_to_chart_bar`），否则原样返回 `model`；`viewport` 与 `interval` 保留。

---

## 3. PDCA Check → Act：PLAN 与实测的偏差及修正（诚实留档）

### 3.1 PLAN §1.3 假设「`decode.bit_array` 能挡住非 `BitArray`」不成立 ⇒ 引入 `platform.try_call`
- BEAM 上 `gleam_stdlib` 的 `decode.bit_array` 底层判 Erlang `is_bitstring`，而 Gleam `String` 在 BEAM 上**就是** binary/bitstring。
  因此测试 3 的 `dynamic.string("not a bit array")` **通过了** `decode.bit_array`，返回 `Ok(<<"not a bit array">>)`，随后进入 `binary_to_term` 抛 `Badarg`。
- **测试真抓到了缺陷**：首版 GREEN 跑出 `228 passed, 1 failures`（测试 3 崩 `Badarg`）。
  但当时批量 shell 只写了 `set -e`、没写 `set -o pipefail`，`gleam test 2>&1 | tail -n 3` 返回了 `tail` 的 0 退出码，流程一度继续往后跑到机制脚本。**发现后未提交错误代码**，立即修复并改为所有批量脚本 `set -e -o pipefail`、测试日志写文件再判退出码。
- 修复：用 `plushie/platform.try_call`（`platform.gleam:75`，`plushie_ffi:try_call` 的 BEAM `try/catch` external，Plushie 运行时自身包用户回调同款机制）包住 `binary_to_term(bits)`，`Error(_) -> #(model, command.none())`。只忽略异常结果，不把 `Dynamic` 用于业务数据。修后 `229 passed, no failures`。

### 3.2 PLAN §3 的 G2 32→33 / allowlist 33→34 预期不成立 ⇒ 一出一进，实测仍 32 / 33
- `databar_pushed` 在 `update` 的 `Stream` 分支被真实调用（`src/view/chart_app.gleam:216`），**获得了 `src/` 读者、退出 G2 候选**；按门禁规则同步从 `DEAD-CODE-ALLOWED.txt` 删除 `databar_pushed` 行。
- `databar_feed_event` 只由外部数据泵调用、`src/` 内无跨函数调用方，**进入 G2 候选与 allowlist**。
- 净结果（本批 Step E 实测复核）：G2 候选 **32**（不变）、`DEAD-CODE-ALLOWED.txt` 非注释 **33**（不变）、`UNUSED-SYMBOLS.md` §1 总数 **33**（`databar_pushed` 行换成 `databar_feed_event` 行，同时把 `Model` 行号 `:57`→`:97` 等旧 Step B 行号核正）、§1.1 已接回备查 **4 → 5**；`DEBT-REGISTER.md` §1 入口数仍 **5**（`databar_pushed` 换成 `databar_feed_event`）。

### 3.3 PLAN §5 变异 3 预期（去掉 tag 检查靠 `<<1,2,3>>` 崩）被 `try_call` 改变 ⇒ 先补测试再变异
- 加入 `platform.try_call` 后，若只把 tag 比较改成恒真而测试 3 只有 `some_other_feed` + `<<1,2,3>>` 垃圾字节，`try_call` 会捕获 `Badarg` 并返回原 `model` ⇒ **去 tag 变异会假绿存活**！
- 按纪律先在纯 `test/` commit **`04ffa25`** 为测试 3 补「`tag: "some_other_feed"` 但 `value` 取自 `databar_feed_event(bar1)` 的合法 ETF `value`」断言（此时 `src/` 不动、测试仍 `229 passed`），使 tag 隔离由**断言本身**独立钉住。后续 M3 实测精确红于该新增行。

---

## 4. 运行时一次性探针（均不留在正式测试集，主仓裸跑保持 229）

1. **正式单测纪律**：4 个新单测 + 既有测试全部纯内存驱动 `update` / `databar_pushed` / `app.get_init`/`app.get_update`/`app.get_view`，不调 `main`、`plushie.start`、`testing.start`。裸 `gleam test` = **`229 passed, no failures`**。
2. **上游环境变量坑（22-16 PLAN 已记录，本批实测再证）**：
   `plushie_gleam 0.6.0` 的 `plushie_renderer_env_ffi.erl:get_env/0` 对全部 `os:env()` 值直接 `list_to_binary`，遇 WorkBuddy shell 注入的含中文环境变量 `CODEBUDDY_SKILL_TIERS` 抛 `badarg`（`testing.start`、`session_pool`、`bridge` 均经 `renderer_env.build` 触发）。
   规避：仅在一次性探针子进程前加 `env -u CODEBUDDY_SKILL_TIERS`（及隔离 worktree 需要的 `PLUSHIE_BINARY_PATH=<主仓预编译 renderer 绝对路径>`），不改第三方包源码。
3. **Mock 会话探针**（在隔离临时 worktree 干净 `ebin` 下跑）：
   `plushie/testing.start(chart_plushie_app(IntervalOneMinute))` → 三次 `testing.send_event(ctx, databar_feed_event(...))`（bar0、bar1、重复 bar0）→ `testing.model` 断言 `len == 2`、`latest_close == Some(105.25)` → `testing.tree` → `testing.stop`。
   结果：**`230 passed, no failures`，exit 0**，不弹 OS 窗口（默认 `mock` 后端走预编译 renderer 的 `--mock` 模式）。
4. **真实双实例并发探针**（隔离临时 worktree 用临时 `src/zz_live_probe.gleam` 跑 `gleam run -m zz_live_probe`）：
   - 两次 `plushie.start` 起 `inst_a` 与 `inst_b`（各自 `RestForOne` supervisor + `Bridge` + `Runtime` actor + renderer 子进程）。
   - 注意实测发现：`supervisor.start` 会把实例 supervisor **link 到调用进程**，若直接 `plushie.stop`（对 supervisor 发 `:shutdown`），退出信号会沿 link 传播杀掉调用进程（`Exit(Shutdown)`）。探针在 `start` 后对 `plushie.supervisor_pid(inst)` 调 `process.unlink` 隔离。
   - 向 `inst_a` 依次 `plushie.dispatch_event`：`bar0(101.0)`、`bar1(105.25)`、重复 `bar0(999.0)`、`tag="chart_feed"` 的非 ETF `dynamic.string("not an etf term")`、错误 tag 携带合法 `bar(2)` ETF 载荷；向 `inst_b` 发 `bar0(88.5)` 与跳空 `bar5(500.0)`。
   - 利用同一发送进程到同一 `runtime` 邮箱的 Erlang **FIFO** 语义，随后 `plushie.get_model`（同步 `GetModel` 回复）无需 sleep 即保证排在全部事件之后。
   - 断言结果：`LIVE_PROBE_OK`、exit 0——`m_a` 的 `len == 2` 且 `latest_close == Some(105.25)`，`m_b` 的 `len == 1` 且 `latest_close == Some(88.5)`（多实例不串流）；两实例 `get_tree` 均为 `Ok(Some(_))`（证明 `Stream` 分支走的是真实 `runtime.gleam` `InternalEvent` → `handle_event` → `update` → `view` → diff/patch 全链路）；`plushie.stop` 后 300ms 内干净退出。
5. **gleeunit 孤儿 `.beam` 教训（已清理）**：
   gleeunit 启动时按 `build/dev/erlang/glibe/ebin/*.beam` 扫描测试模块。临时探针测试源文件删除后，旧 `.beam`（`zz_probe_2216_test.beam`、`zz_probe_feed_test.beam` 以及前序会话遗留的 `zz_probe_plushie_live_test.beam`）仍会被编译/扫描执行并报 `Undefined`。已**只精确删除这几个孤儿探针 `.beam` 文件**（绝不删 `build/` 或 `build/dev`），主仓裸 `gleam test` 复核回 `229 passed, no failures`。
   另注意 gleeunit 模块名不含数字段时最稳（带 `_2216_` 的探针名出现过 atom 转换 `Undefined`）。所有临时 worktree 均已用 `git worktree remove --force` 清理，`git worktree list` 只剩主工作区。

---

## 5. 六门禁与四机制（Step E 主工作区实测，`bash` 跑脚本、`set -e -o pipefail`）

| 检查 | 结果 |
|---|---|
| `gleam format --check src test` | 通过（exit 0） |
| `gleam check` | 通过（exit 0，含 `test/`） |
| `gleam docs build` | 通过（exit 0） |
| `gleam export package-interface` | 通过（exit 0，`git status` 干净） |
| `gleam test` | **`229 passed, no failures`**（exit 0） |
| `gleam build --warnings-as-errors` | 总告警 **11** = 基线：IB `src/glibe/ib/sourcebar.gleam` **8** 条（909:3、910:3、912:3、919:3、921:3、977:3、978:3、980:3）+ `src/glibe/trading/trading_management.gleam` **3** 条（76:30、76:46、77:3，R115.1 挂账）。22-16 骨架临时 WAE **0** |
| `bash scripts/check-split-types.sh` | 绿：`R107: 无新的拆骨候选（21 个已登记）` |
| `bash scripts/check-dead-code.sh`（G2） | 绿：`G2: 无新的无读者候选（32 个已登记）`；`DEAD-CODE-ALLOWED.txt` 非注释 **33** |
| `bash scripts/check-dead-symbols.sh` | 绿：`DELETED-SYMBOLS: 无残留` |
| `bash scripts/check-provider-boundary.sh` | 绿：`内层零 provider import（扫描 32 个源文件）`；`src/glibe` 对 `plushie`/`bar_stream_chart` import 为 **0** |

---

## 6. 变异补证（4 个变异在 4 个互相隔离的临时 worktree 并行全新编译实测；全部真断言红）

全部在 commit `04ffa25` 干净副本上只改一行表达式，`wc -l` 验证行数不变（297 行），**无缓存陈旧、未动主仓 `src/` 或 `build/`、未删 build、未改时间戳**：

| 变异 | 位置与改法 | 实测结果 | 精确抓红的测试与断言 |
|---|---|---|---|
| **M1** 去掉连续 `idx` 守护（恒 push） | `chart_app.gleam:136` `data_bar.idx == bar_stream_chart.len(model.chart)` → `data_bar.idx >= 0` | exit 1，`227 passed, 2 failures` | `databar_pushed_ignores_non_contiguous_or_duplicate_idx_test`（`chart_app_test.gleam:226` `databar_pushed(m0, bar1) == m0`）；`chart_plushie_app_descriptor_init_and_update_accept_feed_events_test`（`:309` `m3 == m2`） |
| **M2** 守护方向反（拒绝正常下一根） | `:136` 改为 `data_bar.idx > bar_stream_chart.len(model.chart)` | exit 1，`223 passed, 6 failures` | `databar_pushed_grows_chart_immutably_and_keeps_viewport_test`（`:123`）、`view_returns_window_with_four_toolbar_ids_and_reacts_to_model_test`（`:212`）、`databar_pushed_ignores_non_contiguous_or_duplicate_idx_test`（`:226`）、`databar_feed_event_round_trips_databar_through_update_test`（`:251`）、`update_ignores_unrelated_stream_tag_and_non_bitarray_payload_test`（`:293` `let assert [_]`）、`chart_plushie_app_descriptor_init_and_update_accept_feed_events_test`（`:311` `let assert [_, _]`） |
| **M3** 去掉私有 tag 隔离 | `:210` `tag == chart_feed_stream_tag` → `tag != ""` | exit 1，`228 passed, 1 failures` | `update_ignores_unrelated_stream_tag_and_non_bitarray_payload_test`（`:283` `assert after_wrong_tag_etf == m1` —— 正是 `04ffa25` 新补的「错误 tag + 合法 ETF 载荷」断言；证明若无该补强本变异会被 `try_call` 掩盖存活） |
| **M4** 发送端 ETF 载荷损坏 | `:268` `term_to_binary(data_bar)` → `<<0, 1, 2>>` | exit 1，`226 passed, 3 failures` | `databar_feed_event_round_trips_databar_through_update_test`（`:250` `m1 == databar_pushed(m0, bar0)`）、`update_ignores_unrelated_stream_tag_and_non_bitarray_payload_test`（`:293`）、`chart_plushie_app_descriptor_init_and_update_accept_feed_events_test`（`:310` `len == 2`） |

- 诚实留档：M4 最初按计划写的 `term_to_binary(DataBar(..data_bar, idx: 0))` 因 `chart_app.gleam` 只 import 了 `type DataBar`（未 import 同名构造子）产生 `Unknown variable` **编译错误**（未跑成测试，不计为变异证明），随即改为不依赖新 import 的 `<<0, 1, 2>>` 载荷损坏重跑，拿到上述 `226 passed, 3 failures` 真红。
- 4 个变异 worktree 均已用 `git worktree remove --force` 删除，主工作区 `git status` 干净。

---

## 7. R117.3（owner「application in Elixir is very different」）落点

- 已在 `docs/RULINGS.md` R117 下新增 **R117.3**（含 owner 原话逐字、`elixir` 实测 `Application` callbacks/`__using__`/`ensure_all_started` 等事实、owner `exib/mix.exs` 与 `exib/lib/exib/application.ex` 源码行号证据）并在 R117.1 第 1 条加修正指引。
- 核心结论：Elixir `Application` = `use Application` behaviour（`start/2` 起根监督树）+ `def application [mod:, extra_applications:]` 声明 + OTP application controller 管理的**节点级唯一**生命周期（支持依赖顺序、env 配置）；**不是**多实例句柄，也不只是一个 `.app` 资源文件。Plushie `App` 只是不可变 MVU 回调描述值，`plushie.start` 多次得到多个独立监督子树 `Instance`，每个 `Instance` 不是一个 `application`。
- 已同步清理 `src/view/chart_app.gleam` 模块头 `application descriptor` 等措辞与 `DEVELOPER_GUIDE.md:43`；commit `67bb263`。
