# 记录 — seib 的「一个股票一个进程」与 glibe 将来的多进程问题（2026-12-08）

> **为什么要写**：owner 本次原话 *"我在seib中是利用早期 electron 的不同tab不同process来使用多进程的，
> 一个股票一个进程。将来在glibe中也会面临这个问题，现在研究一下也可以。不过如果工作量大，
> 可以留下记录，到时候详细测试研究。"*
> 按 owner 的分寸：本文只做**证据级调研 + 定性 + 映射推断 + 边界记录**；
> **不现在做多进程实测**，那留到 glibe 需要真并发时按 GDLTDD + 实测立项。
>
> **证据分级**：§1 seib 代码事实；§2 owner 本次逐字；§3 推断（明确标注）；§4 留给将来的任务边界。
> 本文不改代码、不改 RULINGS、不设待裁决问题。

---

## 1. seib 的事实（代码可证，非推断）

| 事实 | 证据（seib `src/e_main.coffee`，Electron 主进程） |
|---|---|
| 一个股票代码 = 一个 `BrowserWindow`（Electron 里每个 BrowserWindow = 独立 renderer process） | `createSecurityWindow` 每次 `new BrowserWindow`（`:364-375`），按 `secCode` 建；`secWCIdContracts` 把 `webContents.id ↔ contract` 映射（`:91,105`） |
| 数据按进程定向投递 | `win.webContents.send('main:請生成證券', …)`（`:397`）；`ib?.getIBRealtime(secCode, win.webContents, …)`（`:399`）；路由靠 `webContents.id`（`:376,650`） |
| 关窗 = 结束该股票的进程、取消订阅 | `win.on 'close'` 里 `send('main:processQuiting', secCode)` + `ib?.cancelReal(win.webContents)` + `rmSecWebContents(secCode)`（`:403-411`） |
| 主进程与 renderer 的取舍是显式设计 | 文件头注释：*"本版與之前版本的重大不同就是將 ib socket 加 mainAccount 放置於 main process 避免 data 在中間人介入下多邊傳輸"*（`:1`）；dashboard 是单独 process 管数据库（`:45`） |

**读法**：owner 说「不同 tab 不同 process、一个股票一个进程」——代码层面的准确表述是
**「一个 secCode 一个 BrowserWindow / renderer process，主进程按 webContents.id 路由并投递数据」**。
「tab」是口语说法，seib 实现是独立窗口。

---

## 2. owner 本次逐字（意图与分寸）

- *"我在seib中是利用早期 electron 的不同tab不同process来使用多进程的，一个股票一个进程。"* —— 陈述历史做法。
- *"将来在glibe中也会面临这个问题，现在研究一下也可以。"* —— 定性：glibe 将来会遇到同构问题，现在做证据级研究。
- *"不过如果工作量大，可以留下记录，到时候详细测试研究。"* —— 分寸：详细实测**不在现在**；本文件就是这条要求的产物。

---

## 3. 对 glibe 的映射（推断，不得冒充裁决）

1. **同构处**：seib 的「一股票一 renderer process」与 glibe 的「一 broker × instrument × interval 一进程」
   是**同一个第一性原理的两个表达**——并行单位 = 进程、单进程串行（见
   `BEAM-RUNTIME-AND-RESOURCE-POLICY.md`）。seib 用 Electron 的 OS 进程实现，glibe 用 BEAM 轻量进程实现，
   载体不同、原理相同。
2. **不同处（不可直接照搬）**：
   - Electron renderer 是**重**进程（Chromium + JS 运行时）；BEAM 进程**轻**，一个核可跑成千上万。
     所以 seib 按「股票（窗口）」切进程是 UI 边界所迫；glibe 不必照「窗口」切，而应按**计算单元**切
     （broker × instrument × interval），粒度更细、成本更低。
   - seib 的数据路由是**主进程→webContents.id  send**（跨 OS 进程、消息要序列化）；
     glibe 是 BEAM 进程间消息（term 拷贝，见 `RETEST` 边界说明），机制不同。
   - plushie 侧的窗口并行是「一 App = 一 MVU loop = 一进程」（另见同主题辨析）；
     那是 **GUI 层**，与 glibe 的**计算层**多进程是两个问题，不能混为一条。
3. **约束仍适用**：owner 的「克制分布式」（CPU 百分比上限 + GPU 保留）对 glibe 计算层成立；
   seib 时代的机器假设与现在不同，不能按老经验无限开进程。
4. **现在不作任何实现决定**：本文不决定 glibe 的进程切分粒度、不写空架子、不改 `src/`。
   真要落地时按 GDLTDD：先出 issue/design/plan，再实测进程数、消息拷贝成本、与 1.31 μs/bar 基线
   的关系，且必须服从 CPU 百分比上限。

---

## 4. 留给将来的任务边界（owner 授权「到时候详细测试研究」）

将来触发条件：glibe 真正需要多 broker / 多 instrument / 多 interval 同时在线计算时。
届时要测、现在不测的项：

- 进程切分粒度：broker × instrument × interval 各一进程 vs 按 instrument 聚合 vs 其它——
  用 GDLTDD 空框架实测，不预设。
- 消息成本：SourceBar 跨进程投递的 term 拷贝 vs 单进程 `desk_ingest` 直喂；进程边界放在 ingest 前还是后。
- 资源上限：CPU 百分比上限下可同时跑多少进程；与 plushie 渲染侧的 GPU 占用是否互相牵制（owner 口径：
  GPU 政策只影响 plushie，glibe 计算纯 CPU——但同机并发仍要实测）。
- 与已测基线的关系：`RETEST` 的 1.31 μs/bar 是单进程数；多进程下吞吐 = 进程数 × 单进程吞吐 − 调度/拷贝开销，
  不是简单相乘。

---

## 5. 边界

- §1 是 seib 代码事实（行号可核）；§2 是 owner 本次逐字；§3/§4 是推断与任务边界，**不得冒充 owner 裁决**。
- seib 是 Python/CoffeeScript 侧支（R34），结构不移植到 glibe；本文只取其「并行单位=进程」的原理佐证。
- 本文不改代码、不改 RULINGS、不设待裁决问题；只作将来立项时的证据入口。
