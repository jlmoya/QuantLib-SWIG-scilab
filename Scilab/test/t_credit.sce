// Phase-2b-2 credit + value-type batch: construct + exercise the newly-bound
// money / exchangerates / rounding / defaultprobability / creditdefaultswap /
// convertiblebonds classes from Scilab 2026 against the loaded QuantLib slice.
//
// Every numeric result below is cross-checked against a native QuantLib C++ run
// (test/golden_credit.cpp), linked against the SAME Homebrew QuantLib 1.42.1 that
// build.sh links the backend against.  No unverified pins.
//
// Coverage:
//   1. Money value type (ctor + value()); same-currency arithmetic is done in Scilab
//      from .value() because the +/- operators are Python/Java-only %extend (not
//      bound under SWIGSCILAB) -- the value type + accessors are what is bound here.
//   2. ExchangeRate (ctor, rate(), exchange()->Money, static chain()).
//   3. ClosestRounding -- CONSTRUCTED to prove the ctor binds (operator() round entry
//      point is not bound under SWIGSCILAB; nothing to print).
//   4. FlatHazardRate survival probability + hazard rate (called on the CONCRETE
//      shared_ptr, not through the Handle, to avoid the Handle<T> pointee-dispatch gap).
//   5. CreditDefaultSwap priced with MidPointCdsEngine on flat hazard + flat discount.
//   6. ConvertibleFixedCouponBond priced with BinomialCRRConvertibleEngine on a flat
//      Black-Scholes-Merton equity process.

exec(get_absolute_file_path("t_credit.sce") + "../out/loader.sce", -1);
mprintf("RESULT-BEGIN\n");

// ---- 1. Money --------------------------------------------------------------
eur = new_EURCurrency();
usd = new_USDCurrency();
gbp = new_GBPCurrency();
m1  = new_Money(eur, 100.0);
m2  = new_Money(eur, 250.0);
mprintf("money_eur=%.2f\n", m1.value());
mprintf("money_sum=%.2f\n", m1.value() + m2.value());   // same-currency add (350.00)

// ---- 2. ExchangeRate -------------------------------------------------------
eurusd = new_ExchangeRate(eur, usd, 1.25);              // 1 EUR = 1.25 USD
inUsd  = eurusd.exchange(m1);                           // 100 EUR -> 125 USD
mprintf("fx_rate=%.4f\n",   eurusd.rate());
mprintf("usd_value=%.2f\n", inUsd.value());

usdgbp  = new_ExchangeRate(usd, gbp, 0.80);             // 1 USD = 0.80 GBP
chained = ExchangeRate_chain(eurusd, usdgbp);          // EUR->GBP = 1.25*0.80 = 1.0
mprintf("chain_rate=%.4f\n", chained.rate());

// ---- 3. Rounding (ctor only; operator() not bound under SWIGSCILAB) ---------
round2 = new_ClosestRounding(2);   // proves the ClosestRounding ctor binds

// ---- shared market setup for credit ----------------------------------------
cal   = new_TARGET();
dc365 = new_Actual365Fixed();
eval_ = cal.adjust(new_Date(1, 6, 2021));
Settings_instance().setEvaluationDate(eval_);

// flat 2% hazard-rate default curve (FlatHazardRate takes a Handle<Quote>)
hazQ    = new_SimpleQuote(0.02);
flatHaz = new_FlatHazardRate(2, cal, new_QuoteHandle(hazQ), dc365);
defH    = new_DefaultProbabilityTermStructureHandle(flatHaz);

// ---- 4. FlatHazardRate survival probability --------------------------------
d5y = cal.advance(eval_, new_Period(5, TimeUnit_Years));
mprintf("surv5y=%.6f\n", flatHaz.survivalProbability(d5y));
mprintf("haz5y=%.6f\n",  flatHaz.hazardRate(d5y));

// flat 3% discount curve
disc  = new_FlatForward(2, cal, 0.03, dc365);
discH = new_YieldTermStructureHandle(disc);

// ---- 5. CreditDefaultSwap priced with MidPointCdsEngine --------------------
recovery = 0.4;
cdsSched = new_Schedule(new_Date(20, 6, 2021), new_Date(20, 6, 2026), ...
                        new_Period(Frequency_Quarterly), cal, ...
                        BusinessDayConvention_Following, BusinessDayConvention_Unadjusted, ...
                        DateGeneration_TwentiethIMM, 0);
cds = new_CreditDefaultSwap(Protection_Buyer, 1.0e7, 0.01, cdsSched, ...
                            BusinessDayConvention_Following, new_Actual360());
cds.setPricingEngine(new_MidPointCdsEngine(defH, recovery, discH));

mprintf("cds_npv=%.2f\n",      cds.NPV());
mprintf("fair_spread=%.6f\n",  cds.fairSpread());
mprintf("coupon_npv=%.2f\n",   cds.couponLegNPV());
mprintf("default_npv=%.2f\n",  cds.defaultLegNPV());

// ---- 6. Convertible fixed-coupon bond --------------------------------------
// equity process: spot 50, q = 0%, r = 3%, vol = 20%
spot = new_SimpleQuote(50.0);
qTS  = new_FlatForward(2, cal, 0.0,  dc365);
rTS  = new_FlatForward(2, cal, 0.03, dc365);
vol  = new_BlackConstantVol(2, cal, 0.20, dc365);
proc = new_BlackScholesMertonProcess(new_QuoteHandle(spot), ...
                                     new_YieldTermStructureHandle(qTS), ...
                                     new_YieldTermStructureHandle(rTS), ...
                                     new_BlackVolTermStructureHandle(vol));

exer    = new_EuropeanExercise(new_Date(20, 6, 2026));
ratio   = 1.5;
noCall  = list();                  // empty vector<shared_ptr<Callability>>
coupons = [0.05];                  // vector<Rate>
bondSch = new_Schedule(new_Date(20, 6, 2021), new_Date(20, 6, 2026), ...
                       new_Period(Frequency_Annual), cal, ...
                       BusinessDayConvention_Following, BusinessDayConvention_Following, ...
                       DateGeneration_Backward, 0);
convBond = new_ConvertibleFixedCouponBond(exer, ratio, noCall, ...
                                          new_Date(20, 6, 2021), 2, coupons, ...
                                          new_Thirty360(Thirty360_BondBasis), bondSch, 100.0);
cspread = new_SimpleQuote(0.01);
convBond.setPricingEngine(new_BinomialCRRConvertibleEngine(proc, 128, new_QuoteHandle(cspread)));
mprintf("conv_npv=%.4f\n", convBond.NPV());

mprintf("RESULT-END\n");
