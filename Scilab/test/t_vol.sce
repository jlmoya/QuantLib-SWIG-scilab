// Phase-2b-2: smoke-test the VOLATILITY batch (volatilities.i / localvolatilities.i /
// volatilitymodels.i / old_volatility.i).  Every value is cross-checked against a
// native QuantLib C++ run (test/golden_vol.cpp); see expected/t_vol.out.
//
// CONCRETE vol objects are used for method dispatch (the Handle<T> pointee-method path
// is a known backend gap).  Handles appear only as CONSTRUCTOR args (LocalVolSurface),
// which is safe.
//
// Common market: eval date 2026-06-04, Act/365 Fixed, TARGET calendar.

exec(get_absolute_file_path("t_vol.sce") + "../out/loader.sce", -1);
mprintf("RESULT-BEGIN\n");

today = new_Date(4, 6, 2026);
Settings_instance().setEvaluationDate(today);
dc   = new_Actual365Fixed();
cal  = new_TARGET();
mat  = new_Date(4, 6, 2027);     // T = 1y
mat2 = new_Date(4, 6, 2028);     // T = 2y
FOLL = BusinessDayConvention_Following;

// --- (1) BlackConstantVol: flat 20% lognormal Black vol --------------------------
bcv = new_BlackConstantVol(today, cal, 0.20, dc);
mprintf("blackconstantvol_blackVol_T1_K100=%.6f\n", bcv.blackVol(mat, 100.0));
mprintf("blackconstantvol_blackVariance_T1_K100=%.6f\n", bcv.blackVariance(mat, 100.0));
mprintf("blackconstantvol_blackForwardVol_1y2y=%.6f\n", bcv.blackForwardVol(mat, mat2, 100.0));

// --- (2) ConstantOptionletVolatility: flat 25% caplet vol ------------------------
cov = new_ConstantOptionletVolatility(today, cal, FOLL, 0.25, dc);
mprintf("constantoptionletvol_volatility_T1_K3pct=%.6f\n", cov.volatility(mat, 0.03));
mprintf("constantoptionletvol_blackVariance_T1_K3pct=%.6f\n", cov.blackVariance(mat, 0.03));

// --- (3) ConstantSwaptionVolatility: flat 18% swaption vol -----------------------
csv = new_ConstantSwaptionVolatility(today, cal, FOLL, 0.18, dc);
swapTenor = new_Period(5, TimeUnit_Years);
mprintf("constantswaptionvol_volatility_1y_5y_K4pct=%.6f\n", csv.volatility(mat, swapTenor, 0.04));

// --- (4) LocalConstantVol: flat 30% local vol ------------------------------------
lcv = new_LocalConstantVol(today, 0.30, dc);
mprintf("localconstantvol_localVol_T1_K100=%.6f\n", lcv.localVol(mat, 100.0));

// --- (5) LocalVolSurface over a flat BlackConstantVol(22%), r=5%, q=0% ------------
//     Dupire local vol of a constant Black vol == that constant (22%).
spot   = new_SimpleQuote(100.0);
rTS    = new_FlatForward(today, 0.05, dc);
qTS    = new_FlatForward(today, 0.00, dc);
bcv22  = new_BlackConstantVol(today, cal, 0.22, dc);
hBlack = new_BlackVolTermStructureHandle(bcv22);
hRTS   = new_YieldTermStructureHandle(rTS);
hQTS   = new_YieldTermStructureHandle(qTS);
lvs    = new_LocalVolSurface(hBlack, hRTS, hQTS, 100.0);
mprintf("localvolsurface_localVol_T0p5_K100=%.6f\n", lvs.localVol(0.5, 100.0, %t));

// --- (6) FlatSmileSection: flat 21% smile at T=1y, atmLevel=100 ------------------
fss = new_FlatSmileSection(mat, 0.21, dc, today, 100.0);
mprintf("flatsmilesection_volatility_K100=%.6f\n", fss.volatility(100.0));
mprintf("flatsmilesection_variance_K100=%.6f\n", fss.variance(100.0));
mprintf("flatsmilesection_atmLevel=%.6f\n", fss.atmLevel());

// --- (7) SabrSmileSection at T=1y, forward=100, params {alpha,beta,nu,rho} --------
sabr = new_SabrSmileSection(mat, 100.0, [0.15 0.5 0.4 -0.3], today, dc);
mprintf("sabrsmilesection_alpha=%.6f\n", sabr.alpha());
mprintf("sabrsmilesection_beta=%.6f\n", sabr.beta());
mprintf("sabrsmilesection_nu=%.6f\n", sabr.nu());
mprintf("sabrsmilesection_rho=%.6f\n", sabr.rho());
mprintf("sabrsmilesection_volatility_K90=%.6f\n", sabr.volatility(90.0));
mprintf("sabrsmilesection_volatility_K110=%.6f\n", sabr.volatility(110.0));

// --- (8) free function sabrVolatility(strike,forward,expiryTime,alpha,beta,nu,rho) -
mprintf("sabrVolatility_free_K90=%.6f\n", sabrVolatility(90.0, 100.0, 1.0, 0.15, 0.5, 0.4, -0.3));

// --- (9) CapFloorTermVolCurve: vol curve over Period lengths (nodes 1y/2y/3y) ------
//     Built from a list(...) of Period + a [vols] row.  Queried via the Time overload
//     volatility(Time, strike, extrapolate) at t = 2.005479 (the Act/365 year-fraction
//     of the 2y node) -> the 0.22 node.  NOTE: the Period overload misroutes through
//     the OO overload set (volatility(Period,..)/(Date,..)/(Time,..)) and is NOT used.
lengths = list(new_Period(1, TimeUnit_Years), new_Period(2, TimeUnit_Years), new_Period(3, TimeUnit_Years));
cftvc   = new_CapFloorTermVolCurve(today, cal, FOLL, lengths, [0.20 0.22 0.24], dc);
mprintf("capfloortermvolcurve_volatility_t2y_K3pct=%.6f\n", cftvc.volatility(2.005479, 0.03, %t));

mprintf("RESULT-END\n");
