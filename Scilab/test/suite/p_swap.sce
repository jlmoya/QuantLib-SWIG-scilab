// Port of QuantLib-SWIG Python/test/test_swap.py to the Scilab OO binding.
// Two upstream fixtures:
//   ZeroCouponSwapTest      -- a 30Y receiver ZeroCouponSwap on flat 0.7% Euribor6M.
//   EquityTotalReturnSwapTest -- an EquityTotalReturnSwap vs USDLibor3M / Sofr.
//
// Common: CAL=TARGET(); DCT=Actual365Fixed();
//   flat_rate(r) = FlatForward(2, CAL, makeQuoteHandle(r), Actual365Fixed())  [the upstream
//                  form: the Handle<Quote> overload of FlatForward(days,cal,X,dc).  An object
//                  arg now routes correctly to the Handle<Quote> overload, not the scalar
//                  Rate overload (bug #4b)].
//
// ZeroCouponSwap (valuation 2021-06-01 TARGET-adjusted; nominal_ts = flat 0.7%):
//   from fixed payment: ZeroCouponSwap(Receiver, 1e6, 3-Jun-2021, 3-Jun-2051, amount, idx, CAL)
//   from fixed rate:    ZeroCouponSwap(Receiver, 1e6, 3-Jun-2021, 3-Jun-2051, rate, DCT, idx, CAL)
//   engine = DiscountingSwapEngine(nominal_ts).
//   Tests: inspectors; par-NPV(==0) from fairFixedPayment / fairFixedRate; leg coupon types.
//
// EquityTotalReturnSwap (valuation 2023-01-27; interest = flat 3%, dividend = flat 0%):
//   build_trs(idx,start,end,margin): Schedule(start,end, idx.tenor(), idx.fixingCalendar(),
//     idx.businessDayConvention(), idx.businessDayConvention(), Backward, false), then
//     EquityTotalReturnSwap(Receiver, 1e6, schedule, equity_idx, idx, DCT, margin).
//   ibor = USDLibor(3M, interest); sofr = Sofr(interest).
//   Test ported: interestRateIndex().name() == "USDLibor3M Actual/360" / "SOFRON Actual/360".
//
// (Both upstream fixtures now port in full -- the spot-bearing 6-arg EquityIndex ctor that
// test_trs_npv needs to project the equity leg is generated, so the par-NPV-of-zero TRS
// assertions are exercised, no longer skipped.)

exec(get_absolute_file_path("p_swap.sce") + "assert.sce", -1);
exec(get_absolute_file_path("p_swap.sce") + "../../out/loader.sce", -1);
suite_reset();

mprintf("RESULT-BEGIN\n");

EPS = 1.0e-8;
CAL = new_TARGET();
DCT = new_Actual365Fixed();

function h = flat_rate_handle(r)
    // upstream form: FlatForward(days, cal, makeQuoteHandle(r), dc) -- the Handle<Quote>
    // overload (object arg routes correctly to it, not the scalar Rate overload; bug #4b).
    h = new_YieldTermStructureHandle(new_FlatForward(2, CAL, makeQuoteHandle(r), new_Actual365Fixed()));
endfunction

// ===================================================================== ZeroCouponSwapTest
valuation = CAL.adjust(new_Date(1, 6, 2021));
Settings_instance().setEvaluationDate(valuation);
nominal_ts = flat_rate_handle(0.007);
ibor = new_Euribor6M(nominal_ts);
zcs_engine = new_DiscountingSwapEngine(nominal_ts);

zcs_start = new_Date(3, 6, 2021);
zcs_end   = new_Date(3, 6, 2051);

function s = zcs_from_payment(amount)
    s = new_ZeroCouponSwap(Swap_Receiver, 1.0e6, zcs_start, zcs_end, amount, ibor, CAL);
endfunction
function s = zcs_from_rate(rate)
    s = new_ZeroCouponSwap(Swap_Receiver, 1.0e6, zcs_start, zcs_end, rate, DCT, ibor, CAL);
endfunction

// --- test_zero_coupon_swap_inspectors --------------------------------------------
swap = zcs_from_payment(1.5e6);
assert_eq(swap.type(), Swap_Receiver, "ZCS type == Receiver");
assert_eq(swap.startDate().serialNumber(), zcs_start.serialNumber(), "ZCS startDate");
assert_eq(swap.maturityDate().serialNumber(), zcs_end.serialNumber(), "ZCS maturityDate");
assert_close(swap.baseNominal(), 1.0e6, EPS, "ZCS baseNominal == 1e6");
assert_close(swap.fixedPayment(), 1.5e6, EPS, "ZCS fixedPayment == 1.5e6");

// --- test_npvs_of_par_zero_coupon_swap_with_fixed_payment ------------------------
swap.setPricingEngine(zcs_engine);
fair_payment = swap.fairFixedPayment();
par_swap = zcs_from_payment(fair_payment);
par_swap.setPricingEngine(zcs_engine);
assert_close(par_swap.NPV(), 0.0, EPS, "par ZCS (fair payment) NPV == 0");
assert_close(abs(par_swap.fixedLegNPV()), abs(par_swap.floatingLegNPV()), EPS, ..
             "par ZCS leg NPVs balance");

// --- test_npvs_of_par_zero_coupon_swap_with_fixed_rate ---------------------------
fair_rate = swap.fairFixedRate(DCT);
par_swap_r = zcs_from_rate(fair_rate);
par_swap_r.setPricingEngine(zcs_engine);
assert_close(par_swap_r.NPV(), 0.0, EPS, "par ZCS (fair rate) NPV == 0");

// --- test_zero_coupon_swap_legs --------------------------------------------------
// fixedLeg()/floatingLeg() are the free fns ZeroCouponSwap_fixedLeg/_floatingLeg (each
// returns a Scilab list of CashFlow).  The upstream isinstance(.,FixedRateCoupon)/
// (.,MultipleResetsCoupon) is reproduced by downcasting the first coupon with
// as_fixed_rate_coupon / as_multiple_resets_coupon and reading a coupon rate off the
// result (a wrong-type cast would not yield a usable coupon).
swap_legs = zcs_from_rate(0.01);
fxd_leg = ZeroCouponSwap_fixedLeg(swap_legs);
fxd_cf = as_fixed_rate_coupon(fxd_leg(1));
assert_true(~isnan(fxd_cf.rate()), "ZCS fixed leg[0] is a FixedRateCoupon (rate readable)");

flt_leg = ZeroCouponSwap_floatingLeg(swap_legs);
flt_cf = as_multiple_resets_coupon(flt_leg(1));
assert_true(~isnan(flt_cf.rate()), "ZCS floating leg[0] is a MultipleResetsCoupon (rate readable)");

// =============================================================== EquityTotalReturnSwapTest
etrs_val = new_Date(27, 1, 2023);
Settings_instance().setEvaluationDate(etrs_val);
interest_h = flat_rate_handle(0.03);
dividend_h = flat_rate_handle(0.0);

// 6-arg EquityIndex(name, cal, ccy, interest, dividend, spot) -- the full upstream ctor,
// now generated (bug #3).  The spot quote + dividend curve let the equity leg project, so
// test_trs_npv (par TRS NPV == 0) is exercised below.
equity_spot = makeQuoteHandle(8690.0);
equity_idx = new_EquityIndex("eq_idx", CAL, new_Currency(), interest_h, dividend_h, equity_spot);
equity_idx.clearFixings();
equity_idx.addFixing(new_Date(5, 1, 2023), 9010.0);

ibor3m = new_USDLibor(new_Period(3, TimeUnit_Months), interest_h);
sofr   = new_Sofr(interest_h);

// IR_FIXINGS (upstream): historical index fixings the par-NPV projection needs.
ir_fix_dates = [3 4 5 6 9 10 11 12 13 17 20 23 24 25 26];
ir_fix_vals  = [0.033 0.033 0.033 0.033 0.03 0.03 0.03 0.03 0.03 0.03 0.03 0.03 0.03 0.03 0.03];
ibor3m.clearFixings();
sofr.clearFixings();
for k = 1:size(ir_fix_dates, "*")
    fd = new_Date(ir_fix_dates(k), 1, 2023);
    ibor3m.addFixing(fd, ir_fix_vals(k));
    sofr.addFixing(fd, ir_fix_vals(k));
end

function trs = build_trs(idx, startd, endd, margin)
    sched = new_Schedule(startd, endd, idx.tenor(), idx.fixingCalendar(), ..
                idx.businessDayConvention(), idx.businessDayConvention(), ..
                DateGeneration_Backward, 0);
    trs = new_EquityTotalReturnSwap(Swap_Receiver, 1.0e6, sched, equity_idx, idx, DCT, margin);
endfunction

trs_start = new_Date(5, 1, 2023);
trs_end   = new_Date(5, 4, 2023);

// --- test_trs_interest_rate_index ------------------------------------------------
trs_ibor = build_trs(ibor3m, trs_start, trs_end, 0.025);
trs_sofr = build_trs(sofr,   trs_start, trs_end, 0.025);
assert_eq(trs_ibor.interestRateIndex().name(), "USDLibor3M Actual/360", ..
          "TRS IR index name (USDLibor3M)");
assert_eq(trs_sofr.interestRateIndex().name(), "SOFRON Actual/360", ..
          "TRS IR index name (SOFR)");

// --- test_trs_npv: a par TRS (margin == fairMargin) has NPV 0 --------------------
pricer = new_DiscountingSwapEngine(interest_h);
trs_ibor.setPricingEngine(pricer);
trs_sofr.setPricingEngine(pricer);
par_trs_ibor = build_trs(ibor3m, trs_start, trs_end, trs_ibor.fairMargin());
par_trs_ibor.setPricingEngine(pricer);
par_trs_sofr = build_trs(sofr, trs_start, trs_end, trs_sofr.fairMargin());
par_trs_sofr.setPricingEngine(pricer);
assert_close(par_trs_ibor.NPV(), 0.0, 1.0e-8, "par TRS NPV == 0 (USDLibor3M)");
assert_close(par_trs_sofr.NPV(), 0.0, 1.0e-8, "par TRS NPV == 0 (SOFR)");

suite_report("swap");
mprintf("RESULT-END\n");
