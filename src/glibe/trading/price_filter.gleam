//// Manual price filter (owner Chinese 「价格过滤」/「手工交易需要系统把关」):
//// a pure, system-side check that holds an unsuitable manual price BEFORE it
//// reaches the broker (S6). Implements task 22-04 of
//// `.planning/phases/22-top-down-rebuild/22-00-MASTER-PLAN.md`.
////
//// PROVENANCE — RULES are owner verbatim (checked in 22-02-SIGNAL-CONTRACT.md §4):
//// - Manual-only, not automatic: owner [2026-11-01] (`glib/docs/RULINGS.md:2716`)
////   *"注意价格过滤，是针对手工交易的，无论手工交易是来自声控 app端还是 web 端…"*.
//// - Block first, before broker: owner [2026-11-01] (`glib/docs/RULINGS.md:2739-2740`)
////   *"手工交易需要系统把关，不合适的命令，会被价格过滤修正，其实就是先拦住。"*
//// - Two outcomes: owner [2026-11-01]
////   (`glib/docs/reference/swift-voice-app-boundary-2026-11-01.md:73`)
////   *"并且以上价格都会利用strategy设定和 leaf cma等技术指标把控，滤除错误价格
////   （发现问题则语音确认，否则静默执行）"* and `:171` *"因此，会最大限度确保操作正确，
////   减少互动确认要求，加快操作速度"*. This pure module returns ONLY the two-state
////   judgement; it plays NO audio and touches NO account.
//// - Reference line & direction: owner [2026-11-01] (`glib/docs/RULINGS.md:2717`)
////   *"买入一般是借助某个周期的 yangleaf_cma低于等于或略高于他，卖出则是借助某一个周期
////   的 yin_leaf_cma 高于等于或略低于他"*. Caller supplies the reference CMA of the
////   leaf matching the side at the interval the user currently switched to
////   (owner [2026-11-01] `glib/docs/RULINGS.md:2714` *"操作具体依据哪一个 interval
////   是用户根据当时需要随时切换的"*). Selecting `yang` vs `yin` leaf CMA (or the
////   temporary MA / 7-band Bollinger fallback of `glib/docs/RULINGS.md:2650-2651`,
////   *"有些情况要暂时先用均线和增强的布林线（7条线）来作为价格过滤依据"*) is the
////   CALLER's job — this module never guesses which line to read.
//// - Tolerance: owner [2026-11-01] answered `"b) 0.2% +/-"`
////   (`glib/docs/RULINGS.md:2715`) ⇒ `default_tolerance = 0.002` of the reference
////   CMA, carried as a field on the request so a caller can still pass another
////   value without a magic literal hidden in a body.
////
//// NAMING PROVENANCE: owner gave the Chinese concept names and leaf field names
//// (`yangleaf_cma`, `yin_leaf_cma`), NOT English type names. `PriceSide`,
//// `PriceCheckRequest`, `PriceCheckResult` and the constructor spellings below
//// are named from those Chinese rules (R13 closed sets, R21 type-name prefix);
//// they are explicitly NOT attributed to owner as verbatim English names.
////
//// EXPLICIT NON-GOALS: no `Order` / `Fill` / `Execution` type (not named verbatim
//// by owner, master plan §3.2); no post-confirmation fill-price logic (owner Q64
//// parked 2026-11-02: *"这个问题等到你做交易模块之前再说"*, `glib/docs/QUESTIONS.md:20`);
//// no `Timeframe` field (S7); no `Account` read.
////
//// READS: only its own PriceCheckRequest argument (pure comparison over numbers).
//// WRITES: returns one PriceCheckResult to the caller (wiring into manual order
//// entry awaits 22-13 / R115.1; no account is touched and no audio is played).
////
//// R19 / GDLTDD status: check body filled in 22-10 (RED 77e5084 to GREEN).

/// Default tolerance recorded from owner `"b) 0.2% +/-"` (0.2% of the CMA).
pub const default_tolerance: Float = 0.002

/// Which side of a manual trade is being checked; buy and sell use opposite
/// inequalities and different leaf CMAs (owner L2717). Prefixed constructors
/// keep these distinct from `glibe/action.Action`'s bare `Buy` / `Sell` (R21).
pub type PriceSide {
  /// Manual buy check: compares against the reference (yang leaf) CMA from above.
  PriceSideBuy
  /// Manual sell check: compares against the reference (yin leaf) CMA from below.
  PriceSideSell
}

/// The three facts one price check reads, kept in one record so `check` does not
/// flatten a record into bare parameters (R107). `tolerance` is a fraction of
/// `reference_cma` (`default_tolerance` = 0.002); `reference_cma` is the CMA the
/// caller selected for the side and the user-chosen interval.
pub type PriceCheckRequest {
  PriceCheckRequest(
    side: PriceSide,
    price: Float,
    reference_cma: Float,
    tolerance: Float,
  )
}

/// The two outcomes of manual price filtering: pass silently, or stop and ask
/// for voice confirmation (owner *"发现问题则语音确认，否则静默执行"*).
pub type PriceCheckResult {
  /// Price is within tolerance of the reference CMA: execute without asking.
  PriceCheckSilent
  /// Price is outside tolerance: hold before broker and require voice confirmation.
  PriceCheckVoiceConfirmation
}

/// Judge one manual price against its caller-supplied reference CMA.
///
/// Spec (owner inequalities L2717, tolerance L2715):
/// - `PriceSideBuy`  ⇒ `PriceCheckSilent` iff `price <=. reference_cma *. (1.0 +. tolerance)`, else `PriceCheckVoiceConfirmation`;
/// - `PriceSideSell` ⇒ `PriceCheckSilent` iff `price >=. reference_cma *. (1.0 -. tolerance)`, else `PriceCheckVoiceConfirmation`.
///
/// Pure and total: reads neither `Timeframe` nor `Account`, performs no IO, and
/// never modifies the requested price.
pub fn check(request: PriceCheckRequest) -> PriceCheckResult {
  case request.side {
    PriceSideBuy ->
      case
        request.price <=. request.reference_cma *. { 1.0 +. request.tolerance }
      {
        True -> PriceCheckSilent
        False -> PriceCheckVoiceConfirmation
      }
    PriceSideSell ->
      case
        request.price >=. request.reference_cma *. { 1.0 -. request.tolerance }
      {
        True -> PriceCheckSilent
        False -> PriceCheckVoiceConfirmation
      }
  }
}
