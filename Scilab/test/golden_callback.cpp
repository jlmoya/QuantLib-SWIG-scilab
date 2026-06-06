// C++ golden for the Scilab-function CALLBACK batch (1-D solvers + integrators).
// Linked against the SAME Homebrew QuantLib 1.42.x that quantlib-swig/Scilab/build.sh
// links the Scilab backend against (/opt/homebrew/lib/libQuantLib.dylib).
//
// Mirrors test/t_callback.sce EXACTLY (same functions, same inputs, same printed
// quantities, same formatting).  In Scilab the objective is a Scilab function passed
// BY NAME to C++ via scilaboo::ScilabRealFunction; here it is the equivalent native
// C++ lambda/std::function.  Every value printed by t_callback.sce is produced here
// and copied into expected/t_callback.out.  All targets are analytic:
//
//   Brent/Bisection/FalsePosition/Ridder/Secant solve x^2 - S = 0 on [0,4]:
//      S=2 -> sqrt(2)=1.41421356 ; S=5 -> sqrt(5)=2.23606798  (all 5 solvers agree)
//   SimpsonIntegral  of x^2 on [0,1]            = 1/3 = 0.33333333
//   SimpsonIntegral  of x^2 on [0,3]            = 9   = 9.00000000
//   GaussKronrodAdaptive of sin(x) on [0,pi]    = 2   = 2.00000000
//   GaussKronrodAdaptive of exp(x) on [0,1]     = e-1 = 1.71828183
//
// Build (manual; the harness diffs Scilab output vs the baked expected/ file):
//   clang++ -std=c++17 -I/opt/homebrew/include golden_callback.cpp \
//       -L/opt/homebrew/lib -lQuantLib -o /tmp/golden_callback && /tmp/golden_callback
#include <ql/quantlib.hpp>
#include <cmath>
#include <functional>
#include <iostream>
#include <iomanip>

using namespace QuantLib;

template <class Solver>
static Real rootOf(Real S) {
    Solver s;
    std::function<Real(Real)> f = [S](Real x){ return x*x - S; };
    return s.solve(f, 1e-12, 1.0, 0.0, 4.0);
}

int main() {
    std::cout << std::fixed << std::setprecision(8);
    std::cout << "RESULT-BEGIN\n";

    // 1-D root solvers on x^2 - S = 0, S = 2 and S = 5.
    std::cout << "brent_sqrt2="         << rootOf<Brent>(2.0)         << "\n";
    std::cout << "bisection_sqrt2="     << rootOf<Bisection>(2.0)     << "\n";
    std::cout << "falseposition_sqrt2=" << rootOf<FalsePosition>(2.0) << "\n";
    std::cout << "ridder_sqrt2="        << rootOf<Ridder>(2.0)        << "\n";
    std::cout << "secant_sqrt2="        << rootOf<Secant>(2.0)        << "\n";
    std::cout << "brent_sqrt5="         << rootOf<Brent>(5.0)         << "\n";

    // Integrators.
    std::function<Real(Real)> sq  = [](Real x){ return x*x; };
    std::function<Real(Real)> sn  = [](Real x){ return std::sin(x); };
    std::function<Real(Real)> ex  = [](Real x){ return std::exp(x); };

    SimpsonIntegral simp(1e-10, 1000);
    std::cout << "simpson_x2_01=" << simp(sq, 0.0, 1.0) << "\n";   // 1/3
    std::cout << "simpson_x2_03=" << simp(sq, 0.0, 3.0) << "\n";   // 9

    GaussKronrodAdaptive gk(1e-10, 1000);
    std::cout << "gk_sin_0pi="  << gk(sn, 0.0, M_PI) << "\n";      // 2
    std::cout << "gk_exp_01="   << gk(ex, 0.0, 1.0)  << "\n";      // e-1

    std::cout << "RESULT-END\n";
    return 0;
}
