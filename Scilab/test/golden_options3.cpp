// Independent native-QuantLib reference for t_options3.sce.
// Exercises the Size-ctor engine path re-enabled in Phase-2b-2:
//   (a) a barrier option priced with a BINOMIAL engine taking `Size steps` (steps=200);
//   (b) a vanilla European option priced with an FD engine taking `Size tGrid, xGrid`
//       (FdBlackScholesVanillaEngine, tGrid=100, xGrid=100).
// Same flat Black-Scholes scenario as t_european / t_options2:
//   S=100, K=100, r=5% (Act/365, cont), q=0%, vol=20%, eval 2026-06-04,
//   exercise 2027-06-04 (T=1.0).
// Build (Homebrew QuantLib 1.42.1):
//   clang++ -std=c++17 -I/opt/homebrew/include golden_options3.cpp \
//     -L/opt/homebrew/lib -lQuantLib -o /tmp/golden_options3 && /tmp/golden_options3
#include <ql/quantlib.hpp>
#include <iostream>
#include <iomanip>
using namespace QuantLib;

int main() {
    Date today(4, June, 2026), exercise(4, June, 2027);
    Settings::instance().evaluationDate() = today;
    DayCounter dc = Actual365Fixed();
    Calendar cal = TARGET();

    auto spot = ext::make_shared<SimpleQuote>(100.0);
    Handle<Quote> hSpot(spot);
    Handle<YieldTermStructure> hRTS(ext::make_shared<FlatForward>(today, 0.05, dc));
    Handle<YieldTermStructure> hQTS(ext::make_shared<FlatForward>(today, 0.00, dc));
    Handle<BlackVolTermStructure> hVol(
        ext::make_shared<BlackConstantVol>(today, cal, 0.20, dc));
    auto proc = ext::make_shared<BlackScholesMertonProcess>(hSpot, hQTS, hRTS, hVol);
    auto exer = ext::make_shared<EuropeanExercise>(exercise);

    std::cout << std::fixed << std::setprecision(6);

    // (a) Barrier down-and-out call, H=90, rebate=0, priced with the
    //     Cox-Ross-Rubinstein BINOMIAL barrier engine, Size steps=200.
    {
        auto payoff = ext::make_shared<PlainVanillaPayoff>(Option::Call, 100.0);
        BarrierOption opt(Barrier::DownOut, 90.0, 0.0, payoff, exer);
        opt.setPricingEngine(
            ext::make_shared<
                BinomialBarrierEngine<CoxRossRubinstein,
                                      DiscretizedDermanKaniBarrierOption> >(proc, 200));
        std::cout << "barrier_downout_call_binomialCRR200=" << opt.NPV() << "\n";
    }

    // (b) Vanilla European call, K=100, priced with the FD Black-Scholes engine,
    //     Size tGrid=100, Size xGrid=100.
    {
        auto payoff = ext::make_shared<PlainVanillaPayoff>(Option::Call, 100.0);
        VanillaOption opt(payoff, exer);
        opt.setPricingEngine(
            ext::make_shared<FdBlackScholesVanillaEngine>(proc, 100, 100));
        std::cout << "european_call_fd_100x100=" << opt.NPV() << "\n";
    }
    return 0;
}
