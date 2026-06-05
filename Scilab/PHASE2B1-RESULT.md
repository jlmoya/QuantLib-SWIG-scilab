# Phase 2b-1 Result — Backend Hardening + Vanilla Swap

**Date:** 2026-06-05 · **Status:** DONE — the backend-hardening fixes landed, a vanilla interest-rate swap prices end-to-end in Scilab, and the global evaluation date is now set through the **real `Settings_instance()` singleton** (the 2a `EvalDate` helper-class hack is removed). Phase 1 and the 2a pricing suite are unregressed throughout.

## What works
From **Scilab 2026**, against the generated `libsciquantlib` (zero hand-written per-class glue), a **vanilla fixed-vs-`Euribor6M` swap** prices end-to-end and matches a QuantLib-computed C++ golden (`test/golden_swap.cpp`, same Homebrew QuantLib 1.42.1):
```
npv  = -28598.496300
fair =      0.007028
parnpv =    0.0000      (NPV at the fair rate — par-swap self-check)
```
Built from `Settings_instance().setEvaluationDate(...)` (the real singleton), `Schedule` (all-args ctor), `Euribor6M(YieldTermStructureHandle(FlatForward(...)))`, `VanillaSwap(...)`, `DiscountingSwapEngine(...)`. Test: `quantlib-swig/Scilab/test/t_swap.sce`; `run_all.sh` runs **4** pricing scenarios — all PASS (`t_european`, `t_curve`, `t_priced_on_curve`, `t_swap`), each pinning the eval date through `Settings_instance().setEvaluationDate`.

## Backend hardening delivered (`swig/Source/Modules/scilab.cxx`, each TDD'd on the example + Phase-1/2a-regression-gated)
1. **Object-return static-type tag** — object returns are tagged with the **declared SWIG class name** (via `ooClassByType`), not the runtime C++ `name()`. Fixture: `Square`/`name()="FourSides"`.
2. **Method overload arity-into-map** — overloads grouped by arity in a map (not contiguous runs). Fixture: `Circle::combo` ×3.
3. **Constructor overload-by-type** — `constructorHandler` probes arg kinds within an arity (`ooFlushCtorThunks`). Fixture: `Label(double)`/`Label(string)`.
4. **Static-method emission** — `staticmemberfunctionHandler` emits self-less `<Class>_<method>` gateways, **deduped** (`ooFlushStaticThunks`). Fixtures: `Circle_piVal`/`Circle_unit`/`Circle_scaleOf` (overloaded).
5. **Refactor + minor** — renamed `ooEmitMethodThunk`→`ooAccumulateMethodOverload`; OO-guarded `constantWrapper`; fixed a one-String DOH leak in vecobj classification.
6. **Borrowed (non-owning) store for reference returns** — a static/method object return whose declared type is a **reference** (`T&` / `const T&`) is stored as a **non-owning `shared_ptr<void>` aliasing the referent** (`shared_ptr<void>(shared_ptr<void>(), &__r)`), bound with `auto&` to preserve the exact referent type (incl. const). This makes a singleton accessor like `Settings::instance()` (returns `Settings&`, copy ctor deleted) usable: `Settings_instance().setEvaluationDate(d)` mutates the **real** global. No runtime change — the store already holds `shared_ptr<void>`; the aliasing handle behaves identically and never runs a deleter. Fixture: `ex::Tally` (a private-ctor singleton with `static Tally& shared()` + mutator; the probe proves mutations through the returned handle persist on the one instance — `tally=8`).

## Slice (`quantlib-swig/`)
`quantlib_slice.i` grew with `swap.i` (`scheduler.i`/`indexes.i`/`settings.i` were already pulled); **un-`%ignore`d** `VanillaSwap`, `DiscountingSwapEngine`, and `Settings::instance` (now reachable via fix #6). The 2a `EvalDate` helper class was deleted; all four pricing scenarios use `Settings_instance().setEvaluationDate(...)`. A set of statics that static emission (#4) surfaced are still `%ignore`d (non-spine): `*RateHelper::forDates`, `Fd*VanillaEngine::make` (genuinely absent in HB 1.42.1); `IborCoupon::create*`/`usingAtParCoupons`, `LazyObject::forwards*` (present but **non-static**); `DateParser::parse` (present+static, but its emitted gateway did not build — revisit in 2b-2). `IndexManager::instance` is still ignored (a Settings-style singleton not on the spine; un-ignore via #6 if needed).

## Key episodes (for the record)
- **The swap "blocker" was bad test input, not a binding fault.** A degenerate-accrual error (`d1 later than d2`, same day) traced to the test hard-coding `Years = 5`, but QuantLib's `TimeUnit` has `Years = 3` (`5` = `Minutes`) — so `Period(1, Years)` was `Period(1, Minutes)` → ~5.2M minute-spaced dates. The backend marshalled the (wrong) enum value faithfully.
- **Why tests hard-code enum values → a real pre-existing backend bug (see 2b-2 #1).** The generated loader emits **all initializer-less QuantLib enums as `0`** (`TimeUnit_*`, `BusinessDayConvention_*`, `Compounding_*` are every-value-`0`), while enums with explicit initializers (`Month`, `Weekday`, `Frequency`) and the example's `Color` emit correctly. So `TimeUnit_Years` is `0` (= `Days`) — unusable — and the pricing tests must hard-code the correct integer values. This is **pre-existing** (Phase-1/2a enum emission, outside the 2b-1 change set); 2b-1's tests pass with the hard-coded values, so it is not a 2b-1 regression, but it is a correctness landmine for any binding user and is the **top** 2b-2 item below.

## Phase-2b-2 entry-work (prioritized)
1. **[Correctness — highest] Enum auto-increment emission.** `enumvalueDeclaration` emits `0` for every value of an initializer-less enum that reaches the backend through the QuantLib slice (example enums are unaffected — so it is specific to how the slice's enums are parsed/valued, not universal). Fix so generated constants (`TimeUnit_Years`, `BusinessDayConvention_ModifiedFollowing`, `Compounding_Continuous`, …) carry their true values; then switch the pricing tests off hard-coded integers onto the generated constants.
2. **`Array`/`Matrix` typemaps + global free-function emission** (deferred from 2b-1).
3. **Fluent builders** (`MakeSchedule`, `MakeVanillaSwap`, `MakeOIS`) return `Self&` (self-reference chaining) — the object-return path doesn't round-trip them; prefer all-args ctors until reference-return / fluent-self handling is added. (Fix #6's borrowed-ref return is a building block here.)
4. **Bind `Schedule::size()`/`date(i)`/`dates()`** (a `Size` return + a `vector<Date>` return currently "unsupported") — diagnostic-ergonomics + completeness; broader value/container-return coverage generally.
5. **Const-correctness of borrowed-ref returns (fix #6 hardening).** A `const T&` return is bound with `auto&` then stored via a `(void*)` cast that strips const, so the handle is handed back non-const — a mutating method could in principle be called on a logically-const shared subobject. Currently **non-triggerable** (no mutating method is reachable on any const-returned subobject in the bound slice), but propagate a read-only flag into the store (or const-distinct storage) as hardening.
6. Same-arity **same-kind** overload disambiguation (method + ctor); slot-lifetime GC (the `removeobject` no-op leak); `%extend`-ctor defaulted-arg/adapter refinement; audit the `%ignore`d statics (several are present-but-non-static and could be bound); then breadth toward full `quantlib.i` (2c) + test-suite port + ATOMS packaging.
