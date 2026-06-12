// Port of QuantLib-SWIG Python/test/test_americanquantooption.py
// (AmericanQuantoOptionTest) to the Scilab OO binding.
//
// Shared setup (upstream setUp):
//   today = Date(21, April, 2019); dc = Actual365Fixed(); eval date = today.
//   domesticTS = FlatForward(today, 0.025, dc); foreignTS = FlatForward(today, 0.075, dc)
//   fxVolTS    = BlackConstantVol(today, TARGET(), 0.15, dc)
//   quantoHelper = FdmQuantoHelper(domesticTS, foreignTS, fxVolTS, -0.75, 1.0)
//   divYieldTS = FlatForward(today, 0.03, dc)
//   dividends  = [FixedDividend(8.0, today + 6M)]
//   option     = VanillaOption(PlainVanillaPayoff(Call, 105), AmericanExercise(today, today+9M))
//
// Sub-tests (both expected = 8.90611734, asserted to 3 dp):
//   testAmericanBSQuantoOption:     FdBlackScholesVanillaEngine(bsmProcess, dividends,
//                                   quantoHelper, 100, 400, 1)
//   testAmericanHestonQuantoOption: FdHestonVanillaEngine(hestonModel, dividends,
//                                   quantoHelper, 100, 400, 3, 1)
//
// Binding notes:
//   - FdmQuantoHelper takes the RAW term-structure objects (shared_ptr, not Handle), as
//     upstream passes them; bound directly.
//   - dividends ([FixedDividend]) is std::vector<shared_ptr<Dividend>> -> Scilab list(...).
//   - The (process/model, DividendSchedule, quantoHelper, ...) engine overloads are bound;
//     the OO class-aware overload dispatch selects them from (obj, list, obj, ...).
//   - makeQuoteHandle / HestonModel / HestonProcess / FdBlackScholesVanillaEngine /
//     FdHestonVanillaEngine / AmericanExercise all bound.

exec(get_absolute_file_path("p_americanquantooption.sce") + "assert.sce", -1);
exec(get_absolute_file_path("p_americanquantooption.sce") + "../../out/loader.sce", -1);
suite_reset();

mprintf("RESULT-BEGIN\n");

today = new_Date(21, Month_April, 2019);
dc    = new_Actual365Fixed();
Settings_instance().setEvaluationDate(today);

Months = TimeUnit_Months;

domesticTS = new_FlatForward(today, 0.025, dc);
foreignTS  = new_FlatForward(today, 0.075, dc);
fxVolTS    = new_BlackConstantVol(today, new_TARGET(), 0.15, dc);

quantoHelper = new_FdmQuantoHelper(domesticTS, foreignTS, fxVolTS, -0.75, 1.0);

divYieldTS = new_FlatForward(today, 0.03, dc);

dividends = list(new_FixedDividend(8.0, today.plus(new_Period(6, Months))));

maturityDate = today.plus(new_Period(9, Months));
payoff   = new_PlainVanillaPayoff(Option_Call, 105.0);
exercise = new_AmericanExercise(today, maturityDate);

expected = 8.90611734;

// --- testAmericanBSQuantoOption --------------------------------------------------
volTS = new_BlackConstantVol(today, new_TARGET(), 0.3, dc);
bsmProcess = new_BlackScholesMertonProcess(makeQuoteHandle(100.0), ...
                 new_YieldTermStructureHandle(divYieldTS), ...
                 new_YieldTermStructureHandle(domesticTS), ...
                 new_BlackVolTermStructureHandle(volTS));

optBS = new_VanillaOption(payoff, exercise);
fdmBlackScholesEngine = new_FdBlackScholesVanillaEngine(bsmProcess, dividends, quantoHelper, 100, 400, 1);
optBS.setPricingEngine(fdmBlackScholesEngine);
assert_close(optBS.NPV(), expected, 1e-3, "American BS quanto option NPV ~= 8.90611734");

// --- testAmericanHestonQuantoOption ----------------------------------------------
hestonModel = new_HestonModel(new_HestonProcess( ...
                  new_YieldTermStructureHandle(domesticTS), ...
                  new_YieldTermStructureHandle(divYieldTS), ...
                  makeQuoteHandle(100.0), ...
                  0.09, 1.0, 0.09, 1e-4, 0.0));

optHes = new_VanillaOption(payoff, exercise);
fdmHestonVanillaEngine = new_FdHestonVanillaEngine(hestonModel, dividends, quantoHelper, 100, 400, 3, 1);
optHes.setPricingEngine(fdmHestonVanillaEngine);
assert_close(optHes.NPV(), expected, 1e-3, "American Heston quanto option NPV ~= 8.90611734");

suite_report("americanquantooption");
mprintf("RESULT-END\n");
