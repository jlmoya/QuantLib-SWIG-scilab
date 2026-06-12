// Port of QuantLib-SWIG Python/test/test_inflation.py to the Scilab OO binding.
// One fixture (InflationTest): a EUR EUHICP zero-coupon-inflation curve bootstrapped
// from ZeroCouponInflationSwapHelpers on a nominal ZeroCurve, used to (a) reprice a par
// ZCIIS to ~0 NPV, (b) replicate the inflation-leg payment via the FOM indexation rule,
// and (c) replicate CPI.laggedFixing.  Upstream expected values are kept (NPV==0,
// payment/fixing replicated against the curve's own projection at delta<=1e-8).
//
// Market (upstream, FIXED eval date 2018-09-10 TARGET-adjusted):
//   nominal curve  = ZeroCurve(dates, EUR_ZERO_RATES, Act/365Fixed)  (enableExtrapolation)
//   inflation idx  = EUHICP(relinkable ZeroInflation handle) + EU_FIXING_DATA fixings
//   inflation TS   = PiecewiseZeroInflation(valDate, idx.lastFixingDate(), idx.frequency(),
//                       ActAct(ISDA), [ZeroCouponInflationSwapHelper per EUR_BEI_SWAP_RATES])
//   ZCIIS          = ZeroCouponInflationSwap(Payer,1e6,start,end,CAL,MF,ActAct(ISDA),rate,
//                       idx, lag=3M, CPI.Flat) ; engine = DiscountingSwapEngine(nominal)
//
// Scilab-OO notes:
//   * makeQuoteHandle -> new_QuoteHandle(new_SimpleQuote(v))  (known-bug avoidance).
//   * ql.Period(n, units) string forms are NOT used (Period has no string ctor here).
//   * inflationLeg()[0] is reached via the FREE FUNCTION ZeroCouponInflationSwap_inflationLeg
//     (returns a Scilab list of CashFlow), then as_indexed_cashflow(.) downcasts -- the
//     same idiom as ZeroCouponSwap_fixedLeg in p_swap.
//   * scalar bool ctor args (swap type / CPI interpolation enums) pass as their enum ints.

exec(get_absolute_file_path("p_inflation.sce") + "assert.sce", -1);
exec(get_absolute_file_path("p_inflation.sce") + "../../out/loader.sce", -1);
suite_reset();

mprintf("RESULT-BEGIN\n");

EPS = 1.0e-8;
CAL = new_TARGET();
DCT = new_ActualActual(ActualActual_ISDA);
BDC = BusinessDayConvention_ModifiedFollowing;
FLAT = CPI_Flat;
LAG  = new_Period(3, TimeUnit_Months);
Years = TimeUnit_Years;

valuation = CAL.adjust(new_Date(10, 9, 2018));
Settings_instance().setEvaluationDate(valuation);

// --- nominal term structure: ZeroCurve from advanced dates + EUR zero rates -----------
function h = qh(v)
    h = new_QuoteHandle(new_SimpleQuote(v));
endfunction

nom_tenors = list(new_Period(1, TimeUnit_Days), new_Period(1, Years), new_Period(2, Years), ..
                  new_Period(3, Years), new_Period(5, Years), new_Period(10, Years));
nom_rates  = [0.0048 0.0048 0.00475 0.005 0.0055 0.007];
nom_dates  = list();
for i = 1:length(nom_tenors)
    nom_dates($+1) = CAL.advance(valuation, nom_tenors(i));
end
nominal_ts = new_ZeroCurve(nom_dates, nom_rates, new_Actual365Fixed());
nominal_ts.enableExtrapolation();
nominal_h  = new_YieldTermStructureHandle(nominal_ts);
disc_engine = new_DiscountingSwapEngine(nominal_h);

// --- inflation index: EUHICP on a relinkable ZeroInflation handle + historic fixings ---
infl_h = new_RelinkableZeroInflationTermStructureHandle();
hicp   = new_EUHICP(infl_h);
// EU_FIXING_DATA (Eurostat HICP); addFixing(date, value, forceOverride=true)
fix_dates = list(new_Date(1, 4, 2018), new_Date(1, 5, 2018), new_Date(1, 6, 2018), ..
                 new_Date(1, 7, 2018), new_Date(1, 8, 2018));
fix_vals  = [103.11 103.64 103.76 103.41 103.58];
for i = 1:length(fix_dates)
    hicp.addFixing(fix_dates(i), fix_vals(i), %t);
end

// --- inflation term structure: bootstrap from ZCIIS helpers (EUR breakeven swaps) ------
bei_tenors = list(new_Period(1, Years), new_Period(2, Years), new_Period(3, Years), ..
                  new_Period(5, Years), new_Period(10, Years));
bei_rates  = [0.0301 0.0299 0.0305 0.0315 0.0355];
infl_helpers = list();
for i = 1:length(bei_tenors)
    mat = CAL.advance(valuation, bei_tenors(i));
    // ZeroCouponInflationSwapHelper(quote, lag, maturity, cal, bdc, dc, index, CPI.Flat)
    infl_helpers($+1) = new_ZeroCouponInflationSwapHelper(qh(bei_rates(i)), LAG, mat, ..
                            CAL, BDC, DCT, hicp, FLAT);
end
inflation_ts = new_PiecewiseZeroInflation(valuation, hicp.lastFixingDate(), ..
                   hicp.frequency(), DCT, infl_helpers);
infl_h.linkTo(inflation_ts);

// ============================================================ test_par_swap_pricing_fom
end_date_10y = CAL.advance(valuation, new_Period(10, Years));
function s = make_zciis(rate)
    s = new_ZeroCouponInflationSwap(Swap_Payer, 1.0e6, valuation, end_date_10y, ..
            CAL, BDC, DCT, rate, hicp, LAG, FLAT);
endfunction

zciis = make_zciis(0.0355);
zciis.setPricingEngine(disc_engine);
assert_close(zciis.NPV(), 0.0, EPS, "par ZCIIS (rate 0.0355) prices to ~0 NPV");

// =========================================== test_inflation_leg_payment_fom_indexation
// Replicate the inflation-leg coupon amount from the curve's own FOM projection.
infl_cf = as_indexed_cashflow(ZeroCouponInflationSwap_inflationLeg(zciis)(1));
swap_base_dt     = infl_cf.baseDate();
swap_base_fixing = hicp.fixing(swap_base_dt);
fixing_dt        = infl_cf.fixingDate();
ts_base_dt       = inflation_ts.baseDate();
ts_base_fixing   = hicp.fixing(ts_base_dt);
// Apply FOM indexation: effective fixing date is first-of-month of the coupon fixing date.
eff_fix_dt = new_Date(1, fixing_dt.month(), fixing_dt.year());
fraction   = inflation_ts.dayCounter().yearFraction(ts_base_dt, eff_fix_dt);
t          = inflation_ts.timeFromReference(eff_fix_dt);
zero_rate  = inflation_ts.zeroRate(t);
expected_fixing  = ts_base_fixing * (1.0 + zero_rate)^fraction;
expected_payment = (expected_fixing / swap_base_fixing - 1.0) * infl_cf.notional();
actual_payment   = infl_cf.amount();
assert_close(actual_payment, expected_payment, EPS, ..
             "ZCIIS inflation-leg payment replicates FOM-indexed curve projection");

// ============================================================== test_lagged_fixing_method
// CPI.laggedFixing(index, maturity, lag, indexation) == index.fixing(1-Jul-2027) for FOM.
maturity_date = new_Date(25, 10, 2027);
actual_fixing   = CPI_laggedFixing(hicp, maturity_date, LAG, FLAT);
expected_fixing = hicp.fixing(new_Date(1, 7, 2027));
assert_close(actual_fixing, expected_fixing, EPS, ..
             "CPI.laggedFixing replicates the FOM lagged index fixing");

suite_report("inflation");
mprintf("RESULT-END\n");
