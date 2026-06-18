// Port of QuantLib-SWIG Python/test/test_options.py (OptionsTest) to the Scilab OO
// binding.  Four sub-tests, all on flat term structures; every NPV is a pure function
// of T = (days/365) under Actual365Fixed (no schedule/calendar effects), so the
// upstream expected values hold for any evaluation date -- we pin one for determinism.
//
//  testFdHestonHullWhite:        FDM Heston Hull-White vanilla, NPV ~= 0.87628 (4 dp).
//  testAnalyticHestonHullWhite:  Analytic Heston Hull-White NPV ~= 40.028973 (5 dp),
//                                and the same via AnalyticH1HWEngine(rhoSr=0) (5 dp).
//  testCashDividendEuropeanEngine: CashDividend(Escrowed) == AnalyticDividend (8 dp);
//                                CashDividend(Spot) NPV ~= 7.9193 (3 dp).
//
// Binding notes:
//  - ql.makeQuoteHandle(x) is a bound free function (RelinkableQuoteHandle).
//  - ql.DividendSchedule() + .append(d) is std::vector<shared_ptr<Dividend>>; the OO
//    binding takes a vector-of-objects argument as a Scilab list(...), so the schedule
//    is built directly as list(new_FixedDividend(...)) and handed to the engines.
//  - CashDividendEuropeanEngine.{Spot,Escrowed} -> CashDividendEuropeanEngine_{Spot,
//    Escrowed}; FdHestonHullWhiteVanillaEngine / AnalyticHestonHullWhiteEngine /
//    AnalyticH1HWEngine / HestonModel / HestonProcess / HullWhite / HullWhiteProcess /
//    CashDividendEuropeanEngine / AnalyticDividendEuropeanEngine are all bound.

exec(get_absolute_file_path("p_options.sce") + "assert.sce", -1);
exec(get_absolute_file_path("p_options.sce") + "../../out/loader.sce", -1);
suite_reset();

mprintf("RESULT-BEGIN\n");

dc    = new_Actual365Fixed();
today = new_Date(4, 6, 2026);            // pinned; results depend only on day counts
Settings_instance().setEvaluationDate(today);

Days = TimeUnit_Days;

// ===================================================== testFdHestonHullWhite (0.87628)
r1 = new_YieldTermStructureHandle(new_FlatForward(today, 0.075, dc));
d1 = new_YieldTermStructureHandle(new_FlatForward(today, 0.01, dc));

s0 = 8.0;
v0 = 0.2*0.2; kappa = 1.0; theta = v0; sigma = 0.4; rho = -0.75;
a = 0.00883; sig = 0.00631;

underlying1 = makeQuoteHandle(s0);

opt1 = new_VanillaOption(new_PlainVanillaPayoff(Option_Call, s0), ...
                         new_EuropeanExercise(today.plus(new_Period(365, Days))));

hwProc1 = new_HullWhiteProcess(r1, a, sig);
hesProc1 = new_HestonProcess(r1, d1, underlying1, v0, kappa, theta, sigma, rho);

// controlVariate (arg 9) is a C++ bool; a Scilab boolean now satisfies the bool/double
// ctor arg in dispatch (and the scalar reader coerces %t->1.0) -- pass the upstream %t
// (bug #4a; `1` also still works as an equivalent numeric).
eng1 = new_FdHestonHullWhiteVanillaEngine(new_HestonModel(hesProc1), hwProc1, -0.5, ...
                                          10, 200, 25, 10, 0, %t);
opt1.setPricingEngine(eng1);
assert_close(opt1.NPV(), 0.87628, 1e-4, "FdHestonHullWhite NPV ~= 0.87628");

// ============================================== testAnalyticHestonHullWhite (40.028973)
maturity2 = today.plus(new_Period(10*365, Days));
v0b = 0.04; kappab = 0.5; thetab = 0.04; sigmab = 1.0; sigb = 0.09; rhob = -0.9; ab = 0.08;

r2 = new_YieldTermStructureHandle(new_FlatForward(today, 0.05, dc));
q2 = new_YieldTermStructureHandle(new_FlatForward(today, 0.03, dc));

opt2 = new_VanillaOption(new_PlainVanillaPayoff(Option_Call, 100.0), ...
                         new_EuropeanExercise(maturity2));

s0b = 100;
underlying2 = makeQuoteHandle(s0b);

hwModel2 = new_HullWhite(r2, ab, sigb);
hesModel2 = new_HestonModel(new_HestonProcess(r2, q2, underlying2, ...
                            v0b, kappab, thetab, sigmab, rhob));

expected2 = 40.028973;

opt2.setPricingEngine(new_AnalyticHestonHullWhiteEngine(hesModel2, hwModel2));
assert_close(opt2.NPV(), expected2, 1e-5, "AnalyticHestonHullWhite NPV ~= 40.028973");

opt2.setPricingEngine(new_AnalyticH1HWEngine(hesModel2, hwModel2, 0.0));
assert_close(opt2.NPV(), expected2, 1e-5, "AnalyticH1HW(rhoSr=0) NPV ~= 40.028973");

// ============================================= testCashDividendEuropeanEngine (7.9193)
maturity3 = today.plus(new_Period(366, Days));
opt3 = new_VanillaOption(new_PlainVanillaPayoff(Option_Call, 100.0), ...
                         new_EuropeanExercise(maturity3));

// DividendSchedule() + append(FixedDividend(5.0, today+92d)) -> list of one dividend.
divs = list(new_FixedDividend(5.0, today.plus(new_Period(92, Days))));

proc3 = new_BlackScholesMertonProcess(makeQuoteHandle(100.0), ...
            new_YieldTermStructureHandle(new_FlatForward(today, 0.075, dc)), ...
            new_YieldTermStructureHandle(new_FlatForward(today, 0.05, dc)), ...
            new_BlackVolTermStructureHandle(new_BlackConstantVol(today, new_TARGET(), 0.3, dc)));

opt3.setPricingEngine(new_CashDividendEuropeanEngine(proc3, divs, CashDividendEuropeanEngine_Escrowed));
calculated3 = opt3.NPV();

opt3.setPricingEngine(new_AnalyticDividendEuropeanEngine(proc3, divs));
expected3 = opt3.NPV();
assert_close(calculated3, expected3, 1e-8, "CashDividend(Escrowed) == AnalyticDividend");

opt3.setPricingEngine(new_CashDividendEuropeanEngine(proc3, divs, CashDividendEuropeanEngine_Spot));
assert_close(opt3.NPV(), 7.9193, 1e-3, "CashDividend(Spot) NPV ~= 7.9193");

suite_report("options");
mprintf("RESULT-END\n");
