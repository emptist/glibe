# Phase 16 / Plan 01 Summary — S12 变体 vs 独立空框架实验

**实测了三套 provider 骨架：推荐方案 C（变体 Broker + 各自独立 Account）——唯一同时满足 L5077 单 Dict 与 R85 账户独立的形状，代价是 accounts 字段需 match variant（编译器实测）。**

## Accomplishments
- 三个隔离 erlang probe 建在 `/tmp/glibe-shape-probe/{variant,separate,hybrid}/`，字段取自真实
  `binance/kline.gleam`（12 native）与 `ib/sourcebar.gleam`（8 官方），非凭空造。
- **补测方案 C**：初版只测 A/B，我发现 A 把 Account 做成 union 才判违规是实验缺陷——
  Gleam 允许变体同名字段不同类型。补建 hybrid probe 实测，修正了结论。这正是 S12 的价值。
- 三方案 `gleam check` 均 exit 0（骨架层）；WAE 逐条记录，不 bulk `_` 静音。
- **决定性编译器证据**：方案 C 直读 `broker.accounts` → `error: Unknown record field`，
  *"not defined consistently across all variants"*（`/tmp/probeC-field.out`）——
  证实 gleam-core §3 的字段访问约束，这是 C 的真实成本。
- A 淘汰（union Account 违反 R85 逐字）；B 满足 R85 但放弃 L5077 单 Dict；
  C 两者都满足但读写 accounts 需 match variant。推荐 C，标推断，不冒充裁决。
- FINDINGS 按 DESIGN §5 四判据 + 三方案表逐条对比，tradeoff 不掩盖。

## Files Created/Modified
- `.planning/phases/16-top-down-structure/16-01-FINDINGS.md` — 三方案实测判定 + tradeoff
- `/tmp/glibe-shape-probe/{variant,separate,hybrid}/src/*.gleam` — A/B/C 三套骨架
- 正式 `src/`：零改动（工作树里两条 src 改动是 owner 原有批注，未触碰）

## Decisions Made
- 推荐方案 C（变体 Broker + 各自独立 Account）作为 16-02 的形状基础：唯一同时满足
  L5077 单 Dict 与 R85 账户独立；match variant 的成本由编译器实测确认，如实记录。
- A 淘汰（union Account 违反 R85）；B 保留为备选（若 owner 抽查时偏好"放弃单 Dict"）。
- Account 不做 union（R85 逐字），三方案无争议。

## Issues Encountered
- probe 初始误用 `gleam_time.Timestamp`（独立依赖，未联网）→ 改本地占位 `Timestamp(Int)`，
  仅形状相同；FINDINGS 已注明真实代码用 gleam_time。
- WAE 骨架 warning 未 bulk `_` 静音（GDLTDD.md:27），逐条记录到 FINDINGS。

## GDLTDD 六步自检
- 步①②③（Doc/Types/Skeleton）：两 probe 均有 `////` + closed type + 完整签名 + `todo`；✅
- 步④ RED / ⑤ GREEN：**本 plan 按 owner S12 只到骨架**（实验判定，不填 body）——
  RED/GREEN 属 16-02 起的实现 plan；此处不假称走完。
- 步⑥ Check：两 probe check 0、WAE 逐条记录、FINDINGS 可追。✅

## Next Step
16-02：按 FINDINGS 推荐（方案 B）落正式 Desk/Broker/Account 骨架，保留 L5077 张力文档。
