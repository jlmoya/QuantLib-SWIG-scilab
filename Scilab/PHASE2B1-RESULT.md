# Phase 2b-1 Result — Backend Hardening + Vanilla Swap

**Date:** 2026-06-05 · **Status:** DONE — the 5 backend-hardening fixes landed + a vanilla interest-rate swap prices end-to-end in Scilab; Phase 1 and the 2a pricing suite unregressed throughout.

## What works
From **Scilab 2026**, against the generated `libsciquantlib` (zero hand-written per-class glue), a **vanilla fixed-vs-`Euribor6M` swap** prices end-to-end and matches a QuantLib-computed C++ golden (`test/golden_swap.cpp`, same Homebrew QuantLib 1.42.1):
```
npv  = -28598.496300
fair =      0.007028
parnpv =    0.0000      (NPV at the fair rate — par-swap self-check)
```
Built from `Schedule` (all-args ctor), `Euribor6M(YieldTermStructureHandle(FlatForward(...)))`, `VanillaSwap(...)`, `DiscountingSwapEngine(...)`, eval date via the `EvalDate` helper. Test: `quantlib-swig/Scilab/test/t_swap.sce` (in `run_all.sh` → now **4** pricing scenarios PASS: `t_european`, `t_curve`, `t_priced_on_curve`, `t_swap`).

## Backend hardening delivered (`swig/Source/Modules/scilab.cxx`, each TDD'd on the example + Phase-1/2a-regression-gated)
1. **Object-return static-type tag** — object returns are tagged with the **declared SWIG class name** (via `ooClassByType`), not the runtime C++ `name()` (which for e.g. `Payoff` is `"Vanilla"` ≠ the class name → resolution failure). Fixture: `Square`/`name()="FourSides"`.
2. **Method overload arity-into-map** — overloads grouped by arity in a map (not contiguous runs), so `[1,2,1]`-ordered overloads don't produce silent dead branches. Fixture: `Circle::combo` ×3.
3. **Constructor overload-by-type** — `constructorHandler` probes arg kinds within an arity (accumulate-then-flush `ooFlushCtorThunks`), so same-arity ctors of different types resolve. Fixture: `Label(double)`/`Label(string)`.
4. **Static-method emission** — `staticmemberfunctionHandler` emits self-less `<Class>_<method>` gateways, **deduped via accumulate-then-flush** (`ooFlushStaticThunks`) so overloaded statics don't redefine. Fixtures: `Circle_piVal`/`Circle_unit`/`Circle_scaleOf` (overloaded).
5. **Refactor + minor** — renamed `ooEmitMethodThunk`→`ooAccumulateMethodOverload`; OO-guarded `constantWrapper`; fixed a one-String DOH leak in vecobj classification.

## Slice (`quantlib-swig/`)
`quantlib_slice.i` grew with `swap.i` (`scheduler.i`/`indexes.i` were already pulled); **un-`%ignore`d** `VanillaSwap` + `DiscountingSwapEngine`. `%ignore`d API-mismatch statics that static emission (#4) surfaced across the slice (`DateParser::parse`, `IborCoupon::createAtParCoupons`, `Settings::instance`, `IndexManager::instance`, `*RateHelper::forDates`, `Fd*VanillaEngine::make`, …) — non-spine / non-instantiable in Homebrew QuantLib 1.42.1.

## Key episode (for the record)
The swap initially appeared "blocked" on a high-resolution-date degenerate-accrual error (`d1 (June 7) later than d2 (June 7)`). Root cause, found by isolation (a C++ driver replicating the gateway construction priced fine) + in-process instrumentation: the test scenario **hard-coded the wrong enum value `Years = 5`**, but QuantLib's `TimeUnit` has `Years = 3` (`5` = `Minutes`) — so `Period(1, Years)` was `Period(1, Minutes)`, yielding a schedule of ~5.2M minute-spaced dates and same-day/different-time degenerate coupons. **The backend marshalled the (wrong) enum value faithfully — it was bad test input, not a binding fault.** Lesson → 2b-2: tests should use the *generated* enum constants, and the backend should ensure all needed enum constants (`TimeUnit`, etc.) are emitted so values needn't be hard-coded.

## Phase-2b-2 entry-work (carried forward + newly surfaced)
- **`Settings::instance()` / borrowed-singleton-ref static returns.** Static emission (#4) handles by-value/object returns, but a static returning a **reference to a singleton** (`Settings&`) needs **borrowed-not-owned** semantics (a `shared_ptr` with a null deleter), not the current copy-into-`make_shared`. `Settings::instance` is `%ignore`d for now and the eval date is pinned via the `EvalDate` helper; implementing borrowed-ref static returns would let `Settings_instance().setEvaluationDate(...)` work and **drop the `EvalDate` hack**.
- **`Array`/`Matrix` typemaps + global free-function emission** (deferred from 2b-1).
- **Fluent builders** (`MakeSchedule`, `MakeVanillaSwap`, `MakeOIS`) return `Self&` (self-reference chaining) — the OO object-return path doesn't round-trip them; prefer all-args ctors until reference-return / fluent-self handling is added.
- **Bind `Schedule::size()`/`date(i)`/`dates()`** (a `Size` return + a `vector<Date>` return currently "unsupported") — a diagnostic-ergonomics + completeness gap; broader value/container-return coverage generally.
- Same-arity **same-kind** overload disambiguation (method + ctor); slot-lifetime GC (the `removeobject` no-op leak); `%extend`-ctor defaulted-arg/adapter refinement; then breadth toward full `quantlib.i` (2c) + test-suite port + ATOMS packaging.
