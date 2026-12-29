//// The strategy's decision on one analysis bar: `Action`, four values only.
//// Implements `.planning/phases/22-top-down-rebuild/22-00-MASTER-PLAN.md` task 22-04.
////
//// PROVENANCE (all verified against owner verbatim, see 22-02-SIGNAL-CONTRACT.md
//// and R112 in `docs/RULINGS.md`):
//// - Four values `Buy / Hold / Sell / Watch`: owner verbatim
////   (`docs/conversation_wechat.md:5579` `Action { Buy Hold Sell Watch }`).
//// - One type only (`Action` is the same thing as the old signal word, one name
////   in code): owner verbatim (`:6375` *"Action itself is the same as Signal,
////   but a different name."*).
//// - Type name = `Action`, NOT `Signal`: owner verbatim (R112 S1,
////   2026-12-29 22:17): *"S1， Action （signal属于 trading phase, this is
////   analysis phase, action is telling what action will the strategy will take)"*.
////   So this type lives in the analysis domain (`glibe/action.gleam`), NOT under
////   `glibe/trading/`, and NO second synonym type is built.
//// - Constructor spelling: owner chose option 甲/乙 explicitly labelled in
////   `22-02-SIGNAL-CONTRACT.md` §2 / PENDING_DECISIONS S1 as type `Action` with
////   bare constructors `Buy / Hold / Sell / Watch` (L5579 literal spelling).
////   This is an explicit R112 naming for this one type; `R21` prefix style is
////   kept everywhere else (e.g. `price_filter.PriceSideBuy`).
//// - Where it is written: on the bar being worked on (owner R39: *"数据来到我们的
////   系统，合格的sourcebar变成working databar，从头到尾所有运算处理决策都在这个
////   databar working中完成，之后他就被working databar archieved"*,
////   `docs/RULINGS.md:1681`; L7182 `working_databar` is the strategy's focus).
////   Planned field in 22-06: `DataBar.action: Action` (field name `action` per
////   S1/R102 — currently named `signal` of the legacy 3-state type; exact list of
////   affected files/tests is in `.planning/phases/22-top-down-rebuild/22-04-PLAN.md`).
////
//// HOLD / WATCH RULE (R112 + R112 补正, owner verbatim 22:27):
//// *"上一根 action 是 Buy/Hold ⇒ Hold；不是 Buy/Hold ⇒ Watch （所以，第一根是Watch，
//// 不变）"*. Applied by the strategy step when it does not emit `Buy` or `Sell`:
//// read `Timeframe.archived_databar.action` (O(1) field read, NO `databar_dict`
//// lookup — R110, and `archived_databar` was made for strategy analysis by owner
//// R93 *"也能方便某些技术指标计算以及策略分析"*); `None` (first bar) ⇒ `Watch`.
//// Therefore NO extra duplicate `last_action` field is needed on `Timeframe`
//// (22-05 contract verifies the pipeline order: strategy runs before archiving).
////
//// READS: nothing outside this module.
//// WRITES: `Action` (consumed by `DataBar` in 22-06 and by the trading department).
////
//// R19 / GDLTDD status: SKELETON ONLY. Both codec bodies are `todo` until the
//// 22-06 RED tests pin the four wire round-trips; wire words are lowercase
//// `"buy" | "hold" | "sell" | "watch"` (boundary-only spelling, R21).

/// The closed set of four actions a strategy can write on a bar (R13; R112 S1).
pub type Action {
  /// Strategy's buy action.
  Buy
  /// Previous action was `Buy` or `Hold` and neither buy nor sell fired (R112 补正).
  Hold
  /// Strategy's sell action (yang branch exit; no `Call`/`Put` per R94).
  Sell
  /// Neither buy nor sell fired and previous action was `Sell`/`Watch` or none (first bar) (R112 补正).
  Watch
}

/// The boundary / wire word of an `Action` (codec-only spelling, R21; body filled
/// in 22-06 after RED pins `"buy"` / `"hold"` / `"sell"` / `"watch"`).
pub fn to_string(action: Action) -> String {
  todo as "22-04 Action.to_string skeleton; wire words pinned by 22-06 RED"
}

/// The reverse half of the codec: read a wire word into an `Action`, or `Error(Nil)`
/// for any word outside the four-value closed set (body filled in 22-06 after RED).
pub fn from_string(word: String) -> Result(Action, Nil) {
  todo as "22-04 Action.from_string skeleton; wire words pinned by 22-06 RED"
}
