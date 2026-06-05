// C++ golden for Task 12 (the combined §5 done-scenario): price a European call
// whose risk-free term structure is the Task-11 deposit-bootstrapped
// PiecewiseFlatForward curve (NOT a flat curve).  Linked against the SAME Homebrew
// QuantLib 1.42.x that quantlib-swig/Scilab/build.sh links the Scilab backend
// against (/opt/homebrew/lib/libQuantLib.dylib).
//
// Scenario:
//   eval date     = 2023-06-15 ; settlementDays = 2 -> settlement = TARGET.advance
//   risk-free TS  = PiecewiseFlatForward bootstrapped from the 5 deposits of Task 11
//                   [(1M,4.581%),(2M,4.573%),(3M,4.557%),(6M,4.496%),(9M,4.490%)]
//                   dayCounter Actual360, calendar TARGET, ModifiedFollowing, eom=false
//   dividend q    = 0% flat (Actual365Fixed)
//   vol  sigma    = 20% flat (BlackConstantVol, TARGET, Actual365Fixed)
//   spot S        = 100 ; strike K = 100 ; type Call
//   exercise      = eval date + 1Y = 2024-06-15
//
// Build: see build_golden in the run section below.
#include <ql/quantlib.hpp>
#include <iostream>
#include <iomanip>
#include <vector>

using namespace QuantLib;

int main() {
    Date today(15, June, 2023);
    Settings::instance().evaluationDate() = today;

    Natural settlementDays = 2;
    DayCounter dcDep = Actual360();
    Calendar cal = TARGET();

    // deposit rate helpers
    struct Dep { Real rate; Integer n; };
    std::vector<Dep> deps = {
        {4.581, 1}, {4.573, 2}, {4.557, 3}, {4.496, 6}, {4.490, 9}
    };
    std::vector<ext::shared_ptr<RateHelper>> helpers;
    for (auto& d : deps) {
        ext::shared_ptr<Quote> q(new SimpleQuote(d.rate / 100.0));
        helpers.push_back(ext::shared_ptr<RateHelper>(new DepositRateHelper(
            Handle<Quote>(q), Period(d.n, Months), settlementDays, cal,
            ModifiedFollowing, false, dcDep)));
    }

    Date settlement = cal.advance(today, settlementDays, Days);
    ext::shared_ptr<YieldTermStructure> curve(
        new PiecewiseYieldCurve<ForwardRate, BackwardFlat>(settlement, helpers, dcDep));
    // The deepest deposit is 9M, so the curve's max time is ~0.76y; the option
    // expires at 1Y.  Allow flat extrapolation past the last node so the discount
    // factor at expiry is well-defined (BackwardFlat -> flat-forward beyond last node).
    curve->enableExtrapolation();

    // process pieces
    DayCounter dc = Actual365Fixed();
    Date exercise(15, June, 2024);

    Handle<Quote> spot(ext::shared_ptr<Quote>(new SimpleQuote(100.0)));
    Handle<YieldTermStructure> rfHandle(curve);
    Handle<YieldTermStructure> divHandle(
        ext::shared_ptr<YieldTermStructure>(new FlatForward(today, 0.0, dc)));
    Handle<BlackVolTermStructure> volHandle(
        ext::shared_ptr<BlackVolTermStructure>(new BlackConstantVol(today, cal, 0.20, dc)));

    ext::shared_ptr<BlackScholesMertonProcess> proc(
        new BlackScholesMertonProcess(spot, divHandle, rfHandle, volHandle));

    ext::shared_ptr<StrikedTypePayoff> payoff(new PlainVanillaPayoff(Option::Call, 100.0));
    ext::shared_ptr<Exercise> exer(new EuropeanExercise(exercise));
    EuropeanOption opt(payoff, exer);
    opt.setPricingEngine(ext::shared_ptr<PricingEngine>(new AnalyticEuropeanEngine(proc)));

    std::cout << std::fixed << std::setprecision(6);
    std::cout << "npv=" << opt.NPV() << "\n";
    std::cout << "delta=" << opt.delta() << "\n";
    std::cout << "vega=" << opt.vega() << "\n";
    return 0;
}
