// Phase-2b-2 (batch 2): smoke-test the newly-bound + re-enabled QuantLib surfaces from
// Scilab 2026 against the generated libsciquantlib:
//   * InterpolatedSpreadDiscountCurve  (spreaddiscountcurve.i): spread-over-base discount
//   * FittedBondDiscountCurve          (fittedbondcurve.i): exponential-splines bond fit
//   * USCPI zero inflation index + InterpolatedZeroInflationCurve (inflation.i)
//   * DiscreteAveragingAsianOption     (re-enabled; vector<Date> ctor) + analytic geo engine
//   * CliquetOption                    (re-enabled; vector<Date> ctor) + analytic engine
//   * BrownianBridge / getCovariance   (montecarlo.i)
//
// Every printed value is cross-checked against native QuantLib in
// test/golden_inflation_mc.cpp (same Homebrew QuantLib 1.42.1).
// Common scenario: eval date 2026-06-04, Actual365Fixed, TARGET calendar.
//
// Golden (golden_inflation_mc.cpp):
//   spread_disc_node=0.960741  spread_disc_mid=0.944090
//   fitted_disc_1y=0.966346    fitted_disc_2y=0.934160
//   cpi_fixing=310.000000      infl_zero_node=0.025992  infl_zero_mid=0.026493
//   asian_npv=6.721849         cliquet_npv=13.852124
//   bb_size=4                  cov_00=0.040000  cov_01=0.030000  cov_11=0.090000

exec(get_absolute_file_path("t_inflation_mc.sce") + "../out/loader.sce", -1);
mprintf("RESULT-BEGIN\n");

Continuous = Compounding_Continuous; Annual = Frequency_Annual;

today = new_Date(4, 6, 2026);
Settings_instance().setEvaluationDate(today);
dc  = new_Actual365Fixed();
cal = new_TARGET();
s0  = today.serialNumber();

d0 = new_Date(s0);
d1 = new_Date(s0 + 365);
d2 = new_Date(s0 + 730);
d3 = new_Date(s0 + 1095);
dMid = new_Date(s0 + 547);
curveDates = list(d0, d1, d2, d3);

// ===================================================== SPREAD DISCOUNT CURVE
// base flat-forward 3% continuous, wrapped in a handle; spread expressed as DFs.
base  = new_FlatForward(today, 0.03, dc);
hBase = new_YieldTermStructureHandle(base);
sc = new_SpreadDiscountCurve(hBase, curveDates, [1.0 0.990 0.985 0.980]);
mprintf("spread_disc_node=%.6f\n", sc.discount(d1));
mprintf("spread_disc_mid=%.6f\n",  sc.discount(dMid));

// ===================================================== FITTED BOND DISCOUNT CURVE
// three fixed-rate bond helpers (1y/2y/3y, 4% annual coupon), exponential-splines fit.
settlementDays = 0;
faceAmount     = 100.0;
ann            = new_Period(Annual);

mat1 = new_Date(s0 + 365);  mat2 = new_Date(s0 + 730);  mat3 = new_Date(s0 + 1095);
sch1 = new_Schedule(today, mat1, ann, cal, BusinessDayConvention_Unadjusted, BusinessDayConvention_Unadjusted, DateGeneration_Backward, 0);
sch2 = new_Schedule(today, mat2, ann, cal, BusinessDayConvention_Unadjusted, BusinessDayConvention_Unadjusted, DateGeneration_Backward, 0);
sch3 = new_Schedule(today, mat3, ann, cal, BusinessDayConvention_Unadjusted, BusinessDayConvention_Unadjusted, DateGeneration_Backward, 0);

q1 = new_QuoteHandle(new_SimpleQuote(100.5));
q2 = new_QuoteHandle(new_SimpleQuote(101.0));
q3 = new_QuoteHandle(new_SimpleQuote(101.5));
h1 = new_FixedRateBondHelper(q1, settlementDays, faceAmount, sch1, [0.040], dc);
h2 = new_FixedRateBondHelper(q2, settlementDays, faceAmount, sch2, [0.040], dc);
h3 = new_FixedRateBondHelper(q3, settlementDays, faceAmount, sch3, [0.040], dc);

fitting = new_ExponentialSplinesFitting(1);   // constrainAtZero=1
fbc = new_FittedBondDiscountCurve(settlementDays, cal, list(h1, h2, h3), dc, fitting, 1.0e-10, 10000);
mprintf("fitted_disc_1y=%.6f\n", fbc.discount(d1));
mprintf("fitted_disc_2y=%.6f\n", fbc.discount(d2));

// ===================================================== INFLATION INDEX + ZERO CURVE
cpi = new_USCPI();
fixDate = new_Date(1, 3, 2026);
cpi.addFixing(fixDate, 310.0, 1);   // forceOverwrite=1
mprintf("cpi_fixing=%.6f\n", cpi.fixing(fixDate));

zic = new_ZeroInflationCurve(today, curveDates, [0.025 0.026 0.027 0.028], Frequency_Monthly, dc);
mprintf("infl_zero_node=%.6f\n", zic.zeroRate(d1));
mprintf("infl_zero_mid=%.6f\n",  zic.zeroRate(dMid));

// ===================================================== BLACK-SCHOLES PROCESS (Asian/Cliquet)
spot = new_SimpleQuote(100.0);
rTS  = new_FlatForward(today, 0.05, dc);
qTS  = new_FlatForward(today, 0.00, dc);
vol  = new_BlackConstantVol(today, cal, 0.20, dc);
proc = new_BlackScholesMertonProcess(new_QuoteHandle(spot), new_YieldTermStructureHandle(qTS), new_YieldTermStructureHandle(rTS), new_BlackVolTermStructureHandle(vol));

// ===================================================== DISCRETE-AVERAGING ASIAN (re-enabled)
f1 = new_Date(s0 + 91);  f2 = new_Date(s0 + 182);  f3 = new_Date(s0 + 273);  f4 = new_Date(s0 + 364);
fixingDates = list(f1, f2, f3, f4);
payoff = new_PlainVanillaPayoff(Option_Call, 100.0);
exer   = new_EuropeanExercise(d1);
asian  = new_DiscreteAveragingAsianOption(Average_Geometric, 0.0, 0, fixingDates, payoff, exer);
asian.setPricingEngine(new_AnalyticDiscreteGeometricAveragePriceAsianEngine(proc));
mprintf("asian_npv=%.6f\n", asian.NPV());

// ===================================================== CLIQUET (re-enabled)
resetDates = list(f1, f2, f3);
pctPayoff  = new_PercentageStrikePayoff(Option_Call, 1.0);
cliqExer   = new_EuropeanExercise(d1);
cliquet    = new_CliquetOption(pctPayoff, cliqExer, resetDates);
cliquet.setPricingEngine(new_AnalyticCliquetEngine(proc));
mprintf("cliquet_npv=%.6f\n", cliquet.NPV());

// ===================================================== MONTE-CARLO TOOLS
bb = new_BrownianBridge(4);
mprintf("bb_size=%d\n", bb.size());

// getCovariance is a free function whose Matrix return marshals as a NATIVE Scilab
// matrix (qlmatrix -> createMatrixOfDouble), so it is indexed with 1-based Scilab
// matrix syntax cov(i,j) -- not a .at() object method.
cov = getCovariance([0.20 0.30], [1.0 0.5 ; 0.5 1.0]);
mprintf("cov_00=%.6f\n", cov(1, 1));
mprintf("cov_01=%.6f\n", cov(1, 2));
mprintf("cov_11=%.6f\n", cov(2, 2));

mprintf("RESULT-END\n");
