// Phase-2b-2 (model batch): smoke-test the QuantLib model modules bound into the
// Scilab slice -- parameter.i / calibratedmodel.i / shortratemodels.i (already pulled
// in transitively via bonds.i) + the newly-added calibrationhelpers.i /
// gaussian1dmodel.i / lmm.i / slv.i.
//
// Mirrors test/golden_models.cpp EXACTLY (same inputs, same printed quantities, same
// formatting); every value below is cross-checked against the genuine Homebrew QuantLib
// 1.42.1 computation in golden_models.cpp -- nothing is pinned by hand.
//
// Scenario: eval date 2002-02-15 (TARGET-adjusted), flat FlatForward(2, TARGET,
// 0.04875825, Actual365Fixed) used as the model term structure.
//
// CALIBRATION NOTE: CalibratedModel::calibrate(helpers, method, endCriteria, ...) is
// NOT callable from Scilab -- it takes a std::vector<shared_ptr<CalibrationHelper>> as a
// METHOD argument (vecobj-as-method-arg, a backend gap: vecobj marshals only as a CTOR
// arg).  Empirically, model.calibrate(list(h1,...), LevenbergMarquardt, EndCriteria)
// throws "CalibratedModel::calibrate uses an unsupported type (not yet bound)".  No
// Scilab callback is involved (the objective is internal to C++); the helper-vector
// method arg alone blocks it.  The helpers themselves construct and compute their
// market/model value fine (sh_market below), and the models are fully usable with
// EXPLICIT parameters -- so this smoke test exercises construction + the analytic /
// parameter surface, not the optimizer-driven fit.

exec(get_absolute_file_path("t_models.sce") + "../out/loader.sce", -1);
mprintf("RESULT-BEGIN\n");

cal = new_TARGET();
dc  = new_Actual365Fixed();
Settings_instance().setEvaluationDate(cal.adjust(new_Date(15, 2, 2002)));
h = new_YieldTermStructureHandle(new_FlatForward(2, cal, 0.04875825, dc));

Years = TimeUnit_Years;

// ---- HullWhite(yts, a, sigma) ---------------------------------------------
hw  = new_HullWhite(h, 0.05, 0.01);
hwp = hw.params();
mprintf("hw_a=%.8f\n", hwp(1));
mprintf("hw_sigma=%.8f\n", hwp(2));
mprintf("hw_discountBond=%.8f\n", hw.discountBond(1.0, 5.0, 0.03));
mprintf("hw_discount=%.8f\n", hw.discount(2.0));
mprintf("hw_convexityBias=%.8f\n", HullWhite_convexityBias(98.0, 0.25, 0.5, 0.01, 0.05));

// ---- Vasicek(r0, a, b, sigma, lambda) -------------------------------------
va  = new_Vasicek(0.03, 0.1, 0.05, 0.01, 0.0);
vap = va.params();
mprintf("va_nparams=%d\n", size(vap, "*"));
mprintf("va_a=%.8f\n", vap(1));
mprintf("va_b=%.8f\n", vap(2));
mprintf("va_discountBond=%.8f\n", va.discountBond(1.0, 5.0, 0.03));

// ---- G2(yts, a, sigma, b, eta, rho) ---------------------------------------
g2  = new_G2(h, 0.1, 0.01, 0.1, 0.01, -0.75);
g2p = g2.params();
mprintf("g2_nparams=%d\n", size(g2p, "*"));
mprintf("g2_rho=%.8f\n", g2p(5));
mprintf("g2_discount=%.8f\n", g2.discount(3.0));

// ---- ConstantParameter(value, NoConstraint) -------------------------------
cp  = new_ConstantParameter(0.123, new_NoConstraint());
mprintf("cp_size=%d\n", cp.size());
cpp = cp.params();
mprintf("cp_value=%.8f\n", cpp(1));

// ---- CalibrationHelper: SwaptionHelper marketValue (helper wiring) ---------
idx  = new_Euribor6M(h);
jeng = new_JamshidianSwaptionEngine(hw, h);
volq = new_QuoteHandle(new_SimpleQuote(0.1148));
sh   = new_SwaptionHelper(new_Period(1, Years), new_Period(4, Years), volq, idx, ...
         new_Period(1, Years), dc, dc, h, BlackCalibrationHelper_RelativePriceError);
sh.setPricingEngine(jeng);
mprintf("sh_market=%.8f\n", sh.marketValue());
mprintf("sh_black=%.8f\n", sh.blackPrice(0.1148));

// ---- Gsr (Gaussian1d) -----------------------------------------------------
volsteps = list(new_Date(15, 2, 2004));
vols     = list(new_QuoteHandle(new_SimpleQuote(0.01)), new_QuoteHandle(new_SimpleQuote(0.01)));
revs     = list(new_QuoteHandle(new_SimpleQuote(0.01)));
gsr  = new_Gsr(h, volsteps, vols, revs, 60.0);
mprintf("gsr_nparams=%d\n", size(gsr.params(), "*"));
gsrvol = gsr.volatility();
mprintf("gsr_vol0=%.8f\n", gsrvol(1));
mprintf("gsr_zerobond=%.8f\n", gsr.zerobond(5.0, 0.0, 0.0));

// ---- LMM: AbcdMathFunction / AbcdFunction (scalar surface) ----------------
abcd = new_AbcdMathFunction(0.1, 0.2, 0.3, 0.4);
mprintf("abcd_a=%.8f\n", abcd.a());
mprintf("abcd_deriv1=%.8f\n", abcd.derivative(1.0));
mprintf("abcd_primitive1=%.8f\n", abcd.primitive(1.0));
mprintf("abcd_defint=%.8f\n", abcd.definiteIntegral(0.0, 1.0));
af = new_AbcdFunction(-0.06, 0.17, 0.54, 0.17);
mprintf("af_longterm=%.8f\n", af.longTermVolatility());
mprintf("af_inst=%.8f\n", af.instantaneousVolatility(1.0, 2.0));

// ---- LMM: LMMCurveState ---------------------------------------------------
cs = new_LMMCurveState([1.0, 2.0, 3.0, 4.0]);
cs.setOnForwardRates([0.03, 0.035, 0.04]);
mprintf("cs_nrates=%d\n", cs.numberOfRates());
mprintf("cs_fwd1=%.8f\n", cs.forwardRate(1));
mprintf("cs_swap=%.8f\n", cs.swapRate(0, 3));

// ---- SLV: HestonSLVProcess ------------------------------------------------
s0  = new_QuoteHandle(new_SimpleQuote(100.0));
qts = new_YieldTermStructureHandle(new_FlatForward(2, cal, 0.0, dc));
hp  = new_HestonProcess(h, qts, s0, 0.04, 1.0, 0.04, 0.5, -0.5);
lv  = new_LocalConstantVol(cal.adjust(new_Date(15, 2, 2002)), 0.2, dc);
slv = new_HestonSLVProcess(hp, lv, 1.0);
mprintf("slv_size=%d\n", slv.size());
mprintf("slv_factors=%d\n", slv.factors());

mprintf("RESULT-END\n");
