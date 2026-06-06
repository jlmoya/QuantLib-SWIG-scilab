// Phase-2b-2: smoke-test the SWAP-INDEX + VOL-SURFACE/CUBE surface that became bindable
// once (a) SwapIndex/SwapSpreadIndex were un-ignored (OO backend recovers
// shared_ptr<Derived> ctor args via dynamic_cast through the stored hierarchy root) and
// (b) the OO %extend default-arg-overload param-retention fix landed (a reduced overload
// binds its dropped defaulted args to their default values inside the %extend helper) ->
// un-blocking BlackVarianceCurve/Surface, SwaptionVolatilityMatrix and the SABR cube.
// Every value is cross-checked against a native QuantLib C++ run (test/golden_volcube.cpp);
// see expected/t_volcube.out.
//
// Common market: eval date 2026-06-04, Act/365 Fixed, TARGET calendar.

exec(get_absolute_file_path("t_volcube.sce") + "../out/loader.sce", -1);
mprintf("RESULT-BEGIN\n");

today = new_Date(4, 6, 2026);
Settings_instance().setEvaluationDate(today);
dc   = new_Actual365Fixed();
cal  = new_TARGET();
FOLL = BusinessDayConvention_Following;

// --- (1) SwapIndex: EuriborSwapIsdaFixA(2y) on a flat 3% forwarding curve -----------
//     SwapIndex ctor takes an IborIndex + a yield-curve handle (recovered via
//     dynamic_cast through the stored root).  EuriborSwapIsdaFixA(tenor, fwdHandle)
//     builds the underlying Euribor + ISDA fixed-leg conventions internally.
fwdTS = new_FlatForward(today, 0.03, dc);
fwd   = new_YieldTermStructureHandle(fwdTS);
swapIdx = new_EuriborSwapIsdaFixA(new_Period(2, TimeUnit_Years), fwd);
mprintf("swapindex_fixingDays=%d\n", swapIdx.fixingDays());
mprintf("swapindex_familyName=%s\n", swapIdx.familyName());
ten = swapIdx.tenor();
mprintf("swapindex_tenor_years=%d\n", ten.length());
// forward 2y swap rate fixed on 2027-06-04 (a TARGET business day); fixing(Date, bool).
fixingDate = new_Date(4, 6, 2027);
mprintf("swapindex_forwardSwapRate_1y=%.6f\n", swapIdx.fixing(fixingDate, %t));

// --- (2) SwaptionVolatilityMatrix: 2x2 option/swap grid ------------------------------
//     Native ctor (refDate, cal, bdc, optionDates, swapTenors, Matrix vols, dc).
optionDates = list(new_Date(4, 6, 2027), new_Date(4, 6, 2028));
swapTenors  = list(new_Period(1, TimeUnit_Years), new_Period(5, TimeUnit_Years));
vols = [0.20 0.18; 0.19 0.17];   // rows = option expiries, cols = swap tenors
svm = new_SwaptionVolatilityMatrix(today, cal, FOLL, optionDates, swapTenors, vols, dc);
mprintf("swaptionvolmatrix_vol_node00=%.6f\n", svm.volatility(new_Date(4,6,2027), new_Period(1,TimeUnit_Years), 0.03));
mprintf("swaptionvolmatrix_vol_node11=%.6f\n", svm.volatility(new_Date(4,6,2028), new_Period(5,TimeUnit_Years), 0.03));
mprintf("swaptionvolmatrix_blackVariance_node00=%.6f\n", svm.blackVariance(new_Date(4,6,2027), new_Period(1,TimeUnit_Years), 0.03));

// --- (3) BlackVarianceSurface: 2 expiries x 3 strikes, bilinear (default) -----------
//     %extend ctor (refDate, cal, dates, strikes, Matrix blackVols, dc [,...]); the
//     trailing Extrapolation/interpolator defaults are bound by the OO backend (Fix 2).
surfDates = list(new_Date(4, 6, 2027), new_Date(4, 6, 2028));
strikes   = [90.0 100.0 110.0];
bvols = [0.22 0.21; 0.20 0.19; 0.18 0.17];   // rows = strikes, cols = dates
bvs = new_BlackVarianceSurface(today, cal, surfDates, strikes, bvols, dc);
mprintf("blackvariancesurface_blackVol_node_K100_T1=%.6f\n", bvs.blackVol(new_Date(4,6,2027), 100.0));
mprintf("blackvariancesurface_blackVol_K100_T1p5=%.6f\n", bvs.blackVol(1.5, 100.0, %t));
mprintf("blackvariancesurface_blackVariance_K90_T2=%.6f\n", bvs.blackVariance(new_Date(4,6,2028), 90.0));

mprintf("RESULT-END\n");
