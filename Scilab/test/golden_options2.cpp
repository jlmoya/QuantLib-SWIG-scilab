// Independent native-QuantLib reference for t_options2.sce.
// Same flat Black-Scholes scenario as t_european / t_options2:
//   S=100, K=100, r=5% (Act/365, cont), q=0%, vol=20%, eval 2026-06-04,
//   exercise 2027-06-04 (T=1.0).
// Build (Homebrew QuantLib 1.42.1):
//   clang++ -std=c++17 -I/opt/homebrew/include golden_options2.cpp \
//     -L/opt/homebrew/lib -lQuantLib -o /tmp/golden_options2 && /tmp/golden_options2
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

    // Barrier down-and-out call, H=90, rebate=0
    {
        auto payoff = ext::make_shared<PlainVanillaPayoff>(Option::Call, 100.0);
        BarrierOption opt(Barrier::DownOut, 90.0, 0.0, payoff, exer);
        opt.setPricingEngine(ext::make_shared<AnalyticBarrierEngine>(proc));
        std::cout << "barrier_downout_call=" << opt.NPV() << "\n";
    }
    // Double barrier knock-out call, lo=80, hi=120, rebate=0
    {
        auto payoff = ext::make_shared<PlainVanillaPayoff>(Option::Call, 100.0);
        DoubleBarrierOption opt(DoubleBarrier::KnockOut, 80.0, 120.0, 0.0, payoff, exer);
        opt.setPricingEngine(ext::make_shared<AnalyticDoubleBarrierEngine>(proc, 5));
        std::cout << "double_barrier_ko_call=" << opt.NPV() << "\n";
    }
    // Continuous fixed-strike lookback call, currentMinmax=100
    {
        auto payoff = ext::make_shared<PlainVanillaPayoff>(Option::Call, 100.0);
        ContinuousFixedLookbackOption opt(100.0, payoff, exer);
        opt.setPricingEngine(ext::make_shared<AnalyticContinuousFixedLookbackEngine>(proc));
        std::cout << "lookback_fixed_call=" << opt.NPV() << "\n";
    }
    // Continuous floating-strike lookback put, currentMinmax=100
    {
        auto payoff = ext::make_shared<FloatingTypePayoff>(Option::Put);
        ContinuousFloatingLookbackOption opt(100.0, payoff, exer);
        opt.setPricingEngine(ext::make_shared<AnalyticContinuousFloatingLookbackEngine>(proc));
        std::cout << "lookback_floating_put=" << opt.NPV() << "\n";
    }
    // Continuous geometric-average price Asian call
    {
        auto payoff = ext::make_shared<PlainVanillaPayoff>(Option::Call, 100.0);
        ContinuousAveragingAsianOption opt(Average::Geometric, payoff, exer);
        opt.setPricingEngine(
            ext::make_shared<AnalyticContinuousGeometricAveragePriceAsianEngine>(proc));
        std::cout << "asian_geom_cont_call=" << opt.NPV() << "\n";
    }
    // Basket (2-asset min) call priced with the Stulz engine, correlation 0.5
    {
        auto plain = ext::make_shared<PlainVanillaPayoff>(Option::Call, 100.0);
        auto minpay = ext::make_shared<MinBasketPayoff>(plain);
        BasketOption opt(minpay, exer);
        opt.setPricingEngine(ext::make_shared<StulzEngine>(proc, proc, 0.5));
        std::cout << "basket_min_call_stulz=" << opt.NPV() << "\n";
    }
    return 0;
}
