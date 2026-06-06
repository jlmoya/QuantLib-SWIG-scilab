// Phase-2b-2 (container method args/returns): model CALIBRATION + curve INTROSPECTION.
//
// Mirrors test/golden_calibration.cpp EXACTLY (same inputs, same printed quantities, same
// formatting); every value below is cross-checked against the genuine Homebrew QuantLib
// 1.42.1 computation in golden_calibration.cpp -- nothing is pinned by hand.
//
// (a) HullWhite calibration to TWO co-terminal SwaptionHelpers (flat Black vol 0.1148,
//     JamshidianSwaptionEngine, LevenbergMarquardt + EndCriteria).  CalibratedModel::
//     calibrate takes std::vector<shared_ptr<CalibrationHelper>> as a METHOD arg, which
//     the framework table-driven invoke path cannot deliver -- so it is reached through
//     the SELF-FUL gateway emitted by the OO backend:
//       CalibratedModel_calibrate(model, list(h1,h2), method, endCriteria)
//     (receiver recovered at Scilab arg 1; the helper list read directly off the stack;
//      OptimizationMethod&/EndCriteria& recovered by-ref; the optimizer objective is
//      internal to C++ -- no Scilab callback).  Calibrated a/sigma read back via params().
// (b) An InterpolatedZeroCurve's times()/data() are std::vector<Time>/<Real> METHOD
//     RETURNs delivered to Scilab as row vectors (the vec method-return path).

exec(get_absolute_file_path("t_calibration.sce") + "../out/loader.sce", -1);
mprintf("RESULT-BEGIN\n");

cal = new_TARGET();
dc  = new_Actual365Fixed();
Settings_instance().setEvaluationDate(cal.adjust(new_Date(15, 2, 2002)));
h = new_YieldTermStructureHandle(new_FlatForward(2, cal, 0.04875825, dc));
Years = TimeUnit_Years;

// ---- (a) HullWhite calibration to two swaption helpers --------------------
hw   = new_HullWhite(h);                          // default a=0.1, sigma=0.01
jeng = new_JamshidianSwaptionEngine(hw, h);
idx  = new_Euribor6M(h);

volq1 = new_QuoteHandle(new_SimpleQuote(0.1148));
h1 = new_SwaptionHelper(new_Period(1, Years), new_Period(4, Years), volq1, idx, ...
       new_Period(1, Years), dc, dc, h, BlackCalibrationHelper_RelativePriceError);
h1.setPricingEngine(jeng);

volq2 = new_QuoteHandle(new_SimpleQuote(0.1148));
h2 = new_SwaptionHelper(new_Period(2, Years), new_Period(3, Years), volq2, idx, ...
       new_Period(1, Years), dc, dc, h, BlackCalibrationHelper_RelativePriceError);
h2.setPricingEngine(jeng);

om = new_LevenbergMarquardt(1.0e-8, 1.0e-8, 1.0e-8);
ec = new_EndCriteria(10000, 100, 1.0e-8, 1.0e-8, 1.0e-8);
// SELF-FUL gateway: model.calibrate(...) is unavailable via obj.method (vecobj method
// arg); call the emitted top-level CalibratedModel_calibrate(self, list(helpers), ...).
CalibratedModel_calibrate(hw, list(h1, h2), om, ec);

p = hw.params();
mprintf("cal_nparams=%d\n", size(p, "*"));
mprintf("cal_a=%.8f\n", p(1));
mprintf("cal_sigma=%.8f\n", p(2));

// ---- (b) InterpolatedZeroCurve times()/data() (vector method returns) ------
d0 = new_Date(15, 2, 2002); d1 = new_Date(15, 2, 2003);
d2 = new_Date(15, 2, 2004); d3 = new_Date(15, 2, 2007);
zc = new_ZeroCurve(list(d0, d1, d2, d3), [0.030, 0.035, 0.040, 0.050], dc);
zt = zc.times();      // std::vector<Time>  -> Scilab row vector
zd = zc.data();       // std::vector<Real>  -> Scilab row vector
mprintf("zc_ntimes=%d\n", size(zt, "*"));
mprintf("zc_t1=%.8f\n", zt(2));     // Scilab 1-based; golden zt[1]
mprintf("zc_t3=%.8f\n", zt(4));     // golden zt[3]
mprintf("zc_d0=%.8f\n", zd(1));     // golden zd[0]
mprintf("zc_d3=%.8f\n", zd(4));     // golden zd[3]

mprintf("RESULT-END\n");
