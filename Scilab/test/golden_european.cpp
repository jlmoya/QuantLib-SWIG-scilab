// C++ golden for the analytic European-option smoke test (t_european): price a
// one-year ATM call under Black-Scholes-Merton and read back every Greek, mirroring
// exactly what test/t_european.sce does from Scilab against the generated
// libsciquantlib. Linked against the SAME Homebrew QuantLib the Scilab backend links
// (/opt/homebrew/lib/libQuantLib.dylib).
//
// Written to close a gap: t_european and t_curve were the only two Scilab tests with no
// native reference at all, so their expected/*.out had nothing independent to verify
// them against. test/equivalence.sh now compares every test against a live C++ run.
//
// Build (equivalence.sh does this automatically, at setprecision(17)):
//   clang++ -std=c++17 -I/opt/homebrew/include golden_european.cpp -o /tmp/golden_european \
//           -L/opt/homebrew/lib -lQuantLib -Wl,-rpath,/opt/homebrew/lib
//
// Scenario (eval date 2026-06-04, exercise 2027-06-04, Actual365Fixed, TARGET):
//   spot 100, r 5%, q 0%, vol 20%, plain-vanilla call struck at 100.
#include <ql/quantlib.hpp>
#include <iostream>
#include <iomanip>

using namespace QuantLib;

int main() {
    const Date today(4, June, 2026);
    const Date exercise(4, June, 2027);
    Settings::instance().evaluationDate() = today;

    const DayCounter dc = Actual365Fixed();
    const Calendar cal = TARGET();

    auto spot = ext::make_shared<SimpleQuote>(100.0);
    auto rTS  = ext::make_shared<FlatForward>(today, 0.05, dc);
    auto qTS  = ext::make_shared<FlatForward>(today, 0.00, dc);
    auto vol  = ext::make_shared<BlackConstantVol>(today, cal, 0.20, dc);

    auto proc = ext::make_shared<BlackScholesMertonProcess>(
        Handle<Quote>(spot),
        Handle<YieldTermStructure>(qTS),
        Handle<YieldTermStructure>(rTS),
        Handle<BlackVolTermStructure>(vol));

    auto payoff = ext::make_shared<PlainVanillaPayoff>(Option::Call, 100.0);
    auto exer   = ext::make_shared<EuropeanExercise>(exercise);

    EuropeanOption opt(payoff, exer);
    opt.setPricingEngine(ext::make_shared<AnalyticEuropeanEngine>(proc));

    std::cout << std::fixed << std::setprecision(6);
    std::cout << "npv="   << opt.NPV()   << "\n";
    std::cout << "delta=" << opt.delta() << "\n";
    std::cout << "gamma=" << opt.gamma() << "\n";
    std::cout << "vega="  << opt.vega()  << "\n";
    std::cout << "theta=" << opt.theta() << "\n";
    std::cout << "rho="   << opt.rho()   << "\n";
    return 0;
}
