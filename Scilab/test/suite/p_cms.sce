// Port of QuantLib-SWIG Python/test/test_cms.py (CmsTest) to the Scilab OO binding.
//
//   testFairRate: a CappedFlooredCmsCoupon priced with the NumericHaganPricer and the
//     AnalyticHaganPricer (each of the 4 GFunctionFactory yield-curve models) must agree
//     on the coupon rate to within 2e-4 (Hagan flat-vol equivalence).
//   testParity:   for capped/floored CMS coupons, caplet + floorlet == swaplet (shifted by
//     the strike accrual), i.e. put-call parity, to within 2e-5, over {ATM matrix, SABR
//     cube, interpolated cube} x {4 models} x {numeric, analytic} pricers x strikes {2%,7%}.
//
// Market (upstream pins referenceDate = TARGET.adjust(todaysDate()); here a fixed business
// day for determinism): termStructure = flat 5% (Act/365).  ATM swaption-vol MATRIX over
// 6 option tenors x 4 swap tenors (the upstream self.m), Following.  Two vol CUBES on top
// (SABR + interpolated), built from list-of-lists of QuoteHandle vol-spreads/guesses --
// the same nested-vector ctor idiom proven in t_volcube2.sce.
//
// Adaptations vs upstream:
//   - The ATM vol matrix is passed as a plain Scilab numeric matrix (the
//     SwaptionVolatilityMatrix(cal, bdc, optTenors, swapTenors, M, dc) overload whose
//     vol arg is a dense matrix), not wrapped in ql.Matrix.
//   - Scalar bool ctor args (vegaWeightedSmileFit, isAtmCalibrated) pass as 0/1;
//     isParameterFixed passes as a Scilab boolean row vector (-> std::vector<bool>).
//   - termStructure.discount()/.referenceDate() are read off the underlying curve OBJECT
//     (FlatForward IS-A YieldTermStructure); the handle methods are a tracked crash.
//   - Mean-reversion / vol-spread / guess quotes use new_QuoteHandle(new_SimpleQuote(x))
//     (carries the "QuoteHandle" base) rather than makeQuoteHandle(x).

exec(get_absolute_file_path("p_cms.sce") + "assert.sce", -1);
exec(get_absolute_file_path("p_cms.sce") + "../../out/loader.sce", -1);
suite_reset();

mprintf("RESULT-BEGIN\n");

calendar = new_TARGET();
referenceDate = calendar.adjust(new_Date(15, 6, 2021));    // pinned business day
Settings_instance().setEvaluationDate(referenceDate);

dc = new_Actual365Fixed();
curveObj = new_FlatForward(referenceDate, 0.05, dc);
termStructure = new_YieldTermStructureHandle(curveObj);

Years  = TimeUnit_Years;
Months = TimeUnit_Months;
FOLL   = BusinessDayConvention_Following;

// --- ATM vol matrix: 6 option tenors x 4 swap tenors ------------------------------
atmOptionTenors = list(new_Period(1, Months), new_Period(6, Months), new_Period(1, Years), ..
                       new_Period(5, Years), new_Period(10, Years), new_Period(30, Years));
atmSwapTenors   = list(new_Period(1, Years), new_Period(5, Years), new_Period(10, Years), ..
                       new_Period(30, Years));
mMat = [0.1300 0.1560 0.1390 0.1220
        0.1440 0.1580 0.1460 0.1260
        0.1600 0.1590 0.1470 0.1290
        0.1640 0.1470 0.1370 0.1220
        0.1400 0.1300 0.1250 0.1100
        0.1130 0.1090 0.1070 0.0930];
atmVol = new_SwaptionVolatilityStructureHandle( ..
            new_SwaptionVolatilityMatrix(calendar, FOLL, atmOptionTenors, atmSwapTenors, mMat, dc));

// --- cube grids -------------------------------------------------------------------
optionTenors = list(new_Period(1, Years), new_Period(10, Years), new_Period(30, Years));
swapTenors   = list(new_Period(2, Years), new_Period(10, Years), new_Period(30, Years));
strikeSpreads = [-0.020 -0.005 0.000 0.005 0.020];
nRows = 9;   // 3 option tenors x 3 swap tenors

volSpreadsMatrix = [0.0599 0.0049 0.0000 -0.0001 0.0127
                    0.0729 0.0086 0.0000 -0.0024 0.0098
                    0.0738 0.0102 0.0000 -0.0039 0.0065
                    0.0465 0.0063 0.0000 -0.0032 -0.0010
                    0.0558 0.0084 0.0000 -0.0050 -0.0057
                    0.0576 0.0083 0.0000 -0.0043 -0.0014
                    0.0437 0.0059 0.0000 -0.0030 -0.0006
                    0.0533 0.0078 0.0000 -0.0045 -0.0046
                    0.0545 0.0079 0.0000 -0.0042 -0.0020];
volSpreads = list();
for i = 1:nRows
    row = list();
    for j = 1:5
        row($+1) = new_QuoteHandle(new_SimpleQuote(volSpreadsMatrix(i, j)));
    end
    volSpreads($+1) = row;
end

iborIndex = new_Euribor6M(termStructure);
swapIndexBase      = new_EuriborSwapIsdaFixA(new_Period(10, Years), termStructure);
shortSwapIndexBase = new_EuriborSwapIsdaFixA(new_Period(2, Years), termStructure);

vegaWeightedSmileFit = 0;

// interpolated cube (SabrVolCube2 upstream).  enableExtrapolation() is called on the cube
// OBJECT before wrapping it in the handle: SwaptionVolatilityStructureHandle.enable-
// Extrapolation() is a tracked crash (it dynamic_casts the stored Handle as a TermStructure;
// same defect family as YieldTermStructureHandle.discount()).  The structure object carries
// enableExtrapolation via its TermStructure base, and the handle observes the same object.
cube2obj = new_InterpolatedSwaptionVolatilityCube(atmVol, optionTenors, swapTenors, ..
              strikeSpreads, volSpreads, swapIndexBase, shortSwapIndexBase, vegaWeightedSmileFit);
cube2obj.enableExtrapolation();
SabrVolCube2 = new_SwaptionVolatilityStructureHandle(cube2obj);

// SABR cube (SabrVolCube1 upstream): guess alpha/beta/nu/rho per node, fix beta only.
guessRowVals = [0.2 0.5 0.4 0.0];
guess = list();
for i = 1:nRows
    row = list();
    for j = 1:4
        row($+1) = new_QuoteHandle(new_SimpleQuote(guessRowVals(j)));
    end
    guess($+1) = row;
end
isParameterFixed = [%f %t %f %f];
isAtmCalibrated = 0;
// (upstream leaves SabrVolCube1 extrapolation disabled -- the line is commented out there.)
SabrVolCube1 = new_SwaptionVolatilityStructureHandle( ..
    new_SabrSwaptionVolatilityCube(atmVol, optionTenors, swapTenors, strikeSpreads, ..
        volSpreads, swapIndexBase, shortSwapIndexBase, vegaWeightedSmileFit, ..
        guess, isParameterFixed, isAtmCalibrated));

// --- Hagan pricers (one numeric + one analytic per yield-curve model) -------------
yieldCurveModels = [GFunctionFactory_Standard, GFunctionFactory_ExactYield, ..
                    GFunctionFactory_ParallelShifts, GFunctionFactory_NonParallelShifts];
zeroMeanRev = new_QuoteHandle(new_SimpleQuote(0.0));

numericPricers = list();
analyticPricers = list();
for k = 1:size(yieldCurveModels, "*")
    numericPricers($+1)  = new_NumericHaganPricer(atmVol, yieldCurveModels(k), zeroMeanRev);
    analyticPricers($+1) = new_AnalyticHaganPricer(atmVol, yieldCurveModels(k), zeroMeanRev);
end

// ================================================================ testFairRate
swapIndex = new_SwapIndex("EuriborSwapIsdaFixA", new_Period(10, Years), ..
                iborIndex.fixingDays(), iborIndex.currency(), iborIndex.fixingCalendar(), ..
                new_Period(1, Years), BusinessDayConvention_Unadjusted, ..
                iborIndex.dayCounter(), iborIndex);
ref = curveObj.referenceDate();
startDate = ref.plus(new_Period(20, Years));
paymentDate = startDate.plus(new_Period(1, Years));
endDate = paymentDate;
nominal = 1.0;
infiniteCap = nullDouble();
infiniteFloor = nullDouble();
gearing = 1.0;
spread = 0.0;
// isInArrears (last arg) passes as 0/1 (the gateway reads a double scalar, not a Scilab
// boolean) -- the established convention for boolean ctor args in this binding.
coupon = new_CappedFlooredCmsCoupon(paymentDate, nominal, startDate, endDate, ..
            swapIndex.fixingDays(), swapIndex, gearing, spread, infiniteCap, infiniteFloor, ..
            startDate, endDate, iborIndex.dayCounter(), 0);

for k = 1:size(yieldCurveModels, "*")
    np = numericPricers(k);
    np.setSwaptionVolatility(atmVol);
    coupon.setPricer(np);
    rate0 = coupon.rate();
    ap = analyticPricers(k);
    ap.setSwaptionVolatility(atmVol);
    coupon.setPricer(ap);
    rate1 = coupon.rate();
    assert_true(abs(rate1 - rate0) < 2.0e-4, ..
                "Hagan numeric vs analytic fair rate (model " + string(k) + ")");
end

// ================================================================ testParity
swaptionVols = list(atmVol, SabrVolCube1, SabrVolCube2);
swapIndexP = new_EuriborSwapIsdaFixA(new_Period(10, Years), iborIndex.forwardingTermStructure());
startDateP = ref.plus(new_Period(20, Years));
paymentDateP = startDateP.plus(new_Period(1, Years));
endDateP = paymentDateP;
discount = curveObj.discount(paymentDateP);

swaplet = new_CappedFlooredCmsCoupon(paymentDateP, nominal, startDateP, endDateP, ..
            swapIndexP.fixingDays(), swapIndexP, gearing, spread, infiniteCap, infiniteFloor, ..
            startDateP, endDateP, iborIndex.dayCounter());

strikes = [0.02, 0.07];
for ks = 1:size(strikes, "*")
    kk = strikes(ks);
    caplet = new_CappedFlooredCmsCoupon(paymentDateP, nominal, startDateP, endDateP, ..
                swapIndexP.fixingDays(), swapIndexP, gearing, spread, kk, infiniteFloor, ..
                startDateP, endDateP, iborIndex.dayCounter());
    floorlet = new_CappedFlooredCmsCoupon(paymentDateP, nominal, startDateP, endDateP, ..
                swapIndexP.fixingDays(), swapIndexP, gearing, spread, infiniteCap, kk, ..
                startDateP, endDateP, iborIndex.dayCounter());
    for iv = 1:size(swaptionVols)
        vol = swaptionVols(iv);
        for k = 1:size(yieldCurveModels, "*")
            np = numericPricers(k); ap = analyticPricers(k);
            np.setSwaptionVolatility(vol);
            ap.setSwaptionVolatility(vol);
            pricers = list(np, ap);
            for ip = 1:size(pricers)
                p = pricers(ip);
                swaplet.setPricer(p);
                caplet.setPricer(p);
                floorlet.setPricer(p);
                swapletPrice = swaplet.price(termStructure) + ..
                               swaplet.accrualPeriod() * kk * discount;
                capletPrice = caplet.price(termStructure);
                floorletPrice = floorlet.price(termStructure);
                assert_true(abs(capletPrice + floorletPrice - swapletPrice) < 2.0e-5, ..
                    "CMS put-call parity (strike " + string(ks) + ", vol " + string(iv) + ..
                    ", model " + string(k) + ", pricer " + string(ip) + ")");
            end
        end
    end
end

suite_report("cms");
mprintf("RESULT-END\n");
