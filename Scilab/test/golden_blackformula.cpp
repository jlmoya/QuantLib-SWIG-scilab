// Independent native-QuantLib reference for t_blackformula.sce.
// Exercises the GLOBAL free functions from blackformula.i, now emitted as self-less
// Scilab gateways by the OO backend:
//   (a) blackFormula(Option::Type, strike, forward, stdDev, discount)
//   (b) bachelierBlackFormula(Option::Type, strike, forward, stdDev, discount)
//   (c) blackFormulaImpliedStdDev(Option::Type, strike, forward, blackPrice, discount)
//       -- round-trips (a): feeding the (a) price back must recover stdDev.
//   (d) blackFormulaCashItmProbability(Option::Type, strike, forward, stdDev)
//
// Scenario (no market objects needed -- these are closed-form helpers):
//   optionType = Call, strike = 100, forward = 100, stdDev = 0.20, discount = 0.95.
//
// Build (Homebrew QuantLib 1.42.1):
//   clang++ -std=c++17 -I/opt/homebrew/include golden_blackformula.cpp \
//     -L/opt/homebrew/lib -lQuantLib -o /tmp/golden_blackformula && /tmp/golden_blackformula
#include <ql/quantlib.hpp>
#include <iostream>
#include <iomanip>
using namespace QuantLib;

int main() {
    Option::Type type = Option::Call;
    Real strike = 100.0, forward = 100.0, stdDev = 0.20, discount = 0.95;

    std::cout << std::fixed << std::setprecision(6);

    Real bf = blackFormula(type, strike, forward, stdDev, discount);
    std::cout << "blackFormula_call=" << bf << "\n";

    Real bach = bachelierBlackFormula(type, strike, forward, stdDev, discount);
    std::cout << "bachelierBlackFormula_call=" << bach << "\n";

    // Round-trip: recover stdDev from the blackFormula price (discount the same).
    Real isd = blackFormulaImpliedStdDev(type, strike, forward, bf, discount);
    std::cout << "blackFormulaImpliedStdDev_call=" << isd << "\n";

    Real cashItm = blackFormulaCashItmProbability(type, strike, forward, stdDev);
    std::cout << "blackFormulaCashItmProbability_call=" << cashItm << "\n";

    return 0;
}
