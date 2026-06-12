// C++ golden for the Phase-2c swing-option coverage (swingoption.i):
//   * VanillaSwingOption  -- a OneAssetOption: (Payoff, SwingExercise, minRights, maxRights)
//   * SwingExercise       -- a BermudanExercise built from a std::vector<Date> of exercise
//                            dates (the vector<Date> ctor arg the OO backend marshals as a
//                            Scilab list of Date _EObj)
//   * FdSimpleBSSwingEngine(GeneralizedBlackScholesProcess, tGrid, xGrid) -- the FD
//                            Black-Scholes swing engine, priced via .NPV()
//
// Parameterization mirrors QuantLib's own test-suite/swingoption.cpp::testFdBSSwingOption
// EXACTLY (strike=30, Put, VanillaForwardPayoff, monthly exercise dates over 12 months,
// BlackScholesMertonProcess r=0.14 q=0.02 vol=0.40 S0=30, FdSimpleBSSwingEngine(.,50,200),
// minRights=0), BUT with a FIXED evaluation date (2026-06-12, not Date::todaysDate()) so the
// golden and the Scilab smoke test (test/t_swing.sce) agree value-for-value.  Monotonicity:
// the swing price is non-decreasing in maxExerciseRights (more rights = more optionality).
//
// This is the authoritative cross-check for every pin in test/t_swing.sce.
//
// Compile (match build.sh's header resolution -- /opt/homebrew/include FIRST so
// <ql/quantlib.hpp> resolves to the Homebrew 1.42.1 headers the linked dylib was built from):
//   clang++ -std=c++17 -stdlib=libc++ -I/opt/homebrew/include golden_swing.cpp \
//     -o /tmp/golden_swing -L/opt/homebrew/lib -lQuantLib -Wl,-rpath,/opt/homebrew/lib
#include <ql/quantlib.hpp>
#include <ql/instruments/vanillaswingoption.hpp>
#include <iostream>
#include <iomanip>
#include <vector>

using namespace QuantLib;

int main() {
    std::cout << std::fixed << std::setprecision(6);

    DayCounter dc = ActualActual(ActualActual::ISDA);
    Date settlementDate(12, June, 2026);            // FIXED (deterministic) eval date
    Settings::instance().evaluationDate() = settlementDate;
    Date maturityDate = settlementDate + Period(12, Months);

    Real strike = 30.0;
    ext::shared_ptr<StrikedTypePayoff> forward(
        new VanillaForwardPayoff(Option::Put, strike));

    // Monthly exercise dates from settlement+1M up to (and incl.) maturity.
    std::vector<Date> exerciseDates(1, settlementDate + Period(1, Months));
    while (exerciseDates.back() < maturityDate)
        exerciseDates.push_back(exerciseDates.back() + Period(1, Months));

    ext::shared_ptr<SwingExercise> swingExercise(new SwingExercise(exerciseDates));

    Handle<Quote> s0(ext::shared_ptr<Quote>(new SimpleQuote(30.0)));
    Handle<YieldTermStructure> riskFreeTS(
        ext::shared_ptr<YieldTermStructure>(new FlatForward(settlementDate, 0.14, dc)));
    Handle<YieldTermStructure> dividendTS(
        ext::shared_ptr<YieldTermStructure>(new FlatForward(settlementDate, 0.02, dc)));
    Handle<BlackVolTermStructure> volTS(
        ext::shared_ptr<BlackVolTermStructure>(
            new BlackConstantVol(settlementDate, TARGET(), 0.40, dc)));

    ext::shared_ptr<BlackScholesMertonProcess> process(
        new BlackScholesMertonProcess(s0, dividendTS, riskFreeTS, volTS));
    ext::shared_ptr<PricingEngine> engine(
        new FdSimpleBSSwingEngine(process, 50, 200));

    std::cout << "n_exercise_dates=" << exerciseDates.size() << "\n";   // 12

    // Price the swing for a few exercise-rights values (minRights=0).
    for (Size rights : {1u, 6u, 12u}) {
        VanillaSwingOption swingOption(forward, swingExercise, 0, rights);
        swingOption.setPricingEngine(engine);
        std::cout << "swing_npv_r" << rights << "=" << swingOption.NPV() << "\n";
    }

    return 0;
}
