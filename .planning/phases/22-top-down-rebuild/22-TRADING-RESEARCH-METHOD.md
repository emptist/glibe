# 22-TRADING-RESEARCH-METHOD — Binance 手工与自动交易 types 研究及设计方法（任务 22-13）

> **触发与节奏（owner 2026-12-31 00:29，R115.1）**：这是**分析与设计工作**，**等积分足够时再做**。
> 本次（2026-12-31）只落方法文档与任务卡，**不写交易研究代码、不填交易 body、不查网络改仓**。
> 启动条件：owner 明确给积分/让继续 22-13，或 Checkpoint C 后进入交易部门实现前。

## 1. 目标与不可违背的边界（出处：R115.1、R85/R86/R108/R107/R50）

1. **先懂真实交易模块，再谈 types**：交易行为严格按 **broker API** 做；所有交易 type 的字段必须能指回 **Binance 官方 API 报文/字段** 或 owner 原话规则，**禁止凭空发明通用订单模型**。
2. **反 OOP、反过早统一抽象**：不做跨 broker 通用的 `Order` / `AccountEntry` / `Position` 包装层去抹平 IB 与 Binance；各 broker 用自己的 type（R85 `Account` 挂 `Broker` 且各 provider 自己文件；R86 `Broker` = provider 身份；R108 原生 type 反映源真实形状）。「有意义才抽象，而且是以后的事」。
3. **Binance 为主，不是 IB 为主**：IB 相关类型/经验只作参考对照，设计落点以 Binance 为主；要覆盖 **手工交易（manual）与自动交易（auto）两条路径**。
4. **纯领域模型边界不破**：BEAM 单 target（Gleam `erlang`），禁 JS；不在纯领域层塞 socket 轮询循环或违反 R33 的 actor/clock 驱动；网络 I/O 壳与纯映射/决策函数分离（R84：Binance history=HTTP、realtime=WS）。
5. **与 R112 分层一致**：分析部门产出 `Action { Buy | Hold | Sell | Watch }`（analysis phase）。自动路径如何把 `Action` 翻译成 Binance 下单行为、手动路径如何先过价格把关再下 Binance 单，都属于本研究要给出的**真实调用链与类型**，不再用一个预先拍脑袋的 `AccountEntry` 罩住两者。
6. **价格把关是交易前的独立检查**：`src/glibe/trading/price_filter.gleam`（buy 看 `yangleaf_cma`、sell 看 `yin_leaf_cma`、容差 owner 逐字 `0.2% +/-` = `0.002`、只返回静默执行或语音确认两态）保留为下单前的把关步，但其「确认后向 broker 发什么单」接 Binance 真实下单类型（确认后成交价 Q64 owner 曾 parked，研究时回查原话，不擅自实现 parked 项）。

## 2. 必读输入与精确入口（路径已于 2026-12-31 核实存在）

### 2.1 seib（CoffeeScript，owner 早期 IB 实盘体系）
根目录：`/Users/jk/gits/hub/tools_ib/seib`（参考其交易设计，不把 IB wire 细节当 Binance 答案；遵守 owner 对 hy4 内容的禁用纪律——只看 owner 自己的代码/文档）
- 下单与撤单主文件：`src/ib_placeOrders.coffee`（查 `placeOrder` / `cancelOrder` / 数量计算 / 半仓逻辑）
- 账户、资金、持仓：`src/clientAccount.coffee`、`src/asecurityPosition.coffee`、`src/e_fundAccount/`（目录）
- 信号到下单的驱动与 socket 边界：`src/tradesignal.coffee`、`src/seibsocket.coffee`、`src/optOperator.coffee`、`src/ib_all.coffee`
- 接口级最小用例（看「最起码需要哪些东西」最直接）：
  - `ibtests/placeOrders.coffee`
  - `ibtests/reqPositions.coffee`
  - `ibtests/reqAccountSummary.coffee`
  - `ibtests/reqAccountUpdates.coffee`
  - `ibtests/reqCurrentTime.coffee`（IB 端时钟/时延校验用途）

### 2.2 ibOptions（Python，IB 旁支——只参考交易机制，结构不移植，遵 R34/R42 边界）
根目录：`/Users/jk/gits/hub/ibOptions`
- 自动/手工交易与策略执行：`simple_auto_trading.py`、`ibstrategy.py`、`mystrategy.py`、`trading_group.py`
- 账户/代理/异步与价差单：`ib_agent.py`、`ib_agent_async.py`、`spreads.py`

### 2.3 glib（冻结参照）与 glibe 仓内已有记录
- `glib/docs/RULINGS.md:2718`：owner 逐字 *"现价购买 spy 半仓，系统会自行计算"*（含半仓语境；查前后文确认适用资产与触发方式）。
- `glib/docs/RULINGS.md` 内搜 `manual` / `voice` / `语音` / `Q64` / `Order` / `Binance` / `账户`：把 2026-11-01 价格过滤长段与 Q64 parked 原话找齐。
- glib 冻结 `src/` 中 trading / account / broker 相关模块（只读参考归属与读者，不照抄 IB 形状）。
- 本仓：`docs/QUESTIONS-2026-12-08-trading-path.md`、`docs/RULINGS.md`（R32/R33/R50/R80/R85/R86/R95/R107/R108/R112/R114/R115）、`.planning/phases/12-datasource-completeness/12-00-PLAN.md`（owner 原话：*"Binance功能必须完整，因为他是最后防线"*）。
- 本仓代码现状（只读）：`src/glibe/broker.gleam`、`src/glibe/desk.gleam`、`src/glibe/binance/account.gleam`（现 `BinanceAccount` 0 字段）、`src/glibe/binance/{kline,history,realtime}.gleam`（现 HTTP 路径均为现货 `/api/v3/...`）、`src/glibe/trading/{price_filter,trading_management}.gleam`、`src/glibe/action.gleam`。

### 2.4 Binance 官方 API（研究时必须查现行官方文档，不靠记忆写端点/字段）
- **现货 Spot REST**：下单 `POST /api/v3/order`、测试单 `POST /api/v3/order/test`、撤单 `DELETE /api/v3/order`、查单 `GET /api/v3/order`、账户 `GET /api/v3/account`、成交历史 `GET /api/v3/myTrades`、交易规则与过滤器 `GET /api/v3/exchangeInfo`（`lotSize`/`minQty`/`stepSize`/`MIN_NOTIONAL`/`NOTIONAL`/价格精度/tickSize）、限频与 `429/418` 头、签名（HMAC SHA256、`timestamp`/`recvWindow` 与 serverTime 同步）。
- **现货 User Data Stream（WS）**：listenKey 创建/保活/关闭、`executionReport`（订单状态、成交数量/价格、佣金）、`outboundAccountPosition`（余额变动）——这是「下单后账户与持仓如何真实更新」的依据，避免纯领域层拍脑袋自改余额。
- **范围核实项（先查证据再决定要不要问 owner）**：仓内现有 Binance 代码全部是**现货 `/api/v3`**。合约（USDⓈ-M futures `/fapi/...`）与现货的下单/持仓/杠杆类型差别很大。研究第一步先查 seib/ibOptions 与 RULINGS 是否定过现货或合约范围；若全部证据只支撑现货且 owner 未要求合约，按现货设计并在文档写明边界；若发现两条 owner 原话冲突或确属未定的业务范围，才按 R113/R114 写进 `PENDING_DECISIONS.md`。

## 3. 研究步骤（严格按顺序，前一步没产出文档不进下一步）

1. **画 seib 与 ibOptions 的真实交易链路表**（只读，产出一张表，每格带 `文件:行号` 引用）：
   列固定为：`环节 | seib 怎么做（文件:行号） | ibOptions 怎么做（文件:行号） | 输入数据从哪来 | 产出去哪`。
   行至少覆盖：① 自动信号触发 → 下单；② 手动指令触发 → 价格把关/确认 → 下单；③ 数量/比例计算（半仓等，含资金/持仓来源与取整步长）；④ 下单参数（交易对、方向、市价/限价、数量/金额、精度与最小名义价值、timeInForce 等）；⑤ 撤单与改单/重试；⑥ 下单回报与部分成交处理；⑦ 账户余额/持仓查询与推送更新；⑧ 拒单/限频/网络超时的失败表达。
2. **把链路表逐项映射到 Binance API**（产出第二张表：`环节 | Binance REST/WS 端点或事件 | 必需请求字段与类型 | 关键响应字段与类型 | 限频/签名/精度约束 | 官方文档 URL`）。
   - 明确标注：哪些字段是 Binance 原生有的，哪些是系统内必须计算的；**不许为了对称 IB 而造 Binance 没有的字段**。
   - 确认手工与自动是否最终都调用**同一个 Binance 原生下单函数/请求 record**：是，就复用 Binance 自己的下单请求类型；差异放在「下单前的触发与价格把关」处，而不是在外面包一个跨源通用 `AccountEntry`。
3. **盘点并裁定 glibe 现有交易相关 type 的去留**（对照 Phase 22 处置表写结论，不在研究前动代码）：
   - `src/glibe/trading/trading_management.gleam` 的 `AccountEntry`（`AccountEntryStrategy`/`AccountEntryManual`）与 `account_entry_applied`：**默认候选 = 替换或移 `deprecated/`**，理由是 R115.1 禁止预先抽象普遍入口；若研究后发现某个 Binance 本地 record 确有意义且读者真实，按证据命名并写明出处。
   - `src/glibe/binance/account.gleam` 的 `BinanceAccount`：字段来自第 2 步账户接口与 user data 流，**不再让 owner 凭空报字段名**（原 `PENDING_DECISIONS` 账户字段项因此关闭转本任务）。
   - `src/glibe/action.gleam` 的 `Action`：保持分析部门四态不动（R112），写清自动路径在何层把 `Action` 转为 Binance 下单意图（R50 归属：谁持有谁转换，不让 `Desk` 或 `Timeframe` 干 `Broker` 的活）。
   - `src/glibe/trading/price_filter.gleam`：保留纯把关函数定位，核清它被哪条手动路径在哪个边界调用（手动意图不挂 `Timeframe` 字段，S7）。
4. **产出 Binance 交易 types 与函数签名骨架方案（纯文档 + S12 式临时探针编译验证）**：
   - 每个 type 写：全名、构造子（遵 R21 前缀；若照抄 Binance 枚举值需在文档注明出处与映射）、逐字段名/类型/官方出处、谁读谁写（R47）、归属文件（provider 侧放 `binance/` 或 broker 边界模块，遵 R50/R80/R85）。
   - 检查 R107（不拆 record 传字段、不用无名 tuple）、R49/R90（命名禁 `new`/`create`/`make`/`from(..)`）、R103（中间状态用 record helper）。
   - 在 `/tmp` 建独立 Gleam 探针工程（照 22-05 `s12-probe/` 法）验证签名编译通过，不提前改主仓 `src/`。
5. **向 owner 交付设计审阅并停下**（遵守 owner 2026-11-30 规矩：设计思路、计划和代码文档写好即停，过审后再进 GDLTDD RED→GREEN body）：
   - 产出 `22-13-PLAN.md`（含类型清单、模块归属、手动/自动两条 RED 测试矩阵——全部用手工构造的假响应/假事件测纯映射与决策，**测试绝不发真实下单请求**）。
   - 把本研究新发现且确实只有 owner 能答的业务规则（若研究后仍有剩余）写入 `docs/PENDING_DECISIONS.md`，不在对话列选项（R113/R114）。

## 4. 研究完成的验收判据（缺一条不算完成）

- seib / ibOptions 链路表有真实 `文件:行号`，不是凭文件名猜的总结；每条结论标明归属（owner 代码 / 官方 API / AI 推断）。
- Binance 手工与自动交易各自的 type 清单每个字段都能指到 Binance API 字段或 owner 原话；**不存在跨 broker 通用 `Order`/`AccountEntry` 式假抽象**。
- 数量计算（含「半仓」适用条件与 Binance `stepSize`/`minNotional` 处理）、签名与时间戳同步、`429/418` 与拒单处理、成交回报驱动账户更新，都有明确类型承载位置。
- `trading_management.gleam` / `AccountEntry` 处置结论明确并写回 `22-00-MASTER-PLAN.md` 处置表与 `DEBT-REGISTER.md`；骨架欠账无假绿。
- 网络壳（HTTP 下单、WS user data）与纯领域转换/决策分离；WAE 不新增未登记 `todo`；单测全离线。
