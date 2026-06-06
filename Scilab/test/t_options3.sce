// Phase-2b-2: smoke-test the Size-ctor engine path re-enabled by Fix 1 (size_t /
// Natural classify) + Fix 2 (backend qualifies Null<> in MC %extend ctors).
//   (a) a barrier option priced with a BINOMIAL engine taking `Size steps` (steps=200);
//   (b) a vanilla European option priced with an FD engine taking `Size tGrid, xGrid`
//       (FdBlackScholesVanillaEngine, tGrid=100, xGrid=100).
// Same flat Black-Scholes market as t_european/t_options2:
//   spot S = 100, strike K = 100, r = 5% (Act/365, cont), q = 0%, vol = 20%,
//   eval date 2026-06-04, exercise 2027-06-04 (T = 1.0).
//
// Both NPVs are independently cross-checked against a native QuantLib C++ run
// (test/golden_options3.cpp); see expected/t_options3.out.

exec(get_absolute_file_path("t_options3.sce") + "../out/loader.sce", -1);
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

// --- (a) Barrier down-and-out call, H=90, rebate=0, BINOMIAL CRR engine, steps=200 ---
bpay = new_PlainVanillaPayoff(Option_Call, 100.0);
bopt = new_BarrierOption(Barrier_DownOut, 90.0, 0.0, bpay, exer);
beng = new_BinomialCRRBarrierEngine(proc, 200);   // Size steps = 200
bopt.setPricingEngine(beng);
mprintf("barrier_downout_call_binomialCRR200=%.6f\n", bopt.NPV());

// --- (b) Vanilla European call, K=100, FD engine, Size tGrid=100, xGrid=100 ---------
vpay = new_PlainVanillaPayoff(Option_Call, 100.0);
vopt = new_VanillaOption(vpay, exer);
veng = new_FdBlackScholesVanillaEngine(proc, 100, 100);   // Size tGrid=100, xGrid=100
vopt.setPricingEngine(veng);
mprintf("european_call_fd_100x100=%.6f\n", vopt.NPV());

mprintf("RESULT-END\n");
