// Port of QuantLib-SWIG Python/test/test_fxforward.py to the Scilab OO binding.
// Common market (upstream common_vars fixture):
//   today = 15-Mar-2024 (a Friday); maturity = today + 6M;
//   usd = USDCurrency(); sgd = SGDCurrency();
//   usd_curve = FlatForward(today, 0.05, Actual365Fixed());  sgd_curve = ...0.035...;
//   usd/sgd handles are RelinkableYieldTermStructureHandle (so the sensitivity tests can
//     relink them);  spot = RelinkableQuoteHandle(SimpleQuote(1.35))  (SGD per USD);
//   engine = DiscountingFxForwardEngine(usd_handle, sgd_handle, spot_handle).
//
// FxForward ctor overloads (the OO backend disambiguates by arg-3 kind):
//   explicit nominals:  FxForward(srcNom, srcCcy, tgtNom, tgtCcy, date, paySrc[, days[, cal]])
//   from a fwd rate:    FxForward(srcNom, srcCcy, tgtCcy, rate,   date, paySrc[, days[, cal]])
// Booleans (paySourceCurrency) are passed as 1/0 (the gateway reads a double scalar);
// paySourceCurrency()/isExpired() come back as doubles 1.0/0.0.
//
// Adaptations vs upstream:
//   - Currency equality (==) is not exposed; we compare Currency.code() ("USD"/"SGD").
//   - Date equality (==) is not exposed; we compare Date.serialNumber() (cf. p_date.sce).
//   - Discount factors are read off the underlying curve OBJECTS (usd_curve/sgd_curve,
//     which are FlatForward IS-A YieldTermStructure and support .discount(Date)) rather
//     than off the handles.  BINDING DEFECT (precise): YieldTermStructureHandle.discount()
//     (and .referenceDate()) are registered on the handle class but their bodies do
//     dynamic_cast<YieldTermStructure*>(static_cast<Observable*>(storedHandlePtr)) -- the
//     stored object is a Handle<YieldTermStructure>, which is neither an Observable nor a
//     YieldTermStructure, so that cast dereferences a bogus pointer and SIGSEGVs.  Reading
//     off the underlying curve object gives the identical discount factors.
//   - test_additional_results is SKIPPED upstream too (additionalResults not in Python).

exec(get_absolute_file_path("p_fxforward.sce") + "assert.sce", -1);
exec(get_absolute_file_path("p_fxforward.sce") + "../../out/loader.sce", -1);
suite_reset();

mprintf("RESULT-BEGIN\n");

dc    = new_Actual365Fixed();
today = new_Date(15, 3, 2024);
Settings_instance().setEvaluationDate(today);
maturity = today.plus(new_Period(6, TimeUnit_Months));

usd = new_USDCurrency();
sgd = new_SGDCurrency();

// underlying curve objects (read discounts off these) + relinkable handles around them
usdC = new_FlatForward(today, 0.05,  dc);
sgdC = new_FlatForward(today, 0.035, dc);
usdH = new_RelinkableYieldTermStructureHandle(usdC);
sgdH = new_RelinkableYieldTermStructureHandle(sgdC);
spotQ = new_SimpleQuote(1.35);
spotH = new_RelinkableQuoteHandle(spotQ);

tol = 1.0e-6;

function e = mk_engine()
    e = new_DiscountingFxForwardEngine(usdH, sgdH, spotH);
endfunction

usd_nom = 1000000.0;
sgd_nom = 1350000.0;

// ============================================ test_fx_forward_construction (explicit nom)
fwd = new_FxForward(usd_nom, usd, sgd_nom, sgd, maturity, 1);   // paySourceCurrency=true
assert_close(fwd.sourceNominal(), usd_nom, tol, "ctor sourceNominal");
assert_close(fwd.targetNominal(), sgd_nom, tol, "ctor targetNominal");
assert_eq(fwd.sourceCurrency().code(), "USD", "ctor sourceCurrency==USD");
assert_eq(fwd.targetCurrency().code(), "SGD", "ctor targetCurrency==SGD");
assert_eq(fwd.maturityDate().serialNumber(), maturity.serialNumber(), "ctor maturityDate");
assert_true(fwd.paySourceCurrency() <> 0, "ctor paySourceCurrency true");
assert_false(fwd.isExpired() <> 0, "ctor not expired");

// ===================================== test_fx_forward_construction_with_rate (rate ctor)
fwd_r = new_FxForward(usd_nom, usd, sgd, 1.36, maturity, 1);    // forward rate 1.36
assert_close(fwd_r.sourceNominal(), usd_nom, tol, "rate-ctor sourceNominal");
assert_close(fwd_r.targetNominal(), usd_nom * 1.36, tol, "rate-ctor targetNominal=nom*rate");
assert_eq(fwd_r.sourceCurrency().code(), "USD", "rate-ctor sourceCurrency==USD");
assert_eq(fwd_r.targetCurrency().code(), "SGD", "rate-ctor targetCurrency==SGD");
assert_close(fwd_r.forwardRate(), 1.36, 1.0e-10, "rate-ctor forwardRate==1.36");

// ================================================== test_contracted_forward_rate
expected_rate = sgd_nom / usd_nom;   // 1.35
fwd1 = new_FxForward(usd_nom, usd, sgd_nom, sgd, maturity, 1);
assert_close(fwd1.forwardRate(), expected_rate, 1.0e-10, "contracted rate == 1.35");
fwd2 = new_FxForward(usd_nom, usd, sgd, 1.36, maturity, 1);
assert_close(fwd2.forwardRate(), 1.36, 1.0e-10, "contracted rate (rate ctor) == 1.36");
fwd1.setPricingEngine(mk_engine());
contracted_rate = fwd1.forwardRate();
fair_rate = fwd1.fairForwardRate();
assert_true(abs(contracted_rate - fair_rate) > 1.0e-10, "contracted rate differs from fair rate");

// ================================================== test_fx_forward_expiry
past = today.minus(new_Period(1, TimeUnit_Days));
expired = new_FxForward(usd_nom, usd, sgd_nom, sgd, past, 1);
assert_true(expired.isExpired() <> 0, "forward with past maturity is expired");

// ============================================ test_discounting_fx_forward_engine
fwd_e = new_FxForward(usd_nom, usd, sgd_nom, sgd, maturity, 1);
fwd_e.setPricingEngine(mk_engine());
npv = fwd_e.NPV();
assert_false(isnan(npv) | isinf(npv), "engine NPV is finite");
assert_true(fwd_e.fairForwardRate() > 0.0, "fair forward rate positive");

// ================================================== test_fair_forward_rate (vs formula)
fwd_f = new_FxForward(usd_nom, usd, sgd_nom, sgd, maturity, 1);
fwd_f.setPricingEngine(mk_engine());
settle = fwd_f.settlementDate();
spot_fx = spotQ.value();
df_usd = usdC.discount(maturity) / usdC.discount(settle);
df_sgd = sgdC.discount(maturity) / sgdC.discount(settle);
expected_fair = spot_fx * (df_sgd / df_usd);
assert_close(fwd_f.fairForwardRate(), expected_fair, 1.0e-4, "fair forward rate vs spot*DFsgd/DFusd");

// ================================================== test_at_the_money (zero NPV)
tmp = new_FxForward(usd_nom, usd, usd_nom, sgd, maturity, 1);
settle2 = tmp.settlementDate();
df_usd2 = usdC.discount(maturity) / usdC.discount(settle2);
df_sgd2 = sgdC.discount(maturity) / sgdC.discount(settle2);
sgd_nom_atm = usd_nom * df_usd2 * spot_fx / df_sgd2;
fwd_atm = new_FxForward(usd_nom, usd, sgd_nom_atm, sgd, maturity, 1);
fwd_atm.setPricingEngine(mk_engine());
assert_true(abs(fwd_atm.NPV()) < 1.0e-4, "ATM forward NPV ~ 0");

// ================================================== test_position_direction (opposite NPVs)
fwd_long  = new_FxForward(usd_nom, usd, sgd_nom, sgd, maturity, 0);  // pay SGD, recv USD
fwd_short = new_FxForward(usd_nom, usd, sgd_nom, sgd, maturity, 1);  // pay USD, recv SGD
fwd_long.setPricingEngine(mk_engine());
fwd_short.setPricingEngine(mk_engine());
npv_long  = fwd_long.NPV();
npv_short = fwd_short.NPV();
assert_close(npv_long, -npv_short, 1.0e-4 + 1.0e-4*abs(npv_short), "long NPV == -short NPV");

// ================================================== test_ir_curve_sensitivity
fwd_s = new_FxForward(usd_nom, usd, sgd_nom, sgd, maturity, 1);
fwd_s.setPricingEngine(mk_engine());
npv_base = fwd_s.NPV();
usdH.linkTo(new_FlatForward(today, 0.051, dc));     // +10bps USD
npv_usd_up = fwd_s.NPV();
usdH.linkTo(usdC);                                  // reset USD
sgdH.linkTo(new_FlatForward(today, 0.036, dc));     // +10bps SGD
npv_sgd_up = fwd_s.NPV();
sgdH.linkTo(sgdC);                                  // reset SGD
// paying USD / receiving SGD: higher USD rate -> NPV up; higher SGD rate -> NPV down.
assert_true(npv_usd_up > npv_base, "higher USD rate raises NPV");
assert_true(npv_sgd_up < npv_base, "higher SGD rate lowers NPV");

// ================================================== test_spot_fx_sensitivity
fwd_x = new_FxForward(usd_nom, usd, sgd_nom, sgd, maturity, 1);
fwd_x.setPricingEngine(mk_engine());
npv_base2 = fwd_x.NPV();
spotH.linkTo(new_SimpleQuote(1.40));   // USD strengthens
npv_up = fwd_x.NPV();
spotH.linkTo(new_SimpleQuote(1.30));   // USD weakens
npv_dn = fwd_x.NPV();
spotH.linkTo(spotQ);                    // reset
// spot = SGD per USD: USD strengthens (spot up) -> SGD payoff worth less -> NPV drops.
assert_true(npv_up < npv_base2, "spot up lowers NPV");
assert_true(npv_dn > npv_base2, "spot down raises NPV");

// upstream: test_additional_results is SKIPPED (additionalResults is not exposed in the
// QuantLib-Python API, hence not in this OO binding either).

// ================================================== test_settlement_days (no calendar)
fwd_on = new_FxForward(usd_nom, usd, sgd_nom, sgd, maturity, 1, 0);
assert_eq(fwd_on.settlementDays(), 0, "O/N settlementDays == 0");
assert_eq(fwd_on.settlementDate().serialNumber(), today.serialNumber(), "O/N settles today");

fwd_tn = new_FxForward(usd_nom, usd, sgd_nom, sgd, maturity, 1, 1);
assert_eq(fwd_tn.settlementDays(), 1, "T/N settlementDays == 1");
assert_eq(fwd_tn.settlementDate().serialNumber(), ..
          today.plus(new_Period(1, TimeUnit_Days)).serialNumber(), "T/N settles today+1");

fwd_sn = new_FxForward(usd_nom, usd, sgd_nom, sgd, maturity, 1);   // default 2 days
assert_eq(fwd_sn.settlementDays(), 2, "spot settlementDays == 2 (default)");
assert_eq(fwd_sn.settlementDate().serialNumber(), ..
          today.plus(new_Period(2, TimeUnit_Days)).serialNumber(), "spot settles today+2");

// ================================================== test_settlement_days_with_calendar
cal = new_TARGET();
friday = new_Date(15, 3, 2024);    // a Friday
Settings_instance().setEvaluationDate(friday);
fwd_c = new_FxForward(usd_nom, usd, sgd_nom, sgd, maturity, 1, 2, cal);
expected_settle = cal.advance(friday, new_Period(2, TimeUnit_Days));
assert_eq(fwd_c.settlementDate().serialNumber(), expected_settle.serialNumber(), ..
          "calendar settlement skips weekend");
Settings_instance().setEvaluationDate(today);

suite_report("fxforward");
mprintf("RESULT-END\n");
