// Phase-2b-2 (rate/swap batch): construct + price the newly-bound rate/swap
// instruments from Scilab 2026 against the loaded QuantLib slice.  One flat market:
//   eval date  = 2021-06-01 (TARGET-adjusted, pinned via Settings_instance)
//   fwd/disc   = flat YieldTermStructureHandle(FlatForward(2, TARGET, r, Act/365))
//   index      = Euribor6M(handle) on the r=2% curve
//
// Instruments (each constructed + priced with FLAT market data):
//   FRA                 ForwardRateAgreement(index, valueDate, Position, strike, N, disc)
//   FxForward           FxForward(...) + DiscountingFxForwardEngine
//   OvernightIndexFuture OvernightIndexFuture(Eonia, valueDate, maturityDate)
//   Cap / Floor         MakeCapFloor(...) + BlackCapFloorEngine(disc, Handle<Quote> vol)
//   Swaption            Swaption(VanillaSwap, EuropeanExercise) + BlackSwaptionEngine
//
// EVERY printed number is independently cross-checked against a native QuantLib C++
// run linked against the SAME Homebrew QuantLib (test/golden_rates.cpp) -- the .out
// goldens are the C++ values, not unverified slice output.
//
// NOTE (binding coverage, see quantlib_slice.i for detail):
//   * Cap/Floor are priced via MakeCapFloor (their direct Leg-ctors are skipped by the
//     OO backend: `Leg const&` arg unsupported) and via the Handle<Quote> Black engine
//     overload (flat vol).  The Handle<OptionletVolatilityStructure>/
//     Handle<SwaptionVolatilityStructure> vol-SURFACE engine overloads are now priced
//     in t_volengine (the class-aware ctor-overload discriminator routes them correctly).
//   * BondForward is bound but NOT priced here: its ext::shared_ptr<Bond> ctor arg is
//     cast without RTTI offset adjustment by the backend (bare static_pointer_cast<Bond>
//     of an Observable-rooted ptr) -> segfault.  Reported as a backend gap.
//   * paySourceCurrency / boolean ctor args are passed as 1/0 (the OO gateway reads
//     them as double scalars, not Scilab %t/%f), matching the t_swap eom convention.

exec(get_absolute_file_path("t_rates.sce") + "../out/loader.sce", -1);
mprintf("RESULT-BEGIN\n");

cal   = new_TARGET();
dc365 = new_Actual365Fixed();
MF    = BusinessDayConvention_ModifiedFollowing;
Settings_instance().setEvaluationDate(cal.adjust(new_Date(1, 6, 2021)));

ff  = new_FlatForward(2, cal, 0.02, dc365);
h   = new_YieldTermStructureHandle(ff);
idx = new_Euribor6M(h);

// --- FRA: 6M-into-12M FRA on Euribor6M, strike 2.5%, Long, nominal 1e6 -------
fra = new_ForwardRateAgreement(idx, new_Date(1, 12, 2021), Position_Long, 0.025, 1.0e6, h);
mprintf("fra_forwardRate=%.6f\n", fra.forwardRate().rate());
mprintf("fra_amount=%.6f\n", fra.amount());

// --- FxForward: pay 1e6 EUR, receive 1.2e6 USD, mature 2022-06-01, spot 1.15 -
eur = new_EURCurrency();
usd = new_USDCurrency();
fx  = new_FxForward(1.0e6, eur, 1.2e6, usd, new_Date(1, 6, 2022), 1, 2, cal);
hEur = new_YieldTermStructureHandle(new_FlatForward(2, cal, 0.01, dc365));
hUsd = new_YieldTermStructureHandle(new_FlatForward(2, cal, 0.03, dc365));
spot = new_QuoteHandle(new_SimpleQuote(1.15));
fx.setPricingEngine(new_DiscountingFxForwardEngine(hEur, hUsd, spot));
mprintf("fx_npv=%.6f\n", fx.NPV());
mprintf("fx_fairFwd=%.6f\n", fx.fairForwardRate());

// --- OvernightIndexFuture: Eonia, 2021-09-15 -> 2021-12-15 ------------------
on  = new_Eonia(h);
oif = new_OvernightIndexFuture(on, new_Date(15, 9, 2021), new_Date(15, 12, 2021));
mprintf("oif_npv=%.6f\n", oif.NPV());

// --- Cap / Floor: 5Y @ 1%, MakeCapFloor + Black engine (flat 20% vol quote) --
hvolq = new_QuoteHandle(new_SimpleQuote(0.20));
cfeng = new_BlackCapFloorEngine(h, hvolq, dc365, 0.0);

mkc = new_MakeCapFloor(CapFloor_Cap, new_Period(5, TimeUnit_Years), idx, 0.01, new_Period(0, TimeUnit_Days));
mkc.withPricingEngine(cfeng);
cap = mkc.makeCapFloor();
mprintf("cap_npv=%.6f\n", cap.NPV());

mkf = new_MakeCapFloor(CapFloor_Floor, new_Period(5, TimeUnit_Years), idx, 0.01, new_Period(0, TimeUnit_Days));
mkf.withPricingEngine(cfeng);
flr = mkf.makeCapFloor();
mprintf("floor_npv=%.6f\n", flr.NPV());

// --- Swaption: 1Y option into 5Y payer swap @ 2.5%, Black engine (20% vol) ---
start = new_Date(3, 6, 2022);
ed_   = new_Date(3, 6, 2027);
fixS  = new_Schedule(start, ed_, new_Period(1, TimeUnit_Years), cal, MF, MF, DateGeneration_Backward, 0);
fltS  = new_Schedule(start, ed_, new_Period(6, TimeUnit_Months), cal, MF, MF, DateGeneration_Backward, 0);
sw    = new_VanillaSwap(Swap_Payer, 1.0e6, fixS, 0.025, new_Thirty360(Thirty360_BondBasis), ...
                        fltS, idx, 0.0, new_Actual360());
exer  = new_EuropeanExercise(cal.adjust(new_Date(1, 6, 2022)));
swo   = new_Swaption(sw, exer, Settlement_Physical, Settlement_PhysicalOTC);
swo.setPricingEngine(new_BlackSwaptionEngine(h, hvolq, dc365, 0.0, BlackSwaptionEngine_DiscountCurve));
mprintf("swaption_npv=%.6f\n", swo.NPV());

mprintf("RESULT-END\n");
