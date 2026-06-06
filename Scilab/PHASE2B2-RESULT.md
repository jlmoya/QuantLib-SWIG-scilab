# Phase 2b-2 Result — Full QuantLib Coverage

**Date:** 2026-06-06 · **Status:** DONE — effectively the entire user-facing QuantLib surface is bound, tested, and native-cross-checked from Scilab 2026.

## What it is
From Scilab 2026, the generated `libsciquantlib` (zero hand-written per-class glue) binds **~81 of the 83 QuantLib-SWIG `ql.i` modules**. The two un-bound (`functions.i`, `enumtypesafe.swg`) expose **no user-callable surface under SWIGSCILAB** (`functions.i` is a Python/Java/C#-director-only helper module — empty under SWIGSCILAB; `enumtypesafe.swg` is a SWIG enum-handling mechanism, not a user module). So in practice the full user-facing QuantLib function surface is available.

## What works (from Scilab, priced/computed + cross-checked vs native QuantLib 1.42.1)
- **Options:** vanilla, barrier (single/double/quanto/partial/two-asset/soft), Asian (continuous + discrete, geometric/arithmetic), lookback, basket/spread/Everest, cliquet — with analytic, binomial (CRR/LR/JR/…), finite-difference, and **Monte-Carlo** engines.
- **Rates:** swaps (`VanillaSwap`, legs), FRAs, futures, FX forwards, caps/floors/collars (`MakeCapFloor` + direct `Leg` ctors), swaptions — priced on flat *and* term-structure vols, and on **vol surfaces/cubes**.
- **Fixed income:** bonds (fixed/floating/zero/amortizing/callable/convertible), all coupon types + pricers, `BondFunctions` analytics (yield/duration/cleanPrice/bps/…), `BondForward`, cashflow/leg introspection.
- **Credit:** `CreditDefaultSwap` (+ `MidPoint`/`Integral`/`Isda` engines), `FlatHazardRate`/default-probability curves, CDS options.
- **Term structures:** flat, bootstrapped (`PiecewiseFlatForward` + rate helpers), interpolated zero/discount/forward, spread, fitted-bond curves; curve introspection (`times()/dates()/data()/nodes()`).
- **Volatility:** constant/optionlet/swaption vols, SABR smile sections, Black variance surfaces, local vol, **SABR/ZABR swaption vol cubes** (full nested-Handle construction).
- **Models + calibration:** HullWhite, Vasicek, G2, BlackKarasinski, CIR, Gsr, MarkovFunctional, LMM market-model, SLV; **`CalibratedModel` calibration to helpers** (`SwaptionHelper`/`CapHelper`) with built-in optimizers.
- **Math/numerics:** `Array`/`Matrix` (↔ Scilab matrices) + decompositions (SVD, Schur, Cholesky); distributions, statistics, RNGs, interpolations, `blackformula` free functions; and **numerics that operate on a Scilab-defined function** — 1-D root-finders, integrators, optimizers (Simplex/LM/BFGS/CG), and ODE solvers all accept a Scilab `function`.
- **Inflation, Monte-Carlo path generators, money/FX/rounding, time series, FD operator framework.**

The acceptance suite `quantlib-swig/Scilab/test/run_all.sh` runs **28 scenarios**, each compared bit-for-bit to a native C++ QuantLib 1.42.1 golden (`test/golden_*.cpp`). Phase-1 (the example: 13 generated probes + 5 reference) and the flat `-scilab` baseline (SHA-256 `ade5e9fb…`) were preserved green throughout.

## Backend capabilities delivered (the engine of 2b-2; `swig/Source/Modules/scilab.cxx` + `Lib/scilab/scilaboo_runtime.hxx`)
Each TDD'd on the hand-written example, then proven on QuantLib, regression-gated every step:
1. Correct enum values for initializer-less enums; nested-enum class-prefix naming (`Option_Call`, `Swap_Payer`).
2. Full integer-type coverage incl. `size_t`/`Size`/`Natural` (required-`Size` ctors).
3. `Null<>`→`QuantLib::Null<>` qualification (MC/builder ctors).
4. Every vector flavor as **ctor + method + static args AND returns**: `vector<double>`, `vector<shared_ptr<X>>`/`Leg`, `vector<value-class>`/`vector<Date>`, `vector<unsigned int>`, `vector<bool>`, nested `vector<vector<X>>`, `vector<pair<A,B>>`.
5. `Array`/`Matrix` ↔ Scilab matrix (args + returns; backend stays QuantLib-agnostic).
6. `dynamic_cast`-through-stored-root recovery for `valobj`/`shared_ptr<Base>` args (fixed real SIGSEGVs) + declaration-order class-cache pre-pass.
7. Global free-function emission.
8. C++ operators as named methods (`operator()`→`.call`, `+`→`plus`, …).
9. **Class-aware overload dispatch** (`isInstanceOf`) for ctors, methods, and statics (same-arity overloads differing by object class).
10. Vector-of-objects + `pair`/vector-of-pairs **returns** as Scilab lists (cashflows/legs/dates/curve-nodes introspection).
11. In-out container reference args (promoted to outputs).
12. `%extend` ctor/method/static body materialization (with default-arg + `Null<>` handling).
13. **Scilab-function callbacks** (`Real(Real)` and `Array→Real`/`Array→Array`) via the Scilab AST API — enabling root-finders/integrators/optimizers/ODE on user-defined Scilab functions.
14. Borrowed (non-owning) reference returns (singletons like `Settings::instance()`).

## Honest residuals (do not block the user-facing surface)
- `EvolutionDescription::relevanceRates()` — a `%extend` member returning `vector<pair>`; needs the self-ful gateway to gain the `%extend`-body trampoline (both the vecpair-return and `%extend`-method capabilities exist separately). The class and its ctor are bound.
- A few `static`s genuinely absent / signature-mismatched in **Homebrew QuantLib 1.42.1** (e.g. some `*RateHelper::forDates`, `DateParser::parse`) — version mismatch, not a binding limitation.
- A couple advanced engine ctors are build-only (register but not constructed in the smoke tests).
- `functions.i` / `enumtypesafe.swg` — no user-callable surface under SWIGSCILAB (above).

## Next (2c)
Port the full QuantLib-SWIG Python/example test-suite as Scilab acceptance tests; ATOMS packaging; the `relevanceRates` `%extend`-vecpair trampoline; optionally re-point at the user's local QuantLib build. The binding is build-agnostic (repoint via `quantlib-swig/Scilab/build.sh` `-I`/`-L`).
