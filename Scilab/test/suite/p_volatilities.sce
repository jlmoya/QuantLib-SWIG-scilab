// Port of QuantLib-SWIG Python/test/test_volatilities.py to the Scilab OO binding.
// Three upstream fixtures:
//   SwaptionVolatilityCubeTest -- linear / SABR swaption vol cubes over an ATM
//        SwaptionVolatilityMatrix (normal & shifted-lognormal grids) + a strike-spread
//        smile.  Tests: ATM strike replication (cube.atmStrike == MakeVanillaSwap fair
//        rate), ATM volatility, and spread volatility.
//   SviSmileSectionTest        -- SviSmileSection (against fitted params) and
//        SviInterpolatedSmileSection (parameter fitting against given vols).
//   AndreasenHugeVolatilityTest -- SKIPPED (see note).
//
// Upstream expected values are kept verbatim (ATM vol 0.00453 / 0.1250, spread offsets,
// SVI ATM vol 0.325819 / wing vol 0.739775, with the upstream tolerances).
//
// Scilab-OO notes:
//   * makeQuoteHandle -> new_QuoteHandle(new_SimpleQuote(v)).
//   * ql.Matrix(rows) -> Scilab matrix literal; vol-spread matrices arrive as a
//     list(list(QuoteHandle)) (one inner list per option x swap node), exactly as in
//     t_volcube2.  strike-spreads arrive as a [row vector].
//   * SwaptionVolatilityMatrix uses the calendar-based ctor
//     (Calendar, BDC, optTenors, swapTenors, Matrix, DayCounter, eom, VolatilityType).
//   * scalar bool ctor args (eom, vegaWeightedSmileFit, isAtmCalibrated, SVI fix-flags)
//     pass as numeric 0/1.
//   * SviInterpolatedSmileSection takes its forward + atmVol as QuoteHandle and its vols as
//     a list(QuoteHandle) in this binding (the InterpolatedSmileSection<Svi> ctor shape);
//     numerically identical to the upstream plain-double form.

exec(get_absolute_file_path("p_volatilities.sce") + "assert.sce", -1);
exec(get_absolute_file_path("p_volatilities.sce") + "../../out/loader.sce", -1);
suite_reset();

mprintf("RESULT-BEGIN\n");

TOL      = 1.0e-6;     // ql.IborCoupon.usingAtParCoupons() default-off tolerance
SABR_ATM = 3.0e-4;
SABR_SPR = 12.0e-4;
SVI_TOL  = 1.0e-5;     // upstream places=5
CAL = new_TARGET();
MF  = BusinessDayConvention_ModifiedFollowing;
Years = TimeUnit_Years; Months = TimeUnit_Months; Days = TimeUnit_Days;
NORMAL = VolatilityType_Normal; SLN = VolatilityType_ShiftedLognormal;

function h = qh(v)
    h = new_QuoteHandle(new_SimpleQuote(v));
endfunction
function P = per(n, u)
    P = new_Period(n, u);
endfunction

// =================================================================== SwaptionVolatilityCubeTest
today = CAL.adjust(new_Date(12, 6, 2026));
Settings_instance().setEvaluationDate(today);
dc365 = new_Actual365Fixed();

// nominal term structure (ZERO_COUPON_DATA) -> Euribor6M + EuriborSwapIsdaFixA(1y).
zc_tenors = list(per(1,Days), per(1,Years), per(2,Years), per(3,Years), per(4,Years), ..
                 per(5,Years), per(10,Years), per(15,Years), per(20,Years), per(30,Years));
zc_rates  = [0.013 0.013 0.015 0.016 0.017 0.019 0.021 0.024 0.026 0.029];
zc_dates  = list();
for i = 1:length(zc_tenors); zc_dates($+1) = CAL.advance(today, zc_tenors(i)); end
nominal = new_ZeroCurve(zc_dates, zc_rates, dc365);
nominal.enableExtrapolation();
curve_h = new_RelinkableYieldTermStructureHandle();
curve_h.linkTo(nominal);

idx       = new_Euribor6M(curve_h);
swap_idx  = new_EuriborSwapIsdaFixA(per(1, Years), curve_h);
swap_eng  = new_DiscountingSwapEngine(curve_h);

// _get_fair_rate(exercise_date, swap_tenor): 2-day-forward-start receiver MakeVanillaSwap.
function r = fair_rate(exercise_date, swap_tenor)
    start_date = CAL.advance(exercise_date, per(2, Days));
    mvs = new_MakeVanillaSwap(swap_tenor, idx, 0.0, per(0, Days));
    mvs.withEffectiveDate(start_date);
    mvs.withFixedLegTenor(per(1, Years));
    mvs.withFixedLegDayCount(new_Thirty360(Thirty360_BondBasis));
    mvs.withFloatingLegSpread(0.0);
    mvs.withType(Swap_Receiver);
    sw = mvs.makeVanillaSwap();
    sw.setPricingEngine(swap_eng);
    r = sw.fairRate();
endfunction

// smile grid shared by every cube
SMILE_OPT = list(per(1,Years), per(10,Years), per(30,Years));
SMILE_SWP = list(per(2,Years), per(10,Years), per(30,Years));
STRIKE_SPREADS = [-0.02 -0.005 0.0 0.005 0.02];

// build a list(list(QuoteHandle)) of vol spreads from a Scilab matrix (rows = nodes).
function vs = vol_spread_list(M)
    vs = list();
    for r = 1:size(M, 1)
        row = list();
        for c = 1:size(M, 2); row($+1) = qh(M(r, c)); end
        vs($+1) = row;
    end
endfunction

// --- ATM normal matrix (17 option tenors x 14 swap tenors) ------------------------------
NORM_OPT = list(per(1,Months), per(2,Months), per(3,Months), per(6,Months), per(9,Months), ..
                per(1,Years), per(18,Months), per(2,Years), per(3,Years), per(4,Years), ..
                per(5,Years), per(7,Years), per(10,Years), per(15,Years), per(20,Years), ..
                per(25,Years), per(30,Years));
NORM_SWP = list(per(1,Years), per(2,Years), per(3,Years), per(4,Years), per(5,Years), ..
                per(6,Years), per(7,Years), per(8,Years), per(9,Years), per(10,Years), ..
                per(15,Years), per(20,Years), per(25,Years), per(30,Years));
NORM_VOLS = [ ..
 0.0086 0.00128 0.00195 0.00269 0.00327 0.00361 0.00387 0.00409 0.00427 0.00443 0.00488 0.00504 0.00508 0.00504; ..
 0.0092 0.00134 0.00197 0.00264 0.00319 0.00352 0.00383 0.00402 0.00419 0.00431 0.00478 0.00499 0.00507 0.00503; ..
 0.00112 0.00153 0.00210 0.00276 0.00327 0.00353 0.00384 0.00408 0.00426 0.00445 0.00486 0.00505 0.00509 0.00510; ..
 0.00129 0.00171 0.00226 0.00288 0.00335 0.00360 0.00388 0.00410 0.00430 0.00446 0.00487 0.00506 0.00511 0.00510; ..
 0.00146 0.00187 0.00246 0.00301 0.00342 0.00369 0.00393 0.00413 0.00432 0.00449 0.00489 0.00510 0.00513 0.00515; ..
 0.00165 0.00209 0.00263 0.00313 0.00350 0.00376 0.00400 0.00420 0.00437 0.00453 0.00488 0.00509 0.00514 0.00517; ..
 0.00209 0.00253 0.00300 0.00340 0.00370 0.00395 0.00419 0.00434 0.00450 0.00464 0.00493 0.00510 0.00513 0.00519; ..
 0.00251 0.00289 0.00332 0.00362 0.00392 0.00412 0.00432 0.00447 0.00460 0.00473 0.00496 0.00510 0.00513 0.00516; ..
 0.00340 0.00366 0.00392 0.00411 0.00432 0.00445 0.00461 0.00472 0.00480 0.00490 0.00503 0.00513 0.00513 0.00512; ..
 0.00403 0.00418 0.00436 0.00449 0.00461 0.00471 0.00482 0.00492 0.00499 0.00505 0.00512 0.00513 0.00509 0.00507; ..
 0.00440 0.00448 0.00460 0.00471 0.00484 0.00491 0.00499 0.00507 0.00514 0.00519 0.00516 0.00514 0.00506 0.00502; ..
 0.00496 0.00497 0.00504 0.00512 0.00518 0.00522 0.00526 0.00529 0.00533 0.00538 0.00526 0.00517 0.00504 0.00496; ..
 0.00539 0.00537 0.00540 0.00542 0.00544 0.00545 0.00545 0.00544 0.00544 0.00549 0.00531 0.00518 0.00501 0.00491; ..
 0.00540 0.00537 0.00538 0.00537 0.00535 0.00536 0.00535 0.00533 0.00535 0.00537 0.00514 0.00498 0.00479 0.00466; ..
 0.00528 0.00524 0.00526 0.00523 0.00522 0.00523 0.00520 0.00519 0.00518 0.00518 0.00495 0.00474 0.00454 0.00438; ..
 0.00514 0.00512 0.00513 0.00510 0.00508 0.00507 0.00503 0.00499 0.00498 0.00497 0.00476 0.00453 0.00431 0.00414; ..
 0.00496 0.00496 0.00497 0.00495 0.00495 0.00492 0.00486 0.00479 0.00474 0.00471 0.00451 0.00429 0.00408 0.00392];
NORM_MATRIX = new_SwaptionVolatilityMatrix(CAL, MF, NORM_OPT, NORM_SWP, NORM_VOLS, dc365, 0, NORMAL);

// normal vol-spread smile (9 nodes x 5 strike-spreads)
NORM_SPREADS = [ ..
 -0.0006 0.0005 0.0  0.0006  0.0006; ..
 -0.0006 0.0005 0.0  0.00065 0.0006; ..
 -0.0006 0.0001 0.0  0.0006  0.0006; ..
 -0.0006 0.0005 0.0  0.0006  0.0006; ..
 -0.0006 0.0005 0.0  0.0006  0.0006; ..
 -0.0003 0.0005 0.0  0.0003  0.0003; ..
 -0.0006 0.0005 0.0  0.0006  0.0006; ..
 -0.0006 0.0005 0.0  0.0006  0.0006; ..
 -0.0003 0.0005 0.0  0.0003  0.0003];

// --- ATM shifted-lognormal matrix (6 option tenors x 4 swap tenors) ---------------------
LN_OPT = list(per(1,Months), per(6,Months), per(3,Years), per(5,Years), per(10,Years), per(25,Years));
LN_SWP = list(per(1,Years), per(3,Years), per(10,Years), per(25,Years));
LN_VOLS = [ ..
 0.1300 0.1560 0.1390 0.1220; ..
 0.1440 0.1580 0.1460 0.1260; ..
 0.1600 0.1590 0.1470 0.1290; ..
 0.1640 0.1470 0.1370 0.1220; ..
 0.1400 0.1300 0.1250 0.1100; ..
 0.1130 0.1090 0.1070 0.0930];
LN_MATRIX = new_SwaptionVolatilityMatrix(CAL, MF, LN_OPT, LN_SWP, LN_VOLS, dc365, 0, SLN);

LN_SPREADS = [ ..
 0.0599 0.0049 0.0000 -0.0001  0.0127; ..
 0.0729 0.0086 0.0000 -0.0024  0.0098; ..
 0.0738 0.0102 0.0000 -0.0039  0.0065; ..
 0.0465 0.0063 0.0000 -0.0032 -0.0010; ..
 0.0558 0.0084 0.0000 -0.0050 -0.0057; ..
 0.0576 0.0083 0.0000 -0.0043 -0.0014; ..
 0.0437 0.0059 0.0000 -0.0030 -0.0006; ..
 0.0533 0.0078 0.0000 -0.0045 -0.0046; ..
 0.0545 0.0079 0.0000 -0.0042 -0.0020];

// --- linear cube builder ----------------------------------------------------------------
function cube = build_linear_cube(matrix, spread_matrix)
    mh = new_SwaptionVolatilityStructureHandle(matrix);
    cube = new_InterpolatedSwaptionVolatilityCube(mh, SMILE_OPT, SMILE_SWP, STRIKE_SPREADS, ..
               vol_spread_list(spread_matrix), swap_idx, swap_idx, 0);
    cube.enableExtrapolation();
endfunction

// --- SABR cube builder (per-node alpha/beta/nu/rho guess = 0.2/0.5/0.4/0.0) --------------
function cube = build_sabr_cube(matrix, spread_matrix)
    mh = new_SwaptionVolatilityStructureHandle(matrix);
    n_nodes = length(SMILE_OPT) * length(SMILE_SWP);   // 3 x 3 = 9
    guess = list();
    for k = 1:n_nodes
        g = list(qh(0.2), qh(0.5), qh(0.4), qh(0.0));
        guess($+1) = g;
    end
    isFixed = [%f %f %f %f];   // no SABR parameter fixed
    cube = new_SabrSwaptionVolatilityCube(mh, SMILE_OPT, SMILE_SWP, STRIKE_SPREADS, ..
               vol_spread_list(spread_matrix), swap_idx, swap_idx, 0, ..
               guess, isFixed, 1);   // vegaWeighted=0, isAtmCalibrated=1
    cube.enableExtrapolation();
endfunction

// assertion helpers (mirror the upstream _assert_* methods)
function assert_atm_strike(cube, name)
    opt_t = per(1, Years); swap_t = per(10, Years);
    ex_dt = cube.optionDateFromTenor(opt_t);
    expected = fair_rate(ex_dt, swap_t);
    actual   = cube.atmStrike(ex_dt, swap_t);
    assert_close(actual, expected, TOL, name + ": ATM strike replicates fair rate");
endfunction
function assert_atm_vol(cube, opt_t, swap_t, expvol, tol, name)
    od = cube.optionDateFromTenor(opt_t);
    k  = cube.atmStrike(od, swap_t);
    assert_close(cube.volatility(od, swap_t, k), expvol, tol, name + ": ATM vol");
endfunction
function assert_spread_vol(cube, opt_t, swap_t, spread, expvol, tol, name)
    od = cube.optionDateFromTenor(opt_t);
    k  = cube.atmStrike(od, swap_t) + spread;
    assert_close(cube.volatility(od, swap_t, k), expvol, tol, name + ": spread vol");
endfunction

// --- linear NORMAL cube --------------------------------------------------------
lin_norm = build_linear_cube(NORM_MATRIX, NORM_SPREADS);
assert_atm_strike(lin_norm, "linear-normal");
assert_atm_vol(lin_norm, per(1,Years), per(10,Years), 0.00453, TOL, "linear-normal");
assert_spread_vol(lin_norm, per(1,Years), per(10,Years), -0.02, 0.00453 - 0.0006, TOL, "linear-normal");

// --- linear LOGNORMAL cube -----------------------------------------------------
lin_ln = build_linear_cube(LN_MATRIX, LN_SPREADS);
assert_atm_strike(lin_ln, "linear-lognormal");
assert_atm_vol(lin_ln, per(10,Years), per(10,Years), 0.1250, TOL, "linear-lognormal");
assert_spread_vol(lin_ln, per(10,Years), per(10,Years), -0.02, 0.125 + 0.0558, TOL, "linear-lognormal");

// --- SABR LOGNORMAL cube -------------------------------------------------------
sabr_ln = build_sabr_cube(LN_MATRIX, LN_SPREADS);
assert_atm_strike(sabr_ln, "sabr-lognormal");
assert_atm_vol(sabr_ln, per(10,Years), per(10,Years), 0.1250, SABR_ATM, "sabr-lognormal");
assert_spread_vol(sabr_ln, per(10,Years), per(10,Years), -0.02, 0.125 + 0.0558, SABR_SPR, "sabr-lognormal");

// =================================================================== SviSmileSectionTest
Settings_instance().setEvaluationDate(new_Date(3, Month_May, 2022));
svi_dc = new_Actual365Fixed();
svi_expiry = new_Date(16, Month_December, 2022);

// --- test_svi_smile_section (fitted params a,b,sigma,rho,m) ---
svi = new_SviSmileSection(svi_expiry, 100.0, [-0.651304 0.986546 0.838493 0.520853 0.695177]);
assert_close(svi.volatility(100.0), 0.325819, SVI_TOL, "SviSmileSection ATM vol");
assert_close(svi.volatility(257.328), 0.739775, SVI_TOL, "SviSmileSection wing vol K=257.328");

// --- test_svi_interpolated_smile_section (parameter fitting against given vols) ---
svi_strikes = [25.6134 48.5585 71.5027 94.4478 117.3920 140.3372 163.2814 186.2265 209.1707 232.1149];
svi_vols    = [0.881504 0.627807 0.456964 0.343740 0.297482 0.321816 0.390772 0.476758 0.565635 0.651507];
svi_vol_h = list();
for i = 1:length(svi_vols); svi_vol_h($+1) = qh(svi_vols(i)); end
// (expiry, forwardQH, strikes, hasFloatingStrikes=0, atmVolQH, volsList, a,b,sigma,rho,m, 5 fix-flags=0)
svi_int = new_SviInterpolatedSmileSection(svi_expiry, qh(100.0), svi_strikes, 0, qh(0.325819), ..
              svi_vol_h, -0.6, 0.9, 0.8, 0.5, 0.6, 0, 0, 0, 0, 0);
assert_close(svi_int.volatility(100.0), 0.325819, SVI_TOL, "SviInterpolatedSmileSection ATM vol");
assert_close(svi_int.volatility(257.328), 0.739775, SVI_TOL, "SviInterpolatedSmileSection wing vol K=257.328");

// =================================================================== AndreasenHugeVolatilityTest
// upstream: testLocalVolCalibration is SKIPPED -- the Andreasen-Huge local-vol calibration
// pipeline is not bound: ql.CalibrationSet, ql.AndreasenHugeVolatilityInterpl and the
// ql.MCEuropeanEngine used to price the calibrated surface are all absent from the binding
// (sci_new_CalibrationSet / sci_new_AndreasenHugeVolatilityInterpl / sci_new_MCEuropeanEngine
// are not generated).  AndreasenHugeLocalVolAdapter exists but cannot be fed an interpolator.

suite_report("volatilities");
mprintf("RESULT-END\n");
