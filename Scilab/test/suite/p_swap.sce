// Port of QuantLib-SWIG Python/test/test_swap.py to the Scilab OO binding.
// Two upstream fixtures:
//   ZeroCouponSwapTest      -- a 30Y receiver ZeroCouponSwap on flat 0.7% Euribor6M.
//   EquityTotalReturnSwapTest -- an EquityTotalReturnSwap vs USDLibor3M / Sofr.
//
// Common: CAL=TARGET(); DCT=Actual365Fixed();
//   flat_rate(r) = FlatForward(2, CAL, r, Actual365Fixed())   [plain double rate: the
//                  FlatForward(days,cal,rate,dc) gateway takes a scalar; a flat curve is
//                  identical to the makeQuoteHandle form used upstream].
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
// Skips:
//   - EquityTotalReturnSwap NPV tests (test_trs_npv) are SKIPPED.  BINDING DEFECT (precise,
//     same as p_equityindex): the spot-bearing 6-arg EquityIndex(name,cal,ccy,interest,
//     dividend,spot) ctor is not generated (sci_new_EquityIndex stops at Rhs==5), so the
//     EquityIndex cannot be given the spot quote / dividend curve the equity-leg projection
//     (and hence fairMargin / par NPV) depends on.  We build the reachable 3-arg EquityIndex
//     only to construct the swap and read its interest-rate-index name (which is independent
//     of any equity projection).

exec(get_absolute_file_path("p_swap.sce") + "assert.sce", -1);
exec(get_absolute_file_path("p_swap.sce") + "../../out/loader.sce", -1);
suite_reset();

mprintf("RESULT-BEGIN\n");

EPS = 1.0e-8;
CAL = new_TARGET();
DCT = new_Actual365Fixed();

function h = flat_rate_handle(r)
    h = new_YieldTermStructureHandle(new_FlatForward(2, CAL, r, new_Actual365Fixed()));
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

// 3-arg EquityIndex(name, fixingCalendar, currency) -- the reachable ctor (no spot; see
// the skip note above).  Enough to construct the swap and read its IR-index name.
equity_idx = new_EquityIndex("eq_idx", CAL, new_Currency());

ibor3m = new_USDLibor(new_Period(3, TimeUnit_Months), interest_h);
sofr   = new_Sofr(interest_h);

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

// upstream: test_trs_npv (par TRS NPV == 0 vs USDLibor3M and Sofr) is SKIPPED -- the
// spot-bearing 6-arg EquityIndex ctor needed to project the equity leg is not generated.

suite_report("swap");
mprintf("RESULT-END\n");
