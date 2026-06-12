// ============================================================================
// sciquantlib - packaged-toolbox clean-session verification.
//
// Simulates a fresh user: it exec's ONLY the toolbox loader.sce (NOT the dev
// out/loader.sce, NOT any test-harness path), then prices the canonical
// t_european.sce European call and prints the NPV + greeks in a
// RESULT-BEGIN/END block.  The numbers must match the t_european golden:
//   npv=10.450584 delta=0.636831 gamma=0.018762 vega=37.524035
//   theta=-6.414028 rho=53.232482
//
// Author: Jose Moya
// ============================================================================

// --- load the PACKAGED toolbox (only the toolbox's own loader.sce) ----------
exec(get_absolute_file_path("test_packaged.sce") + "loader.sce", -1);

mprintf("RESULT-BEGIN\n");

// --- price the canonical European call (mirrors test/t_european.sce) --------
today    = new_Date(4, 6, 2026);
exercise = new_Date(4, 6, 2027);

Settings_instance().setEvaluationDate(today);   // pin the global evaluation date

dc  = new_Actual365Fixed();
cal = new_TARGET();

spot = new_SimpleQuote(100.0);
rTS  = new_FlatForward(today, 0.05, dc);
qTS  = new_FlatForward(today, 0.00, dc);
vol  = new_BlackConstantVol(today, cal, 0.20, dc);

hSpot = new_QuoteHandle(spot);
hRTS  = new_YieldTermStructureHandle(rTS);
hQTS  = new_YieldTermStructureHandle(qTS);
hVol  = new_BlackVolTermStructureHandle(vol);

proc = new_BlackScholesMertonProcess(hSpot, hQTS, hRTS, hVol);

payoff = new_PlainVanillaPayoff(Option_Call, 100.0);   // generated enum constant
exer   = new_EuropeanExercise(exercise);
opt    = new_EuropeanOption(payoff, exer);

eng = new_AnalyticEuropeanEngine(proc);
opt.setPricingEngine(eng);                              // %c_i__EObj-style dispatch

mprintf("npv=%.6f\n",   opt.NPV());
mprintf("delta=%.6f\n", opt.delta());
mprintf("gamma=%.6f\n", opt.gamma());
mprintf("vega=%.6f\n",  opt.vega());
mprintf("theta=%.6f\n", opt.theta());
mprintf("rho=%.6f\n",   opt.rho());
mprintf("RESULT-END\n");
