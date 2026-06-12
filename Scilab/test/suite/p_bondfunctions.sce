// Port of QuantLib-SWIG Python/test/test_bondfunctions.py to the Scilab OO binding.
// One upstream fixture (BondFunctionsTest): the same 10Y 5% semiannual FixedRateBond as
// test_bonds (UnitedStates GovernmentBond / ActualActual(Bond), priced on a flat 5%
// Compounded/Semiannual FlatForward), exercising the BondFunctions::* statics.
//
// Conventions (Python ql.X -> Scilab):
//   ql.BondFunctions.m(bond, ...)  -> free fn BondFunctions_m(bond, ...)
//   Each static takes the bond as a `const Bond&` (valobj), recovered by the OO backend
//   via dynamic_cast through the stored Observable root.
//   Overloads taking a discount curve accept the FlatForward object directly (is-a
//   YieldTermStructure); overloads taking an InterestRate accept a new_InterestRate(...);
//   the raw (rate, dayCounter, compounding, frequency) overloads take the plain double.
//   Date returns are compared by serialNumber().
//
// NOTE on naming: upstream `BondFunctions.bondYield(...)` is bound here as
//   BondFunctions_yield(bond, BondPrice, dayCounter, compounding, frequency) -- SWIG
//   renames the C++ `BondFunctions::bondYield` overload group to `yield` (same as the
//   instance Bond::yield).  Same expected value (0.03582431).
//
// All expected values are carried verbatim from test_bondfunctions.py.

exec(get_absolute_file_path("p_bondfunctions.sce") + "assert.sce", -1);
exec(get_absolute_file_path("p_bondfunctions.sce") + "../../out/loader.sce", -1);
suite_reset();

mprintf("RESULT-BEGIN\n");

Semiannual = Frequency_Semiannual;
Annual     = Frequency_Annual;
Following  = BusinessDayConvention_Following;
Unadjusted = BusinessDayConvention_Unadjusted;
Compounded = Compounding_Compounded;
Days       = TimeUnit_Days;
Clean      = BondPrice_Clean;

eval_date = new_Date(2, 1, 2010);
Settings_instance().setEvaluationDate(eval_date);
settlement_days = 3;
face_amount = 100.0;
redemption  = 100.0;
issue_date    = new_Date(2, 1, 2008);
maturity_date = new_Date(2, 1, 2018);
calendar    = new_UnitedStates(UnitedStates_GovernmentBond);
settlement_date = calendar.advance(eval_date, settlement_days, Days);
day_counter = new_ActualActual(ActualActual_Bond);
sched = new_Schedule(issue_date, maturity_date, new_Period(Semiannual), calendar, ..
                     Unadjusted, Unadjusted, DateGeneration_Backward, 0);
coupons = [0.05];

bond = new_FixedRateBond(settlement_days, face_amount, sched, coupons, day_counter, ..
                         Following, redemption, issue_date);
flat_forward = new_FlatForward(issue_date, 0.05, day_counter, Compounded, Semiannual);
ts_handle = new_RelinkableYieldTermStructureHandle(flat_forward);
bond.setPricingEngine(new_DiscountingBondEngine(ts_handle));

// --- testStartDate / testMaturityDate ---
assert_eq(BondFunctions_startDate(bond).serialNumber(), issue_date.serialNumber(), ..
          "BondFunctions.startDate == issue");
assert_eq(BondFunctions_maturityDate(bond).serialNumber(), maturity_date.serialNumber(), ..
          "BondFunctions.maturityDate == maturity");

// --- testIsTradable ---
assert_true(BondFunctions_isTradable(bond, new_Date(1, 6, 2010)), ..
            "isTradable @ 2010-06-01");
assert_false(BondFunctions_isTradable(bond, new_Date(1, 1, 2028)), ..
             "not isTradable @ 2028-01-01");

// --- testPreviousCashFlowDate / testNextCashFlowDate ---
assert_eq(BondFunctions_previousCashFlowDate(bond, new_Date(1, 6, 2010)).serialNumber(), ..
          new_Date(4, 1, 2010).serialNumber(), "previousCashFlowDate");
assert_eq(BondFunctions_nextCashFlowDate(bond, new_Date(1, 6, 2010)).serialNumber(), ..
          new_Date(2, 7, 2010).serialNumber(), "nextCashFlowDate");

// --- testPreviousCashFlowAmount / testNextCashFlowAmount ---
assert_close(BondFunctions_previousCashFlowAmount(bond, new_Date(1, 6, 2010)), 2.5, ..
             1.0e-4, "previousCashFlowAmount == 2.5");
assert_close(BondFunctions_nextCashFlowAmount(bond, new_Date(1, 6, 2010)), 2.5, ..
             1.0e-4, "nextCashFlowAmount == 2.5");

// --- testPreviousCouponRate / testNextCouponRate ---
assert_close(BondFunctions_previousCouponRate(bond), 0.05, 1.0e-12, "previousCouponRate");
assert_close(BondFunctions_nextCouponRate(bond), 0.05, 1.0e-12, "nextCouponRate");

// --- testAccrualStartDate / testAccrualEndDate ---
assert_eq(BondFunctions_accrualStartDate(bond, new_Date(1, 6, 2010)).serialNumber(), ..
          new_Date(2, 1, 2010).serialNumber(), "accrualStartDate");
assert_eq(BondFunctions_accrualEndDate(bond, new_Date(1, 6, 2010)).serialNumber(), ..
          new_Date(2, 7, 2010).serialNumber(), "accrualEndDate");

// --- testAccrualPeriod / testAccrualDays ---
assert_close(BondFunctions_accrualPeriod(bond, new_Date(1, 6, 2010)), 0.5, 1.0e-12, ..
             "accrualPeriod == 0.5");
assert_eq(BondFunctions_accrualDays(bond, new_Date(1, 10, 2010)), 184, "accrualDays == 184");

// --- testAccruedPeriod / testAccruedDays / testAccruedAmount ---
assert_close(BondFunctions_accruedPeriod(bond, new_Date(1, 6, 2010)), 0.41436464, ..
             1.0e-8, "accruedPeriod == 0.41436464");
assert_eq(BondFunctions_accruedDays(bond, new_Date(1, 6, 2010)), 150, "accruedDays == 150");
assert_close(BondFunctions_accruedAmount(bond, new_Date(1, 6, 2010)), 2.0718232, ..
             1.0e-7, "accruedAmount == 2.0718232");

// --- testBps --- (YieldTermStructure / InterestRate / raw-rate overloads)
assert_close(BondFunctions_bps(bond, flat_forward), 0.06527501, 1.0e-8, "bps(ts)");
ir3 = new_InterestRate(0.03, day_counter, Compounded, Annual);
assert_close(BondFunctions_bps(bond, ir3), 0.07071951, 1.0e-8, "bps(InterestRate 3%)");
assert_close(BondFunctions_bps(bond, 0.03, day_counter, Compounded, Annual), 0.07071951, ..
             1.0e-8, "bps(rate 3%)");

// --- testCleanPrice --- (YieldTermStructure / InterestRate / raw-rate overloads)
assert_close(BondFunctions_cleanPrice(bond, flat_forward), 99.9448, 1.0e-4, "cleanPrice(ts)");
assert_close(BondFunctions_cleanPrice(bond, ir3), 114.2806, 1.0e-4, "cleanPrice(InterestRate 3%)");
assert_close(BondFunctions_cleanPrice(bond, 0.03, day_counter, Compounded, Annual), ..
             114.2806, 1.0e-4, "cleanPrice(rate 3%)");

// --- testAtmRate --- atmRate(bond, ts, settlement, BondPrice(cleanPrice, Clean))
atm = BondFunctions_atmRate(bond, flat_forward, settlement_date, ..
                            new_BondPrice(99.94475138121548, Clean));
assert_close(atm, 0.05, 1.0e-4, "atmRate == 0.05");

// --- testBondYield --- bound as BondFunctions_yield(bond, BondPrice(110,Clean), dc, comp, freq)
by = BondFunctions_yield(bond, new_BondPrice(110, Clean), day_counter, Compounded, Annual);
assert_close(by, 0.03582431, 1.0e-8, "bondYield (==yield) == 0.03582431");

// --- testDuration --- (InterestRate / raw-rate; modified duration is the default)
assert_close(BondFunctions_duration(bond, ir3), 6.5835, 1.0e-4, "duration(InterestRate 3%)");
assert_close(BondFunctions_duration(bond, 0.03, day_counter, Compounded, Annual), ..
             6.5835, 1.0e-4, "duration(rate 3%)");

// --- testConvexity ---
assert_close(BondFunctions_convexity(bond, ir3), 54.3498, 1.0e-4, "convexity(InterestRate 3%)");
assert_close(BondFunctions_convexity(bond, 0.03, day_counter, Compounded, Annual), ..
             54.3498, 1.0e-4, "convexity(rate 3%)");

// --- testBasisPointValue --- (raw-rate w/ settlement ; InterestRate w/ settlement)
assert_close(BondFunctions_basisPointValue(bond, 0.03, day_counter, Compounded, Annual, ..
             settlement_date), -0.07527271, 1.0e-8, "basisPointValue(rate 3%)");
assert_close(BondFunctions_basisPointValue(bond, ir3, settlement_date), -0.07527271, ..
             1.0e-8, "basisPointValue(InterestRate 3%)");

// --- testYieldValueBasisPoint --- (InterestRate w/ date ; raw-rate w/ date)
assert_close(BondFunctions_yieldValueBasisPoint(bond, ir3, new_Date(1, 9, 2010)), ..
             -1.44145e-05, 1.0e-10, "yieldValueBasisPoint(InterestRate 3%)");
assert_close(BondFunctions_yieldValueBasisPoint(bond, 0.03, day_counter, Compounded, ..
             Annual, new_Date(1, 9, 2010)), -1.44145e-05, 1.0e-10, ..
             "yieldValueBasisPoint(rate 3%)");

// --- testZSpread --- zSpread(bond, BondPrice(87.5,Clean), ts, dc, comp, freq)
zs = BondFunctions_zSpread(bond, new_BondPrice(87.5, Clean), flat_forward, ..
                           day_counter, Compounded, Annual);
assert_close(zs, 0.02125053, 1.0e-8, "zSpread == 0.02125053");

suite_report("bondfunctions");
mprintf("RESULT-END\n");
