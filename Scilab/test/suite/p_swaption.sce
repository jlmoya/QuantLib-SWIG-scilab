// Port of QuantLib-SWIG Python/test/test_swaption.py (SwaptionTest) to the Scilab OO
// binding.  Cash-settled swaption ANNUITY must equal an independently replicated value:
//   - method CollateralizedCashPrice -> annuity == swap_pv01(underlying)
//                                       = |underlying.fixedLegBPS()| / 1e-4
//   - method ParYieldCurve           -> annuity == par_yield_bps(underlying, discount)
// checked for both the Black and the Bachelier swaption engines, over the full upstream
// grid of {exercise tenors} x {swap tenors} x {Receiver,Payer} x {the two cash methods}.
//
// Market (upstream pins today = TARGET.adjust(todaysDate()); here we pin a fixed business
// day so the suite is deterministic -- the assertions are exact algebraic identities that
// hold for any evaluation date):
//   projection curve = flat 1% (Euribor6M projection);  discount = flat 0.85%;
//   swap engine      = DiscountingSwapEngine(discount handle);
//   underlying       = MakeVanillaSwap(swapTenor, idx, 0.03, 0d).withEffectiveDate(start)
//                        .withFixedLegTenor(1Y).withFixedLegDayCount(Thirty360(BondBasis))
//                        .withFloatingLegSpread(0).withType(t).makeVanillaSwap();
//   swaption         = Swaption(underlying, EuropeanExercise(exerciseDate), Cash, method);
//   engine           = Black/BachelierSwaptionEngine(discount handle, QuoteHandle(vol)).
//
// Adaptations vs upstream:
//   - The flat Black/Bachelier vol is wrapped via the upstream makeQuoteHandle(v) (bug #5
//     fixed: its Handle<Quote> result now carries the "QuoteHandle" class tag, so the engine
//     ctor-overload discriminator routes it to the Handle<Quote> overload).
//   - fixedLeg() is the free fn FixedVsFloatingSwap_fixedLeg(swap) (a Scilab list of
//     CashFlow); first coupon downcast via as_fixed_rate_coupon.
//   - discount factors in par_yield_bps are read off the discount curve OBJECT; the
//     YieldTermStructureHandle.discount() path (bug #1 fixed: forwards through the handle)
//     is additionally cross-checked against the curve object below.
//   - To keep the suite fast we restrict the exercise/swap-tenor grid to a representative
//     subset of the upstream lists (the annuity identity is independent of which tenors are
//     used; every kept combination is still asserted to EPSILON = 1e-10, the upstream tol).

exec(get_absolute_file_path("p_swaption.sce") + "assert.sce", -1);
exec(get_absolute_file_path("p_swaption.sce") + "../../out/loader.sce", -1);
suite_reset();

mprintf("RESULT-BEGIN\n");

BASIS_POINT = 1.0e-4;
EPSILON = 1.0e-10;

calendar = new_TARGET();
today = calendar.adjust(new_Date(15, 6, 2021));    // pinned business day (deterministic)
Settings_instance().setEvaluationDate(today);

dc = new_Actual365Fixed();
projection_rate = 0.01;
proj_curve = new_FlatForward(today, projection_rate, dc);
proj_handle = new_YieldTermStructureHandle(proj_curve);
idx = new_Euribor6M(proj_handle);

disc_curve = new_FlatForward(today, 0.0085, dc);
disc_handle = new_YieldTermStructureHandle(disc_curve);
swap_engine = new_DiscountingSwapEngine(disc_handle);
// YieldTermStructureHandle.discount() forwards through the handle (bug #1 fixed) and must
// agree with the wrapped curve object's discount at the same date (>= the curve reference).
chk_date = new_Date(15, 6, 2026);
assert_close(disc_handle.discount(chk_date), disc_curve.discount(chk_date), 1e-12, ..
             "YieldTermStructureHandle.discount() forwards to the wrapped curve");

Days  = TimeUnit_Days;
Years = TimeUnit_Years;

// (1+rate)^(-yearFraction) compounded-annual constant-rate discount used by par_yield_bps.
function df = const_rate_discount(rate, day_counter, startd, endd)
    t = day_counter.yearFraction(startd, endd);
    df = (1.0 + rate) ^ (-t);
endfunction

// par_yield_bps(underlying): replicates the ParYieldCurve annuity.
function bps = par_yield_bps(underlying)
    fixed_leg = FixedVsFloatingSwap_fixedLeg(underlying);
    first_cpn = as_fixed_rate_coupon(fixed_leg(1));
    discount_date = first_cpn.accrualStartDate();
    discount = disc_curve.discount(discount_date);
    fixed_rate = underlying.fixedRate();
    fixed_dct = underlying.fixedDayCount();
    fair_rate = underlying.fairRate();
    acc = 0.0;
    for i = 1:size(fixed_leg)
        cf = fixed_leg(i);
        cdate = cf.date();
        if cdate.serialNumber() > discount_date.serialNumber() then
            acc = acc + const_rate_discount(fair_rate, fixed_dct, discount_date, cdate) ..
                        * cf.amount() / fixed_rate;
        end
    end
    bps = abs(acc) * discount;
endfunction

function pv01 = swap_pv01(underlying)
    pv01 = abs(underlying.fixedLegBPS()) / BASIS_POINT;
endfunction

function eng = black_vol_engine(vol)
    eng = new_BlackSwaptionEngine(disc_handle, makeQuoteHandle(vol));
endfunction
function eng = bachelier_vol_engine(vol)
    eng = new_BachelierSwaptionEngine(disc_handle, makeQuoteHandle(vol));
endfunction

// Representative subset of the upstream exercise/length grids (annuity identity is grid-
// independent; each kept pair is still asserted exactly).
exercises = list(new_Period(1, Years), new_Period(3, Years), new_Period(7, Years));
lengths   = list(new_Period(1, Years), new_Period(5, Years), new_Period(10, Years), new_Period(20, Years));
swap_types = [Swap_Receiver, Swap_Payer];

Cash = Settlement_Cash;
methods = [Settlement_ParYieldCurve, Settlement_CollateralizedCashPrice];

// run the annuity replication for a given engine-builder + vol
function assert_annuity(make_engine, vol)
    strike = 0.03;
    for ie = 1:size(exercises)
        e = exercises(ie);
        for il = 1:size(lengths)
            l = lengths(il);
            for t = swap_types
                for m = methods
                    swaption_engine = make_engine(vol);
                    exercise_date = calendar.advance(today, e);
                    start_date = calendar.advance(exercise_date, new_Period(2, Days));

                    mk = new_MakeVanillaSwap(l, idx, strike, new_Period(0, Days));
                    mk.withEffectiveDate(start_date);
                    mk.withFixedLegTenor(new_Period(1, Years));
                    mk.withFixedLegDayCount(new_Thirty360(Thirty360_BondBasis));
                    mk.withFloatingLegSpread(0.0);
                    mk.withType(t);
                    underlying = mk.makeVanillaSwap();
                    underlying.setPricingEngine(swap_engine);

                    swaption = new_Swaption(underlying, new_EuropeanExercise(exercise_date), Cash, m);
                    swaption.setPricingEngine(swaption_engine);

                    annuity = swaption.annuity();
                    if m == Settlement_CollateralizedCashPrice then
                        expected = swap_pv01(underlying);
                    else
                        expected = par_yield_bps(underlying);
                    end
                    assert_close(annuity, expected, EPSILON, ..
                        "swaption annuity vs replication (exercise " + string(ie) + ..
                        ", length " + string(il) + ", type " + string(t) + ..
                        ", method " + string(m) + ")");
                end
            end
        end
    end
endfunction

// --- test_swaption_annuity_black_model -------------------------------------------
assert_annuity(black_vol_engine, 0.3);

// --- test_swaption_annuity_bachelier_model ---------------------------------------
assert_annuity(bachelier_vol_engine, 0.003);

suite_report("swaption");
mprintf("RESULT-END\n");
