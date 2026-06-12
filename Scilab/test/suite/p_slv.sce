// Port of QuantLib-SWIG Python/test/test_slv.py (SlvTest) to the Scilab OO binding.
// Carries the SAME expected values / tolerances as upstream.  This exercises the
// stochastic-local-volatility surface (slv.i) plus the FixedLocalVolSurface from
// localvolatilities.i:
//   * HestonSLVProcess construction (Heston process + a LocalVolTermStructure leverage).
//   * HestonSLVProcess-equal-to-Black-Scholes: a Heston FD vanilla NPV reproduces the
//     analytic BS price; a Heston + constant-local-vol (leverage) FD vanilla reproduces
//     a higher-vol BS price; and the same as a double-barrier binary vs the analytic
//     double-barrier-binary engine.
//   * FixedLocalVolSurface interpolation (min/max strike, exact + linearly interpolated
//     local-vol lookups by date).
//
// Binding adaptations (Python -> Scilab-OO), all value-preserving:
//   * ql.makeQuoteHandle(x) -> new_QuoteHandle(new_SimpleQuote(x)) (per binding guidance).
//   * KNOWN binding bug avoided: never call <X>Handle.<pointee-method>(); upstream's
//     self.underlying.value() (a QuoteHandle) would crash, so we keep the plain scalar
//     s0 = 100.0 that was used to build the quote and pass it where .value() was used.
//   * FdmSchemeDesc.Hundsdorfer() -> FdmSchemeDesc_Hundsdorfer(); enums are class-prefixed
//     globals (Option_Call, DoubleBarrier_KnockOut).
//   * FixedLocalVolSurface takes a Matrix (a plain Scilab matrix at the call boundary);
//     local_vols is the strikes-by-times matrix exactly as upstream (rows=strikes).
//   * A LocalVolSurface IS a LocalVolTermStructure, accepted directly as the leverage
//     function / SLV leverage argument.
//
// No sub-test is skipped: the whole test_slv.py surface is bound.  (HestonSLVMCModel /
// HestonSLVFDMModel are not exercised by upstream test_slv.py and would need an unbound
// BrownianGeneratorFactory director / a full Fokker-Planck param set respectively.)

exec(get_absolute_file_path("p_slv.sce") + "assert.sce", -1);
exec(get_absolute_file_path("p_slv.sce") + "../../out/loader.sce", -1);
suite_reset();

mprintf("RESULT-BEGIN\n");

dc    = new_Actual365Fixed();
today = new_Date(15, 5, 2019);
Settings_instance().setEvaluationDate(today);
Days  = TimeUnit_Days;
Years = TimeUnit_Years;
settle = today.plus(new_Period(2, Days));

rf = new_YieldTermStructureHandle(new_FlatForward(settle, 0.05, dc));
dq = new_YieldTermStructureHandle(new_FlatForward(settle, 0.025, dc));
s0 = 100.0;                                   // value backing the underlying quote
und = new_QuoteHandle(new_SimpleQuote(s0));    // do NOT call und.value() (handle bug)

// constVol(vol) helper -> a flat BlackVolTermStructureHandle
function h = constVol(v)
    h = new_BlackVolTermStructureHandle(new_BlackConstantVol(settle, new_TARGET(), v, dc));
endfunction

// ============================================================ testSlvProcess
// HestonSLVProcess(hestonProcess, localVol): just builds; check it is a valid 2-factor
// stochastic process (size/factors), which is all the upstream test asserts (construction).
hp1 = new_HestonProcess(rf, rf, und, 0.1*0.1, 1.0, 0.25*0.25, 0.15, -0.75);
lv1 = new_LocalVolSurface(constVol(0.10), rf, rf, und);
slv = new_HestonSLVProcess(hp1, lv1);
assert_eq(slv.size(), 2, "HestonSLVProcess.size==2");
assert_eq(slv.factors(), 2, "HestonSLVProcess.factors==2");

// ================================================ testSlvProcessAsBlackScholes
exer   = new_EuropeanExercise(today.plus(new_Period(1, Years)));
payoff = new_PlainVanillaPayoff(Option_Call, s0);     // strike = underlying value (ATM)
opt    = new_VanillaOption(payoff, exer);

// (a) Heston FD vanilla NPV reproduces the analytic Black-Scholes price (2 dp).
hp = new_HestonProcess(rf, dq, und, 0.01, 1.0, 0.01, 1e-4, 0.0);
hm = new_HestonModel(hp);
opt.setPricingEngine(new_FdHestonVanillaEngine(hm, 20, 100, 3));
hestonNPV = opt.NPV();
opt.setPricingEngine(new_AnalyticEuropeanEngine( ...
    new_BlackScholesMertonProcess(und, dq, rf, constVol(0.1))));
bsNPV = opt.NPV();
assert_close(hestonNPV, bsNPV, 5e-3, "Heston FD NPV ~= BS NPV (constVol 0.1)");

// (b) Heston + constant local-vol leverage (2.0) reproduces a BS price at vol 0.2 (2 dp).
leverageFct = new_LocalVolSurface(constVol(2.0), rf, dq, und);
opt.setPricingEngine(new_FdHestonVanillaEngine(hm, 20, 100, 3, 1, ...
    FdmSchemeDesc_Hundsdorfer(), leverageFct));
slvNPV = opt.NPV();
bsmProcess = new_BlackScholesMertonProcess(und, dq, rf, constVol(0.2));
opt.setPricingEngine(new_AnalyticEuropeanEngine(bsmProcess));
bsNPV2 = opt.NPV();
assert_close(slvNPV, bsNPV2, 5e-3, "Heston+constLocalVol NPV ~= BS NPV (constVol 0.2)");

// (c) Same as a double-barrier binary: FdHestonDoubleBarrierEngine (with leverage) vs the
//     analytic double-barrier binary engine on the BS process (2 dp).
barrier_lo = 70.0;
barrier_hi = 130.0;
barrierOption = new_DoubleBarrierOption(DoubleBarrier_KnockOut, barrier_lo, barrier_hi, 0.0, ...
    new_CashOrNothingPayoff(Option_Call, 0.0, 1.0), exer);
barrierOption.setPricingEngine(new_FdHestonDoubleBarrierEngine(hm, 400, 100, 2, 1, ...
    FdmSchemeDesc_Hundsdorfer(), leverageFct));
slvBarrierNPV = barrierOption.NPV();
barrierOption.setPricingEngine(new_AnalyticDoubleBarrierBinaryEngine(bsmProcess));
bsmBarrierNPV = barrierOption.NPV();
assert_close(slvBarrierNPV, bsmBarrierNPV, 5e-3, ...
    "Heston+localVol double-barrier-binary NPV ~= BS double-barrier-binary NPV");

// ============================================================ testFixedLocalVolSurface
// FixedLocalVolSurface(referenceDate, times, strikes, localVolMatrix, dayCounter):
// min/max strike and date-keyed localVol lookups (exact at maturities, linear in between).
dc2 = new_Actual365Fixed();
maturities = list(new_Date(1, 3, 2020), new_Date(1, 6, 2020));
strikes = [60 100 130];
times = [dc2.yearFraction(today, maturities(1)), dc2.yearFraction(today, maturities(2))];
// upstream local_vols = [[0.2,0.3],[0.25,0.4],[0.3,0.4]] (rows = strikes, cols = times)
local_vols = [0.2 0.3; 0.25 0.4; 0.3 0.4];
fls = new_FixedLocalVolSurface(today, times, strikes, local_vols, dc2);
fls.setInterpolation("linear");
assert_eq(fls.minStrike(), 60,  "FixedLocalVolSurface.minStrike==60");
assert_eq(fls.maxStrike(), 130, "FixedLocalVolSurface.maxStrike==130");
assert_close(fls.localVol(new_Date(1, 3, 2020), 60),  0.2,  1e-7, "localVol(2020-03-01,60)==0.2");
assert_close(fls.localVol(new_Date(1, 6, 2020), 60),  0.3,  1e-7, "localVol(2020-06-01,60)==0.3");
assert_close(fls.localVol(new_Date(16, 4, 2020), 60), 0.25, 1e-7, "localVol(2020-04-16,60)==0.25 (lin)");

suite_report("slv");
mprintf("RESULT-END\n");
