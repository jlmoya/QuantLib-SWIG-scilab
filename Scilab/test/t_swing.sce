// Phase-2c coverage: price a Black-Scholes vanilla SWING option from Scilab 2026 against
// the loaded QuantLib slice (swingoption.i), cross-checked value-for-value vs native
// QuantLib (test/golden_swing.cpp, linked against the SAME Homebrew QuantLib).
//
// What this proves about the newly-bound swingoption.i surface:
//   * SwingExercise(list of Date _EObj)         -- a BermudanExercise from a vector<Date>
//                                                  ctor arg (vecvalobj: Scilab list of Dates).
//   * VanillaForwardPayoff(Option::Type, strike) -- a StrikedTypePayoff (payoffs.i).
//   * VanillaSwingOption(payoff, swingExercise, minRights, maxRights) -- a OneAssetOption
//                                                  (shared_ptr payoff + shared_ptr exercise
//                                                  + two Size rights).
//   * FdSimpleBSSwingEngine(GeneralizedBlackScholesProcess, tGrid, xGrid) set on the option;
//                                                  .NPV() prices it via finite differences.
//
// Parameterization mirrors QuantLib's test-suite/swingoption.cpp::testFdBSSwingOption
// EXACTLY (strike=30, Put, monthly exercise dates over 12 months, BlackScholesMertonProcess
// r=0.14 q=0.02 vol=0.40 S0=30, FdSimpleBSSwingEngine(.,50,200), minRights=0) but with a
// FIXED eval date (2026-06-12) so Scilab and the golden agree.  The swing price is
// non-decreasing in maxExerciseRights.  Every printed key is pinned in golden_swing.cpp.
exec(get_absolute_file_path("t_swing.sce") + "../out/loader.sce", -1);
mprintf("RESULT-BEGIN\n");

Months = TimeUnit_Months;
Put    = Option_Put;

dc  = new_ActualActual(ActualActual_ISDA);
cal = new_TARGET();

today    = new_Date(12, 6, 2026);
Settings_instance().setEvaluationDate(today);
maturity = today.plus(new_Period(12, Months));    // settlement + 12M

// Monthly exercise dates: today+1M, today+2M, ... up to (and incl.) maturity.
oneM = new_Period(1, Months);
exDates = list(today.plus(oneM));
nxt = exDates(1);
while nxt.serialNumber() < maturity.serialNumber()
    nxt = nxt.plus(oneM);
    exDates($+1) = nxt;
end
mprintf("n_exercise_dates=%d\n", size(exDates));   // 12

swingExer = new_SwingExercise(exDates);             // vector<Date> ctor (Scilab list of Dates)

// flat BS-Merton market (Handles), same as the European smoke test
spot = new_SimpleQuote(30.0);
rTS  = new_FlatForward(today, 0.14, dc);
qTS  = new_FlatForward(today, 0.02, dc);
vol  = new_BlackConstantVol(today, cal, 0.40, dc);
proc = new_BlackScholesMertonProcess(new_QuoteHandle(spot), ...
                                     new_YieldTermStructureHandle(qTS), ...
                                     new_YieldTermStructureHandle(rTS), ...
                                     new_BlackVolTermStructureHandle(vol));

forward = new_VanillaForwardPayoff(Put, 30.0);
engine  = new_FdSimpleBSSwingEngine(proc, 50, 200);

// Price the swing for maxRights = 1, 6, 12 (minRights = 0).
rightsList = [1 6 12];
for k = 1:size(rightsList, "*")
    r = rightsList(k);
    swing = new_VanillaSwingOption(forward, swingExer, 0, r);
    swing.setPricingEngine(engine);
    mprintf("swing_npv_r%d=%.6f\n", r, swing.NPV());
end

mprintf("RESULT-END\n");
