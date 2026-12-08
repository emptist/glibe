# Phase 16 / Plan 02 Summary — provider 专属 Account 类型落各自 folder

**落地 BinanceAccount / IBAccount 两个独立类型到各自 provider 文件夹，测试 145→147，R85 账户不通用由编译器钉住。**

## Accomplishments
- `src/glibe/binance/account.gleam`：`BinanceAccount` 类型（无字段，等真实消费者，R26/R32）。
- `src/glibe/ib/account.gleam`：`IBAccount` 类型，与 Binance 不同类型。
- `test/provider_account_test.gleam`：2 个形状测试 pin「两账户类型不同」——跨类型赋值是
  编译错误，R85 *"两个账户可以通用？？？？"* 由编译器强制，不是注释声明。
- 六门禁：format/check/test/docs/export 全 0；WAE exit 1 但**仍是原有 8 条 IB skeleton**，
  本次零新增 warning（逐条确认 `grep '^warning:'`）。

## Files Created/Modified
- `src/glibe/binance/account.gleam`（新）
- `src/glibe/ib/account.gleam`（新）
- `test/provider_account_test.gleam`（新）
- 正式 `src/` 其余文件零改动；owner 的 4 条批注（desk_ingest/timeframe）未触碰。

## Decisions Made
- 按 16-01-FINDINGS 方案 C：Account 不做 union（R85 逐字），各 provider 独立类型落各自 folder。
- 实测踩坑并修正：`account` 模块 leaf 重名需 `as` 别名导入（Gleam 模块命名空间按末段去重）；
  探针先验证语法再落正式文件，未在正式文件反复试错。
- **Broker 变体化拆出为 16-04**：实测发现其复杂度（`get_account` 分 provider、标签模式 match、
  birth 需显式身份）超出"只建骨架"，按 atomicity 拆分，不硬塞进本 plan。

## Issues Encountered
- 类型别名 vs 构造器同名、模块 leaf 重名两次编译错误 → 用模块别名 `as baccount/iaccount` 解决；
  每次都先用 `/tmp` 探针验证语法，符合 gl-center "不凭记忆写 Gleam"。
- 无 stale cache 误判（清 `build/dev` 后错误一致，确认是真实语法问题）。

## GDLTDD 六步自检
- ① Doc（两个模块 `////`/`///` + READS/WRITES R47）✅
- ② Types（两个 closed type，无字段）✅
- ③ Skeleton（构造器即完整定义，无 fn body）✅
- ④ RED→⑤ GREEN：本增量为纯类型 + 形状测试，测试随类型一次绿（无 todo body 可填），
  如实记录：**未走"todo crash RED→填 body GREEN"**，因为无函数体。
- ⑥ Check：六门禁全跑，测试 commit 在前、实现 commit 在后 ✅

## Next Step
16-04：`Broker` 变体化 + 分 provider 读写 + `desk.broker_at` 显式身份（基于 16-01-FINDINGS 补测 3）。
之后 16-03（自动/手动两路径）、Phase 17/18/19。
