// Port of QuantLib-SWIG Python/test/test_sabr.py (SabrTest) to the Scilab OO
// binding.  Carries the SAME parameters and expected values as upstream.
//
// testHagenFormula: closed-form SABR vols via the free functions
//   sabrVolatility(strike, f0, t, alpha, beta, nu, rho) and
//   sabrFlochKennedyVolatility(...) (emitted self-less by the OO slice).
//     alpha=.35 beta=.85 nu=.75 rho=.85 f0=100 strike=110, t=yf(9/1/19,+6M):
//       sabrVolatility            == 0.205953   (assertAlmostEqual ..., 6)
//       sabrFlochKennedyVolatility== 0.205447   (assertAlmostEqual ..., 6)
//
// testPdeSolver: BENCHOP-SLV SABR example.  FdSabrVanillaEngine prices a European
//   call; expected NPV 0.052450313614407 (assertAlmostEqual ..., 4 -> |.|<5e-5).
//
// testSabrPdeVsCevPdeVsAnalyticCev: with nu->0 the SABR PDE, the CEV PDE and the
//   analytic CEV engine must agree; upstream checks fdSabr vs analyticCev and
//   fdCev vs analyticCev (assertAlmostEqual ..., 4 -> |.|<5e-5).
//
// Binding form: VanillaOption(PlainVanillaPayoff(Call,K), EuropeanExercise(mat))
//   .setPricingEngine(<engine>); .NPV().  Engines:
//     FdSabrVanillaEngine(f0,alpha,beta,nu,rho, rTSHandle, tGrid,xGrid,dampingSteps,...)
//     FdCEVVanillaEngine(f0,alpha,beta, rTSHandle, tGrid,xGrid)
//     AnalyticCEVEngine(f0,alpha,beta, rTSHandle)
//   all bound; the global evaluation date is pinned via Settings_instance().

exec(get_absolute_file_path("p_sabr.sce") + "assert.sce", -1);
exec(get_absolute_file_path("p_sabr.sce") + "../../out/loader.sce", -1);
suite_reset();

mprintf("RESULT-BEGIN\n");

// ====================================================== testHagenFormula
today1 = new_Date(9, 1, 2019);
dc = new_Actual365Fixed();
mat1 = today1.plus(new_Period(6, TimeUnit_Months));
t1 = dc.yearFraction(today1, mat1);

alpha = 0.35; beta = 0.85; nu = 0.75; rho = 0.85; f0 = 100.0; strike = 110.0;

sabrVol = sabrVolatility(strike, f0, t1, alpha, beta, nu, rho);
assert_close(sabrVol, 0.205953, 0.5e-6, "Hagen et al. SABR volatility");

flochKennedyVol = sabrFlochKennedyVolatility(strike, f0, t1, alpha, beta, nu, rho);
assert_close(flochKennedyVol, 0.205447, 0.5e-6, "Le Floch-Kennedy SABR volatility");

// ====================================================== testPdeSolver
today2 = new_Date(8, 1, 2019);
Settings_instance().setEvaluationDate(today2);
mat2 = today2.plus(new_Period(10 * 365, TimeUnit_Days));
t2 = dc.yearFraction(today2, mat2);

f0b = 0.07; alpha_b = 0.4; nu_b = 0.8; beta_b = 0.5; rho_b = -0.6;
strike2 = f0b * exp(-0.1 * sqrt(t2));

rTS2 = new_YieldTermStructureHandle(new_FlatForward(today2, 0.0, dc));
expected_pde = 0.052450313614407;

opt2 = new_VanillaOption(new_PlainVanillaPayoff(Option_Call, strike2), ..
                         new_EuropeanExercise(mat2));
opt2.setPricingEngine(new_FdSabrVanillaEngine(f0b, alpha_b, beta_b, nu_b, rho_b, ..
                                              rTS2, 30, 800, 30, 1, 0.8));
calc_pde = opt2.NPV();
assert_close(calc_pde, expected_pde, 0.5e-4, "BENCHOP-SLV SABR PDE NPV");

// ============================================ testSabrPdeVsCevPdeVsAnalyticCev
today3 = new_Date(1, 3, 2019);
Settings_instance().setEvaluationDate(today3);
mat3 = today3.plus(new_Period(12, TimeUnit_Months));

f0c = 1.2; alpha_c = 0.35; beta_c = 0.9; nu_c = 1e-3; rho_c = 0.25; strike3 = 1.1;
rTS3 = new_YieldTermStructureHandle(new_FlatForward(today3, 0.05, dc));

opt3 = new_VanillaOption(new_PlainVanillaPayoff(Option_Call, strike3), ..
                         new_EuropeanExercise(mat3));

opt3.setPricingEngine(new_FdSabrVanillaEngine(f0c, alpha_c, beta_c, nu_c, rho_c, ..
                                              rTS3, 30, 400, 3));
fdSabrNPV = opt3.NPV();

opt3.setPricingEngine(new_FdCEVVanillaEngine(f0c, alpha_c, beta_c, rTS3, 30, 400));
fdCevNPV = opt3.NPV();

opt3.setPricingEngine(new_AnalyticCEVEngine(f0c, alpha_c, beta_c, rTS3));
analyticCevNPV = opt3.NPV();

assert_close(fdSabrNPV, analyticCevNPV, 0.5e-4, "PDE SABR (nu->0) == analytic CEV");
assert_close(fdCevNPV,  analyticCevNPV, 0.5e-4, "PDE CEV == analytic CEV");

// restore the null evaluation date (mirrors upstream tearDown hygiene)
Settings_instance().setEvaluationDate(new_Date());

suite_report("sabr");
mprintf("RESULT-END\n");
