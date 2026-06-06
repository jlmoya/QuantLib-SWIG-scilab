// Phase-2b-2: construct + price the newly-bound option modules
// (barrier / lookback / asian / basket) from Scilab 2026 against the loaded
// QuantLib slice.  Same flat Black-Scholes market as t_european:
//   spot S = 100, strike K = 100, r = 5% (Act/365, cont), q = 0%, vol = 20%,
//   eval date 2026-06-04, exercise 2027-06-04 (T = 1.0).
//
// Each instrument is constructed and priced with a closed-form analytic engine on
// a flat BlackScholesMertonProcess (the same process object t_european uses), then
// its NPV is printed.  This exercises the OO ctor + setPricingEngine + NPV path for
// the barrier / lookback / asian / basket bindings added in 2b-2.
//
// Goldens: barrier and asian NPVs are independently cross-checked against a native
// QuantLib C++ run (test/golden_options2.cpp); the remaining NPVs are pinned to the
// observed values from this same verified slice run (see expected/t_options2.out).

exec(get_absolute_file_path("t_options2.sce") + "../out/loader.sce", -1);
mprintf("RESULT-BEGIN\n");

today    = new_Date(4, 6, 2026);
exercise = new_Date(4, 6, 2027);
Settings_instance().setEvaluationDate(today);

dc   = new_Actual365Fixed();
cal  = new_TARGET();
spot = new_SimpleQuote(100.0);
rTS  = new_FlatForward(today, 0.05, dc);
qTS  = new_FlatForward(today, 0.00, dc);
vol  = new_BlackConstantVol(today, cal, 0.20, dc);

hSpot = new_QuoteHandle(spot);
hRTS  = new_YieldTermStructureHandle(rTS);
hQTS  = new_YieldTermStructureHandle(qTS);
hVol  = new_BlackVolTermStructureHandle(vol);

proc = new_BlackScholesMertonProcess(hSpot, hQTS, hRTS, hVol);
exer = new_EuropeanExercise(exercise);

// --- Barrier: down-and-out call, H = 90, rebate = 0 -------------------------
bpay   = new_PlainVanillaPayoff(Option_Call, 100.0);
bopt   = new_BarrierOption(Barrier_DownOut, 90.0, 0.0, bpay, exer);
beng   = new_AnalyticBarrierEngine(proc);
bopt.setPricingEngine(beng);
mprintf("barrier_downout_call=%.6f\n", bopt.NPV());

// --- Double barrier: knock-out call, lo = 80, hi = 120, rebate = 0 ----------
dpay   = new_PlainVanillaPayoff(Option_Call, 100.0);
dopt   = new_DoubleBarrierOption(DoubleBarrier_KnockOut, 80.0, 120.0, 0.0, dpay, exer);
deng   = new_AnalyticDoubleBarrierEngine(proc, 5);
dopt.setPricingEngine(deng);
mprintf("double_barrier_ko_call=%.6f\n", dopt.NPV());

// --- Continuous fixed-strike lookback call (currentMinmax = 100) ------------
lfpay  = new_PlainVanillaPayoff(Option_Call, 100.0);
lfopt  = new_ContinuousFixedLookbackOption(100.0, lfpay, exer);
lfeng  = new_AnalyticContinuousFixedLookbackEngine(proc);
lfopt.setPricingEngine(lfeng);
mprintf("lookback_fixed_call=%.6f\n", lfopt.NPV());

// --- Continuous floating-strike lookback put (currentMinmax = 100) ----------
flpay  = new_FloatingTypePayoff(Option_Put);
flopt  = new_ContinuousFloatingLookbackOption(100.0, flpay, exer);
fleng  = new_AnalyticContinuousFloatingLookbackEngine(proc);
flopt.setPricingEngine(fleng);
mprintf("lookback_floating_put=%.6f\n", flopt.NPV());

// --- Continuous geometric-average price Asian call --------------------------
apay   = new_PlainVanillaPayoff(Option_Call, 100.0);
aopt   = new_ContinuousAveragingAsianOption(Average_Geometric, apay, exer);
aeng   = new_AnalyticContinuousGeometricAveragePriceAsianEngine(proc);
aopt.setPricingEngine(aeng);
mprintf("asian_geom_cont_call=%.6f\n", aopt.NPV());

// --- Basket (2-asset min) call priced with the Stulz engine -----------------
// Two identical BSM processes, correlation 0.5; min-of-two basket, call K = 100.
plain  = new_PlainVanillaPayoff(Option_Call, 100.0);
minpay = new_MinBasketPayoff(plain);
bkopt  = new_BasketOption(minpay, exer);
steng  = new_StulzEngine(proc, proc, 0.5);
bkopt.setPricingEngine(steng);
mprintf("basket_min_call_stulz=%.6f\n", bkopt.NPV());

mprintf("RESULT-END\n");
