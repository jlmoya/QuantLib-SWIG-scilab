// C++ golden for the bootstrapped-curve smoke test (t_curve): bootstrap a
// PiecewiseFlatForward from five deposit rate helpers and query it, mirroring exactly
// what test/t_curve.sce does from Scilab against the generated libsciquantlib. Linked
// against the SAME Homebrew QuantLib the Scilab backend links.
//
// Written to close a gap: t_curve and t_european were the only two Scilab tests with no
// native reference at all, so their expected/*.out had nothing independent to verify
// them against. test/equivalence.sh now compares every test against a live C++ run.
//
// Build (equivalence.sh does this automatically, at setprecision(17)):
//   clang++ -std=c++17 -I/opt/homebrew/include golden_curve.cpp -o /tmp/golden_curve \
//           -L/opt/homebrew/lib -lQuantLib -Wl,-rpath,/opt/homebrew/lib
//
// Scenario (eval date 2023-06-15, Actual360, TARGET, 2 settlement days):
//   deposits 1m 4.581%, 2m 4.573%, 3m 4.557%, 6m 4.496%, 9m 4.490%
//   queried at settlement+90 and settlement+180 calendar days (serial arithmetic, to
//   match the Scilab side exactly rather than via a Period).
#include <ql/quantlib.hpp>
#include <iostream>
#include <iomanip>

using namespace QuantLib;

namespace {
ext::shared_ptr<RateHelper> dep(Rate percent, Integer months,
                                Natural settlementDays, const Calendar& cal,
                                const DayCounter& dc) {
    return ext::make_shared<DepositRateHelper>(
        Handle<Quote>(ext::make_shared<SimpleQuote>(percent / 100.0)),
        Period(months, Months), settlementDays, cal,
        ModifiedFollowing, false, dc);
}
}  // namespace

int main() {
    const Natural settlementDays = 2;
    const Date today(15, June, 2023);
    Settings::instance().evaluationDate() = today;

    const DayCounter dc = Actual360();
    const Calendar cal = TARGET();
    const Date settlement = cal.advance(today, settlementDays, Days);

    std::vector<ext::shared_ptr<RateHelper> > helpers;
    helpers.push_back(dep(4.581, 1, settlementDays, cal, dc));
    helpers.push_back(dep(4.573, 2, settlementDays, cal, dc));
    helpers.push_back(dep(4.557, 3, settlementDays, cal, dc));
    helpers.push_back(dep(4.496, 6, settlementDays, cal, dc));
    helpers.push_back(dep(4.490, 9, settlementDays, cal, dc));

    PiecewiseYieldCurve<ForwardRate, BackwardFlat> curve(settlement, helpers, dc);

    const BigInteger s0 = settlement.serialNumber();
    const Date d3m(s0 + 90);
    const Date d6m(s0 + 180);

    std::cout << std::fixed << std::setprecision(6);
    std::cout << "disc3m=" << curve.discount(d3m) << "\n";
    std::cout << "disc6m=" << curve.discount(d6m) << "\n";
    std::cout << "zero3m=" << curve.zeroRate(d3m, dc, Continuous, Annual).rate() << "\n";
    std::cout << "zero6m=" << curve.zeroRate(d6m, dc, Continuous, Annual).rate() << "\n";
    return 0;
}
