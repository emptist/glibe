//// The process-state container for indicators. Implements
//// `.planning/phases/15-state-dict/15-01-PLAN.md` Task 1.
////
//// R92 (owner 2026-06-06, `docs/RULINGS.md` R92「定案汇总」): indicator process
//// state moves OUT of the wide `DataBar` record into ONE small dict, so the
//// stream computes into a small structure and assembles a flat `DataBar` once
//// at the end instead of copying the 26-field record eight times per bar
//// (`docs/ISSUE-2026-12-06-perf-state-dict.md`: 27–31× isolated).
////
//// THE SHAPE (owner verbatim): *"Dict(IndicatorKey, #(....)) the tuple here is
//// for the state, so you put each indicator state tuple into this dict using
//// the indicatorkey as key"*. ONE dict, key = `IndicatorKey`, one entry per
//// indicator. The value is a FIXED-SHAPE tuple: Gleam's `Dict` requires one
//// value type, so all entries share `IndicatorState`; each indicator interprets
//// only the slots its recurrence needs. Owner: *"when a tuple should hold the
//// value instead of idx, it still depends. You solve the real problem, not a
//// stupid slogan."*
////
//// NO `XXXState` TYPE: `IndicatorState` is a `type ... = #(...)` ALIAS, not a
//// constructor — R92 bans state-carrier ADTs (`KdjState(...)`, `StateValue`),
//// and an alias creates none. `IndicatorKey` is the ONLY custom type here, and
//// its sole job is to replace the buggy `"kdj"` / `"macd"` string keys (R21:
//// full names, type-prefixed).
////
//// SCOPE OF THIS PLAN: define the container only. NO indicator is migrated in
//// 15-01 — the existing metrics keep reading/writing `DataBar` fields unchanged.
//// Migration is two later plans (KDJ cached extrema, then Bollinger/SMA by
//// measured speed). This file is a pure addition: zero behaviour change.
////
//// READS: nothing (the tuple slots are plain numbers).
//// WRITES: nothing — it only DEFINES the container and pure dict read/write.

import gleam/dict.{type Dict}

/// The closed set of indicators that may hold a state entry. R21: constructors
/// are full and prefixed by the type name; the bare `Kdj` / `K` / `Sma_tiny`
/// spellings from the conversation are illegal or banned here. Adding a
/// constructor is a compile error in every exhaustive `case` over this set.
pub type IndicatorKey {
  IndicatorKeySmaTiny
  IndicatorKeySmaSmall
  IndicatorKeySmaMedium
  IndicatorKeySmaLarge
  IndicatorKeySmaHuge
  IndicatorKeyBollinger
  IndicatorKeyKdj
}

/// The one value type shared by every entry of `StateDict`. A fixed 13-slot
/// tuple; each indicator reads/writes only its own slots:
///   0..4  five SMA carried means (Float values — the bar is not carrying them);
///   5..7  Bollinger Welford `sigma_n` (Int), `sigma_mean` (Float), `sigma_m2` (Float);
///   8..9  KDJ cached-extreme bar indices (Int high idx, Int low idx) — VALUES
///         are looked up from `databar_dict[h_idx]` / `[l_idx]`, not stored here;
///   10..12 KDJ previous K / D / M (Float values).
/// Mixed Int/Float slots are why a tuple (not `Dict(Int, Float)`) is required.
pub type IndicatorState =
  #(
    Float,
    Float,
    Float,
    Float,
    Float,
    Int,
    Float,
    Float,
    Int,
    Int,
    Float,
    Float,
    Float,
  )

/// One stream's indicator process state: one entry per indicator that uses it.
pub type StateDict =
  Dict(IndicatorKey, IndicatorState)

/// The empty container — the state at the first bar, before any entry is seeded.
pub fn empty() -> StateDict {
  dict.new()
}

/// All-zero state, used to seed a slot before its indicator first runs. The Int
/// indices are 0 only as a neutral placeholder; a reader must check the entry
/// exists (via `read`) before interpreting them.
pub fn neutral() -> IndicatorState {
  #(0.0, 0.0, 0.0, 0.0, 0.0, 0, 0.0, 0.0, 0, 0, 0.0, 0.0, 0.0)
}

/// Read an indicator's state. `Error(Nil)` means the indicator has no entry yet.
pub fn read(dict: StateDict, key: IndicatorKey) -> Result(IndicatorState, Nil) {
  dict.get(dict, key)
}

/// Write (or replace) one indicator's state, returning the new dict.
pub fn write(
  dict: StateDict,
  key: IndicatorKey,
  state: IndicatorState,
) -> StateDict {
  dict.insert(dict, key, state)
}
