// Port of QuantLib-SWIG Python/test/test_bonds.py to the Scilab OO binding.
// Upstream fixtures:
//   FixedRateBondTest          -- a 10Y 5% semiannual FixedRateBond on UnitedStates
//                                 GovernmentBond / ActualActual(Bond), priced on a flat
//                                 5% (Compounded/Semiannual) FlatForward curve.
//   FixedRateBondKwargsTest    -- same bond built via the (settlementDays, faceAmount,
//                                 schedule, coupons, dayCounter, ...) ctor (the binding
//                                 is positional, not kwargs); inspector round-trip.
//   AmortizingFixedRateBondTest-- Brazilian amortizing bond: FixedRateLeg over 60 stepping
//                                 monthly notionals -> Bond(0, cal, issueDate, coupons);
//                                 bond.cashflows() interleaves coupon + amortization (120).
//
// Conventions (Python ql.X -> Scilab):
//   ql.Foo(a)            -> new_Foo(a)            methods obj.m(a)
//   statics Cls_m(...)   free fns f(...)          enums class-prefixed (from loader.sce)
//   bond.cashflows()/.redemptions() use the FREE-FUNCTION form Bond_cashflows(bond) /
//     Bond_redemptions(bond) (each returns a Scilab list of CashFlow): the OO method-call
//     path cannot hand back a list (`oo: extract NYI`); the free-fn gateway can.
//   A C++ DayCounter/CashFlow return is an object; equality is reproduced by comparing
//     .name() (day counters) or serialNumber()/amount() (cashflows), not object identity.
//
// All expected values are carried verbatim from test_bonds.py.
//
// SKIPS (noted inline):
//   * testSettlementValue is commented-out upstream too (kept skipped).
//   * dirtyPrice clean-price-at-issue subcases: the binding's instance cleanPrice/dirtyPrice
//     5-arg overload is exercised in full (no skip).

exec(get_absolute_file_path("p_bonds.sce") + "assert.sce", -1);
exec(get_absolute_file_path("p_bonds.sce") + "../../out/loader.sce", -1);
suite_reset();

mprintf("RESULT-BEGIN\n");

// enum aliases (from the generated loader constants)
Semiannual = Frequency_Semiannual;
Annual     = Frequency_Annual;
Monthly    = Frequency_Monthly;
Following  = BusinessDayConvention_Following;
Unadjusted = BusinessDayConvention_Unadjusted;
Compounded = Compounding_Compounded;
Months     = TimeUnit_Months;

// ===================================================================== FixedRateBondTest
Settings_instance().setEvaluationDate(new_Date(2, 1, 2010));
settlement_days = 3;
face_amount = 100.0;
redemption  = 100.0;
issue_date    = new_Date(2, 1, 2008);
maturity_date = new_Date(2, 1, 2018);
calendar    = new_UnitedStates(UnitedStates_GovernmentBond);
day_counter = new_ActualActual(ActualActual_Bond);
sched = new_Schedule(issue_date, maturity_date, new_Period(Semiannual), calendar, ..
                     Unadjusted, Unadjusted, DateGeneration_Backward, 0);
coupons = [0.05];

bond = new_FixedRateBond(settlement_days, face_amount, sched, coupons, day_counter, ..
                         Following, redemption, issue_date);

// flat 5% Compounded/Semiannual curve anchored at issue_date (date-based FlatForward ctor)
flat_forward = new_FlatForward(issue_date, 0.05, day_counter, Compounded, Semiannual);
ts_handle = new_RelinkableYieldTermStructureHandle(flat_forward);
bond.setPricingEngine(new_DiscountingBondEngine(ts_handle));

// --- testFrequency ---
assert_eq(bond.frequency(), Semiannual, "FixedRateBond frequency == Semiannual");

// --- testDayCounter --- (object eq reproduced via .name())
assert_eq(bond.dayCounter().name(), day_counter.name(), "FixedRateBond dayCounter");

// --- testSimpleInspectors ---
assert_eq(bond.settlementDays(), settlement_days, "settlementDays == 3");
assert_close(bond.notional(), face_amount, 1.0e-12, "notional == 100");
assert_eq(bond.issueDate().serialNumber(), issue_date.serialNumber(), "issueDate");
assert_eq(bond.maturityDate().serialNumber(), maturity_date.serialNumber(), "maturityDate");

// --- testCashFlows --- (20 coupons of face*0.05/2=2.5, then redemption 100)
cfs = Bond_cashflows(bond);
assert_eq(size(cfs), 21, "cashflows count == 21 (20 coupons + redemption)");
ncpn_ok = %t;
for k = 1:20
    if abs(cfs(k).amount() - 2.5) > 1.0e-4 then ncpn_ok = %f; end
end
assert_true(ncpn_ok, "first 20 cashflows are coupons of 2.5");
assert_close(cfs(21).amount(), redemption, 1.0e-4, "last cashflow == redemption 100");

// --- testRedemption ---
red = bond.redemption();
assert_eq(red.date().serialNumber(), maturity_date.serialNumber(), "redemption().date == maturity");
assert_close(red.amount(), redemption, 1.0e-12, "redemption().amount == 100");

// --- testRedemptions ---
reds = Bond_redemptions(bond);
assert_eq(size(reds), 1, "redemptions count == 1");
assert_eq(reds(1).date().serialNumber(), maturity_date.serialNumber(), "redemptions[0].date");
assert_close(reds(1).amount(), redemption, 1.0e-12, "redemptions[0].amount == 100");

// --- testNotional / testNotionals --- (notionals() -> [100, 0])
assert_close(bond.notional(), 100.0, 1.0e-12, "notional() == 100");
nts = bond.notionals();
assert_close(nts(1), 100.0, 1.0e-12, "notionals()[0] == 100");
assert_close(nts(size(nts, "*")), 0.0, 1.0e-12, "notionals() last == 0");

// issue + 1 month via PLAIN Date arithmetic (Date.plus(Period)); matches the upstream
// `issue_date + ql.Period(1, ql.Months)` (NOT calendar.advance, which would roll the
// 2-Feb-2008 Saturday forward and change accrual days / dirty price).
issue_p1m = issue_date.plus(new_Period(1, Months));

// --- testNextCoupon / testPrevCoupon ---
assert_close(bond.nextCouponRate(issue_date), 0.05, 1.0e-12, "nextCouponRate(issue) == 0.05");
assert_close(bond.previousCouponRate(), 0.05, 1.0e-12, "previousCouponRate() == 0.05");

// --- testCleanPrice --- cleanPrice(rate, dc, comp, freq, settlement)
cp1 = bond.cleanPrice(0.05, day_counter, Compounded, Semiannual, issue_date);
assert_close(cp1, 99.9964, 1.0e-4, "cleanPrice 5% @ issue == 99.9964");
cp2 = bond.cleanPrice(0.05, day_counter, Compounded, Semiannual, ..
                      issue_p1m);
assert_close(cp2, 99.9921, 1.0e-4, "cleanPrice 5% @ issue+1M == 99.9921");
cp3 = bond.cleanPrice(0.06, day_counter, Compounded, Semiannual, ..
                      issue_p1m);
assert_close(cp3, 92.5985, 1.0e-4, "cleanPrice 6% @ issue+1M == 92.5985");

// --- testDirtyPrice --- dirtyPrice(rate, dc, comp, freq, settlement)
dp1 = bond.dirtyPrice(0.05, day_counter, Compounded, Semiannual, issue_date);
assert_close(dp1, 99.9964, 1.0e-4, "dirtyPrice 5% @ issue == 99.9964");
dp2 = bond.dirtyPrice(0.05, day_counter, Compounded, Semiannual, ..
                      issue_p1m);
assert_close(dp2, 100.4179, 1.0e-4, "dirtyPrice 5% @ issue+1M == 100.4179");
dp3 = bond.dirtyPrice(0.06, day_counter, Compounded, Semiannual, ..
                      issue_p1m);
assert_close(dp3, 93.0244, 1.0e-4, "dirtyPrice 6% @ issue+1M == 93.0244");

// --- testCleanPriceFromZSpread --- free fn cleanPriceFromZSpread(bond, ts, spread, dc, comp, freq, settlement)
czs = cleanPriceFromZSpread(bond, flat_forward, 0.01, day_counter, Compounded, Semiannual, ..
                            issue_p1m);
assert_close(czs, 92.5926, 1.0e-4, "cleanPriceFromZSpread == 92.5926");

// =============================================================== FixedRateBondKwargsTest
// The binding is positional (no kwargs); build the same bond via the full positional ctor.
bond_k = new_FixedRateBond(settlement_days, face_amount, sched, coupons, day_counter, ..
                           Following, redemption, issue_date);
assert_eq(bond_k.dayCounter().name(), day_counter.name(), "kwargs: dayCounter");
assert_eq(bond_k.settlementDays(), settlement_days, "kwargs: settlementDays");
assert_eq(bond_k.issueDate().serialNumber(), issue_date.serialNumber(), "kwargs: issueDate");
assert_eq(bond_k.maturityDate().serialNumber(), maturity_date.serialNumber(), "kwargs: maturityDate");
assert_eq(bond_k.redemption().date().serialNumber(), maturity_date.serialNumber(), "kwargs: redemption date");
assert_close(bond_k.redemption().amount(), redemption, 1.0e-12, "kwargs: redemption amount");
assert_close(bond_k.notional(issue_date), 100.0, 1.0e-12, "kwargs: notional(issue) == 100");
ntk = bond_k.notionals();
assert_close(ntk(1), 100.0, 1.0e-12, "kwargs: notionals()[0] == 100");
assert_close(ntk(size(ntk, "*")), 0.0, 1.0e-12, "kwargs: notionals() last == 0");

// =========================================================== AmortizingFixedRateBondTest
// Brazilian amortizing fixed-rate bond (see AmortizingBondTest::testBrazilianAmortizing-
// FixedRateBond in the C++ suite).  FixedRateLeg over 60 stepping monthly notionals; the
// Bond(settlementDays, calendar, issueDate, coupons) ctor inserts the amortization
// redemptions, so cashflows() interleaves coupon (2k) and amortization (2k+1): 120 total.
nominals = [1000, 983.33300000, 966.66648898, 950.00019204, ..
            933.33338867, 916.66685434, 900.00001759, 883.33291726, ..
            866.66619177, 849.99933423, 833.33254728, 816.66589633, ..
            799.99937871, 783.33299165, 766.66601558, 749.99946306, ..
            733.33297499, 716.66651646, 699.99971995, 683.33272661, ..
            666.66624140, 649.99958536, 633.33294599, 616.66615618, ..
            599.99951997, 583.33273330, 566.66633377, 549.99954356, ..
            533.33290739, 516.66625403, 499.99963400, 483.33314619, ..
            466.66636930, 449.99984658, 433.33320226, 416.66634063, ..
            399.99968700, 383.33290004, 366.66635221, 349.99953317, ..
            333.33290539, 316.66626012, 299.99948151, 283.33271031, ..
            266.66594695, 249.99932526, 233.33262024, 216.66590450, ..
            199.99931312, 183.33277035, 166.66617153, 149.99955437, ..
            133.33295388, 116.66633464,  99.99973207,  83.33307672, ..
             66.66646137,  49.99984602,  33.33324734,  16.66662367];

expected_amortizations = [16.66700000, 16.66651102, 16.66629694, 16.66680337, ..
            16.66653432, 16.66683675, 16.66710033, 16.66672548, ..
            16.66685753, 16.66678695, 16.66665095, 16.66651761, ..
            16.66638706, 16.66697606, 16.66655251, 16.66648807, ..
            16.66645852, 16.66679651, 16.66699333, 16.66648520, ..
            16.66665604, 16.66663937, 16.66678981, 16.66663620, ..
            16.66678667, 16.66639952, 16.66679021, 16.66663617, ..
            16.66665336, 16.66662002, 16.66648780, 16.66677688, ..
            16.66652271, 16.66664432, 16.66686163, 16.66665363, ..
            16.66678696, 16.66654783, 16.66681904, 16.66662777, ..
            16.66664527, 16.66677860, 16.66677119, 16.66676335, ..
            16.66662168, 16.66670502, 16.66671573, 16.66659137, ..
            16.66654276, 16.66659882, 16.66661715, 16.66660049, ..
            16.66661924, 16.66660257, 16.66665534, 16.66661534, ..
            16.66661534, 16.66659867, 16.66662367, 16.66662367];

expected_coupons = [5.97950399, 4.85474255, 5.27619136, 5.18522454, ..
            5.33753111, 5.24221882, 4.91231709, 4.59116258, ..
            4.73037674, 4.63940686, 4.54843737, 3.81920094, ..
            4.78359948, 3.86733691, 4.38439657, 4.09359456, ..
            4.00262671, 4.28531030, 3.82068947, 3.55165259, ..
            3.46502778, 3.71720657, 3.62189368, 2.88388676, ..
            3.58769952, 2.72800044, 3.38838360, 3.00196900, ..
            2.91100034, 3.08940793, 2.59877059, 2.63809514, ..
            2.42551945, 2.45615766, 2.59111761, 1.94857222, ..
            2.28751141, 1.79268582, 2.19248291, 1.81913832, ..
            1.90625855, 1.89350716, 1.48110584, 1.62031828, ..
            1.38600825, 1.23425366, 1.39521333, 1.06968563, ..
            1.03950542, 1.00065409, 0.90968563, 0.81871706, ..
            0.79726493, 0.63678002, 0.57187676, 0.49829046, ..
            0.31177086, 0.27290565, 0.19062560, 0.08662552];

am_issue    = new_Date(2, 3, 2020);
am_maturity = new_Date(2, 3, 2025);
am_sched = new_Schedule(am_issue, am_maturity, new_Period(Monthly), ..
                        new_Brazil(Brazil_Settlement), Unadjusted, Unadjusted, ..
                        DateGeneration_Backward, 0);
b252 = new_Business252(new_Brazil());
emptyP = new_Period();
brl = new_Brazil();
// FixedRateLeg(schedule, dayCount, nominals, couponRates, paymentAdjustment,
//   firstPeriodDayCount, exCouponPeriod, exCouponCalendar, exCouponConvention,
//   exCouponEndOfMonth, paymentCalendar, paymentLag, compounding, compoundingFrequency)
//   -- positional reach to the (compounding, compoundingFrequency) tail; the ex-coupon
//   block is inert because exCouponPeriod is an empty Period().
am_coupons = FixedRateLeg(am_sched, b252, nominals, [0.0675], Following, b252, emptyP, ..
                          brl, Unadjusted, 0, brl, 0, Compounded, Annual);
am_bond = new_Bond(0, am_sched.calendar(), am_issue, am_coupons);
am_cfs = Bond_cashflows(am_bond);

assert_eq(size(am_cfs), 2 * size(nominals, "*"), "amortizing cashflows == 2*60 == 120");
am_ok = %t;
for k = 1:size(nominals, "*")
    cpn = am_cfs(2*k - 1).amount();      // coupon at index 2k (0-based) -> 2k-1 (1-based)
    amo = am_cfs(2*k).amount();          // amortization at 2k+1 (0-based) -> 2k (1-based)
    if abs(cpn - expected_coupons(k))       > 1.0e-5 then am_ok = %f; end
    if abs(amo - expected_amortizations(k)) > 1.0e-5 then am_ok = %f; end
end
assert_true(am_ok, "amortizing coupons + amortizations match upstream (60 periods)");

suite_report("bonds");
mprintf("RESULT-END\n");
