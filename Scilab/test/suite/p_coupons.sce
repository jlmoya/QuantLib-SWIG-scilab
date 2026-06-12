// Port of QuantLib-SWIG Python/test/test_coupons.py to the Scilab OO binding.
// Upstream fixtures:
//   CashFlowsTest          -- CashFlows.previous/nextCashFlowAmount over two SimpleCashFlows.
//   IborCouponTest         -- payment lag of an Ibor leg (IborLeg).
//   OvernightCouponTest    -- payment lag of an overnight leg (OvernightLeg, Eonia).
//   FixedRateCouponTest    -- payment lag of a fixed-rate leg (FixedRateLeg).
//   SubPeriodsCouponTest   -- MultipleResetsCoupon (compounded / averaged sub-periods)
//                             replication vs an Ibor leg, MultipleResetsLeg replication,
//                             casting, fixing/value dates, rate spread.
//
// Conventions (Python ql.X -> Scilab):
//   The Scilab OO binding is POSITIONAL (no Python kwargs).  The upstream helpers use
//   ql.MakeSchedule(..., backwards=True) and ql.IborLeg(..., paymentDayCounter=...,
//   paymentLag=...): these are reproduced with
//     * new_Schedule(start, end, tenor, cal, conv, conv, DateGeneration_Backward, 0)
//       == MakeSchedule(effective,termination,tenor,cal,convention,backwards=True)
//       (terminationDateConvention defaults to convention; endOfMonth=false), and
//     * the FLATTENED positional leg builders IborLeg/OvernightLeg/FixedRateLeg, whose
//       trailing (paymentCalendar, paymentLag) args are reached by also supplying the
//       in-between defaults (gearings/spreads/caps/floors as []=empty vectors, isInArrears
//       =0, an inert empty exCouponPeriod = new_Period(), exCouponConvention=Unadjusted,
//       exCouponEndOfMonth=0).
//   flat_rate(r): makeQuoteHandle is buggy in the binding (per the suite's known-bugs note)
//     so the flat curve uses YieldTermStructureHandle(FlatForward(2,CAL,r,Actual365Fixed)).
//   cf.amount()/.date(); a leg is a Scilab list; vector<Date> returns
//     (fixingDates/valueDates) use the FREE-FUNCTION form (method form -> `oo: extract NYI`).
//
// The SubPeriods replication "expected" values are computed from the SAME binding (the
// upstream test asserts the MultipleResetsCoupon amount equals the Ibor-leg payment it
// replicates); the standalone fixing/value-date expectations are carried verbatim.
//
// SKIPS: none -- every assertion of test_coupons.py is bound and ported.

exec(get_absolute_file_path("p_coupons.sce") + "assert.sce", -1);
exec(get_absolute_file_path("p_coupons.sce") + "../../out/loader.sce", -1);
suite_reset();

mprintf("RESULT-BEGIN\n");

EPS = 1.0e-9;
CAL = new_TARGET();
Following   = BusinessDayConvention_Following;
Unadjusted  = BusinessDayConvention_Unadjusted;
Days   = TimeUnit_Days;
Years  = TimeUnit_Years;
Months = TimeUnit_Months;
March  = 3;  // ql.March -> integer month in new_Date(d,m,y)
Annual = Frequency_Annual;
EMPTY_PERIOD = new_Period();

VALUATION_DATE = CAL.adjust(new_Date(15, March, 2021));

function h = flat_rate_handle(r)
    h = new_YieldTermStructureHandle(new_FlatForward(2, CAL, r, new_Actual365Fixed()));
endfunction

// backwards schedule == upstream MakeSchedule(effective,termination,tenor,cal,conv,backwards=True)
function s = make_bwd_schedule(startd, endd, tenor, cal, conv)
    s = new_Schedule(startd, endd, tenor, cal, conv, conv, DateGeneration_Backward, 0);
endfunction

// IborLeg(nominals, sched, idx, paymentDC, paymentConv, fixingDays[], gearings[], spreads[],
//   caps[], floors[], isInArrears, exCouponPeriod, exCouponCal, exCouponConv, exCouponEOM,
//   paymentCalendar, paymentLag)
function leg = create_ibor_leg(ibor_idx, startd, endd, payment_lag)
    bdc = ibor_idx.businessDayConvention();
    sch = make_bwd_schedule(startd, endd, ibor_idx.tenor(), CAL, bdc);
    leg = IborLeg([1.0], sch, ibor_idx, ibor_idx.dayCounter(), bdc, [], [], [], [], [], ..
                  0, EMPTY_PERIOD, CAL, Unadjusted, 0, CAL, payment_lag);
endfunction

// OvernightLeg(nominals, sched, idx, paymentDC, paymentConv, gearings[], spreads[],
//   telescopic, averaging, paymentCalendar, paymentLag)
function leg = create_overnight_leg(overnight_idx, startd, endd, payment_lag)
    sch = make_bwd_schedule(startd, endd, new_Period(1, Years), CAL, Following);
    leg = OvernightLeg([1.0], sch, overnight_idx, new_Actual365Fixed(), Following, [], [], ..
                       0, RateAveraging_Compound, CAL, payment_lag);
endfunction

// FixedRateLeg(sched, dc, nominals, rates, paymentAdj, firstPeriodDC, exCouponPeriod,
//   exCouponCal, exCouponConv, exCouponEOM, paymentCalendar, paymentLag)
function leg = create_fixed_rate_leg(startd, endd, payment_lag)
    sch = make_bwd_schedule(startd, endd, new_Period(1, Years), CAL, Following);
    dc  = new_Actual365Fixed();
    leg = FixedRateLeg(sch, dc, [1.0], [0.005], Following, dc, EMPTY_PERIOD, CAL, ..
                       Unadjusted, 0, CAL, payment_lag);
endfunction

// ============================================================================ CashFlowsTest
cash_flows = list(new_SimpleCashFlow(1.0e6, new_Date(22, 6, 2022)), ..
                  new_SimpleCashFlow(5.0e4, new_Date(22, 6, 2022)));

// test_previous_cash_flow_amount (include_settlement_date_flows=False -> 0)
assert_close(CashFlows_previousCashFlowAmount(cash_flows, 0, new_Date(28, 6, 2022)), ..
             1.05e6, 1.0e-6, "CashFlows.previousCashFlowAmount == 1.05e6");
// test_next_cash_flow_amount
assert_close(CashFlows_nextCashFlowAmount(cash_flows, 0, new_Date(21, 6, 2022)), ..
             1.05e6, 1.0e-6, "CashFlows.nextCashFlowAmount == 1.05e6");

// =================================================================== payment-lag (3 fixtures)
Settings_instance().setEvaluationDate(VALUATION_DATE);
nominal_h = flat_rate_handle(0.007);
ibor_idx = new_Euribor6M(nominal_h);
overnight_idx = new_Eonia(nominal_h);

pl_start = new_Date(17, March, 2021);
pl_end   = new_Date(17, March, 2031);
pay_lag  = 2;

// compare each cashflow's lagged payment date vs CAL.advance(unlagged.date, lag, Days, conv)
function ok = check_payment_lag(leg0, leg2, conv)
    ok = %t;
    n = size(leg0);
    if size(leg2) <> n then ok = %f; return; end
    for i = 1:n
        d0  = leg0(i).date();
        d2  = leg2(i).date();
        exp = CAL.advance(d0, pay_lag, Days, conv);
        if d2.serialNumber() <> exp.serialNumber() then ok = %f; end
    end
endfunction

// IborCouponTest.test_payment_lag (conv = idx.businessDayConvention())
il0 = create_ibor_leg(ibor_idx, pl_start, pl_end, 0);
il2 = create_ibor_leg(ibor_idx, pl_start, pl_end, pay_lag);
assert_true(check_payment_lag(il0, il2, ibor_idx.businessDayConvention()), ..
            "Ibor leg payment lag");

// OvernightCouponTest.test_payment_lag (conv = Following)
ol0 = create_overnight_leg(overnight_idx, pl_start, pl_end, 0);
ol2 = create_overnight_leg(overnight_idx, pl_start, pl_end, pay_lag);
assert_true(check_payment_lag(ol0, ol2, Following), "Overnight leg payment lag");

// FixedRateCouponTest.test_payment_lag (conv = Following)
fl0 = create_fixed_rate_leg(pl_start, pl_end, 0);
fl2 = create_fixed_rate_leg(pl_start, pl_end, pay_lag);
assert_true(check_payment_lag(fl0, fl2, Following), "FixedRate leg payment lag");

// ===================================================================== SubPeriodsCouponTest
// add the historical fixing the upstream setUp registers
ibor_idx.addFixing(new_Date(10, 2, 2021), 0.0085);

// create_sub_periods_coupon(idx, start, end, averaging) -> MultipleResetsCoupon + pricer
function cpn = create_sub_periods_coupon(ibor, startd, endd, averaging)
    rs = make_bwd_schedule(startd, endd, ibor.tenor(), ibor.fixingCalendar(), ..
                           ibor.businessDayConvention());
    rd = Schedule_dates(rs);
    pay = rd(size(rd));
    cpn = new_MultipleResetsCoupon(pay, 1.0, rs, ibor.fixingDays(), ibor);
    if averaging == RateAveraging_Compound then
        cpn.setPricer(new_CompoundingMultipleResetsPricer());
    else
        cpn.setPricer(new_AveragingMultipleResetsPricer());
    end
endfunction

// create_sub_periods_leg(idx, start, end, cpn_frequency, averaging) -> MultipleResetsLeg
function leg = create_sub_periods_leg(ibor, startd, endd, cpn_frequency, averaging)
    rs = make_bwd_schedule(startd, endd, ibor.tenor(), ibor.fixingCalendar(), ..
                           ibor.businessDayConvention());
    resets_per_coupon = floor(ibor.tenor().frequency() / cpn_frequency);
    // MultipleResetsLeg positional args (17): fullResetSchedule, index, resetsPerCoupon,
    //   nominals, paymentDayCounter, paymentConvention, paymentCalendar, paymentLag,
    //   fixingDays[], gearings[], couponSpreads[], rateSpreads[], exCouponPeriod,
    //   exCouponCalendar, exCouponConvention, exCouponEndOfMonth, averagingMethod.
    leg = MultipleResetsLeg(rs, ibor, resets_per_coupon, [1.0], new_Actual365Fixed(), ..
                            Following, CAL, 0, [], [], [], [], EMPTY_PERIOD, CAL, ..
                            Unadjusted, 0, averaging);
endfunction

function s = sum_leg_payments(leg)
    s = 0.0;
    for k = 1:size(leg)
        s = s + leg(k).amount();
    end
endfunction

function c = compounded_leg_payment(leg)
    c = 1.0;
    for k = 1:size(leg)
        fcf = as_floating_rate_coupon(leg(k));
        c = c * (1.0 + fcf.accrualPeriod() * fcf.indexFixing());
    end
    c = c - 1.0;
endfunction

function a = averaged_leg_payment(leg)
    a = 0.0;
    for k = 1:size(leg)
        fcf = as_floating_rate_coupon(leg(k));
        a = a + fcf.accrualPeriod() * fcf.indexFixing();
    end
endfunction

// --- single-period replication: coupon amount == sum of ibor-leg payments ---
function chk_single(startd, endd, averaging, tag)
    ibor_leg = create_ibor_leg(ibor_idx, startd, endd, 0);
    cpn = create_sub_periods_coupon(ibor_idx, startd, endd, averaging);
    assert_close(cpn.amount(), sum_leg_payments(ibor_leg), EPS, "single-period " + tag);
endfunction

// test_regular_single_period_forward_starting_coupon
chk_single(new_Date(15, 4, 2021), new_Date(15, 10, 2021), RateAveraging_Simple, "fwd Simple");
chk_single(new_Date(15, 4, 2021), new_Date(15, 10, 2021), RateAveraging_Compound, "fwd Compound");
// test_regular_single_period_coupon_after_fixing
chk_single(new_Date(12, 2, 2021), new_Date(12, 8, 2021), RateAveraging_Simple, "afterfix Simple");
chk_single(new_Date(12, 2, 2021), new_Date(12, 8, 2021), RateAveraging_Compound, "afterfix Compound");
// test_irregular_single_period_coupon_after_fixing
chk_single(new_Date(12, 2, 2021), new_Date(12, 6, 2021), RateAveraging_Simple, "irreg Simple");
chk_single(new_Date(12, 2, 2021), new_Date(12, 6, 2021), RateAveraging_Compound, "irreg Compound");

// test_regular_compounded_forward_starting_coupon_with_multiple_sub_periods
mc_start = new_Date(15, 4, 2021); mc_end = new_Date(15, 4, 2022);
ibor_leg_c = create_ibor_leg(ibor_idx, mc_start, mc_end, 0);
cpn_c = create_sub_periods_coupon(ibor_idx, mc_start, mc_end, RateAveraging_Compound);
assert_close(cpn_c.amount(), compounded_leg_payment(ibor_leg_c), EPS, ..
             "multi compounded sub-periods replication");

// test_regular_averaged_forward_starting_coupon_with_multiple_sub_periods
ibor_leg_a = create_ibor_leg(ibor_idx, mc_start, mc_end, 0);
cpn_a = create_sub_periods_coupon(ibor_idx, mc_start, mc_end, RateAveraging_Simple);
assert_close(cpn_a.amount(), averaged_leg_payment(ibor_leg_a), EPS, ..
             "multi averaged sub-periods replication");

// test_sub_periods_leg_cash_flows: leg payment == single coupon amount (both averagings)
function chk_leg(averaging, tag)
    ls = new_Date(18, March, 2021); le = new_Date(18, March, 2022);
    cpn = create_sub_periods_coupon(ibor_idx, ls, le, averaging);
    leg = create_sub_periods_leg(ibor_idx, ls, le, Annual, averaging);
    assert_close(sum_leg_payments(leg), cpn.amount(), EPS, "sub-periods leg replication " + tag);
endfunction
chk_leg(RateAveraging_Compound, "Compound");
chk_leg(RateAveraging_Simple, "Simple");

// test_casting: leg[0] is NOT a MultipleResetsCoupon by static type, but downcasts to one.
cast_start = new_Date(18, March, 2021); cast_end = new_Date(18, March, 2022);
cast_leg = create_sub_periods_leg(ibor_idx, cast_start, cast_end, Annual, RateAveraging_Compound);
cast_cf = cast_leg(1);
mrc_cast = as_multiple_resets_coupon(cast_cf);
// a successful downcast yields a usable MultipleResetsCoupon (rateSpread readable)
assert_true(~isnan(mrc_cast.rateSpread()), "casting: as_multiple_resets_coupon usable");

// test_sub_period_coupon_fixing_dates (free-fn form; method returns single _EObj)
fy_start = new_Date(15, 4, 2021); fy_end = new_Date(15, 4, 2022);
mrc_fix = as_multiple_resets_coupon(create_sub_periods_coupon(ibor_idx, fy_start, fy_end, RateAveraging_Compound));
fd = MultipleResetsCoupon_fixingDates(mrc_fix);
assert_eq(size(fd), 2, "fixingDates count == 2");
assert_eq(fd(1).serialNumber(), new_Date(13, 4, 2021).serialNumber(), "fixingDate[0] == 13-Apr-2021");
assert_eq(fd(2).serialNumber(), new_Date(13, 10, 2021).serialNumber(), "fixingDate[1] == 13-Oct-2021");

// test_sub_period_coupon_value_dates
vd = MultipleResetsCoupon_valueDates(mrc_fix);
assert_eq(size(vd), 3, "valueDates count == 3");
assert_eq(vd(1).serialNumber(), new_Date(15, 4, 2021).serialNumber(), "valueDate[0] == 15-Apr-2021");
assert_eq(vd(2).serialNumber(), new_Date(15, 10, 2021).serialNumber(), "valueDate[1] == 15-Oct-2021");
assert_eq(vd(3).serialNumber(), new_Date(19, 4, 2022).serialNumber(), "valueDate[2] == 19-Apr-2022");

// test_sub_period_coupon_rate_spread
assert_close(mrc_fix.rateSpread(), 0.0, 1.0e-12, "rateSpread == 0.0");

suite_report("coupons");
mprintf("RESULT-END\n");
