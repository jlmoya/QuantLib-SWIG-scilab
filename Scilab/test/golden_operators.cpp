// C++ golden for the operator()->.call backend capability (the value/pricing-spine
// operations that were previously unreachable because the OO backend skipped C++
// operators).  Linked against the SAME Homebrew QuantLib 1.42.x that
// quantlib-swig/Scilab/build.sh links the Scilab backend against
// (/opt/homebrew/lib/libQuantLib.dylib).
//
// Mirrors test/t_operators.sce EXACTLY (same inputs, same printed quantities, same
// formatting) so every value the Scilab smoke test prints can be diffed against the
// genuine QuantLib computation.  No value in t_operators.sce is pinned by hand; each
// one is produced here and copied into expected/t_operators.out.
//
// Scenario inputs:
//   CumulativeNormalDistribution()(0.0)         -> standard-normal CDF at 0   (= 0.5)
//   CumulativeNormalDistribution()(1.0)         -> CDF at 1                    (~0.841345)
//   NormalDistribution()(0.0)                   -> standard-normal PDF at 0    (~0.398942)
//   CubicNaturalSpline on x=[1,2,3,4], y=[1,4,9,16], value at 2.5 (operator()) (= 6.5625)
//   PlainVanillaPayoff(Call, K=100)(price=120)  -> max(120-100,0)             (= 20)
//   PlainVanillaPayoff(Call, K=100)(price=80)   -> max(80-100,0)              (= 0)
//   PlainVanillaPayoff(Put,  K=100)(price=80)   -> max(100-80,0)              (= 20)
#include <ql/quantlib.hpp>
#include <iostream>
#include <iomanip>

using namespace QuantLib;

int main() {
    std::cout << std::fixed << std::setprecision(6);

    // --- distributions: operator() is the CDF / PDF VALUE (now .call in Scilab) ---
    CumulativeNormalDistribution cnd;
    std::cout << "cnd.call(0)=" << cnd(0.0) << "\n";
    std::cout << "cnd.call(1)=" << cnd(1.0) << "\n";
    NormalDistribution nd;
    std::cout << "nd.call(0)=" << nd(0.0) << "\n";

    // --- interpolation: operator() is the interpolated VALUE (now .call in Scilab) ---
    Array ix(4), iy(4);
    ix[0]=1; ix[1]=2; ix[2]=3; ix[3]=4;
    iy[0]=1; iy[1]=4; iy[2]=9; iy[3]=16;
    CubicNaturalSpline spline(ix.begin(), ix.end(), iy.begin());
    spline.enableExtrapolation();
    std::cout << "spl.call(2.5)=" << spline(2.5) << "\n";

    // --- payoff: operator()(price) is the payoff VALUE (now .call in Scilab) ---
    PlainVanillaPayoff callPayoff(Option::Call, 100.0);
    std::cout << "call.payoff(120)=" << callPayoff(120.0) << "\n";
    std::cout << "call.payoff(80)=" << callPayoff(80.0) << "\n";
    PlainVanillaPayoff putPayoff(Option::Put, 100.0);
    std::cout << "put.payoff(80)=" << putPayoff(80.0) << "\n";

    return 0;
}
