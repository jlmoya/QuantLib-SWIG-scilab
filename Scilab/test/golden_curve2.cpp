// C++ golden for the interpolated-curve smoke test (t_curve2): build the three
// interpolated yield curves directly from explicit (dates, values, dayCounter) and
// query them, mirroring exactly what test/t_curve2.sce does from Scilab against the
// generated libsciquantlib.  Linked against the SAME Homebrew QuantLib 1.42.x the
// Scilab backend links (/opt/homebrew/lib/libQuantLib.dylib).
//
// Build:
//   clang++ -std=c++17 -I/opt/homebrew/include golden_curve2.cpp -o /tmp/golden_curve2 \
//           -L/opt/homebrew/lib -lQuantLib -Wl,-rpath,/opt/homebrew/lib
//
// Scenario (eval date 2023-06-15, Actual365Fixed throughout):
//   nodes at t0=2023-06-15, +1y, +2y, +3y (calendar-day offsets via serial+365k)
//   ZeroCurve     : continuous/annual zero rates [0.030, 0.032, 0.035, 0.037]
//   DiscountCurve : discount factors [1.0, 0.97, 0.93, 0.88]  (LogLinear)
//   ForwardCurve  : instantaneous forwards [0.030, 0.033, 0.036, 0.038] (BackwardFlat)
// Queried at a node (+1y) and a mid-point (t0 + 547 days ~ 1.5y), continuous/annual.
#include <ql/quantlib.hpp>
#include <iostream>
#include <iomanip>

using namespace QuantLib;

int main() {
    DayCounter dc = Actual365Fixed();
    Date t0(15, June, 2023);
    Settings::instance().evaluationDate() = t0;

    BigInteger s0 = t0.serialNumber();
    std::vector<Date> dates;
    dates.push_back(Date(s0));            // t0
    dates.push_back(Date(s0 + 365));      // +1y
    dates.push_back(Date(s0 + 730));      // +2y
    dates.push_back(Date(s0 + 1095));     // +3y

    Date dNode(s0 + 365);                 // exactly the +1y node
    Date dMid(s0 + 547);                  // ~1.5y, between nodes 1 and 2

    std::cout << std::fixed << std::setprecision(6);

    // --- ZeroCurve (InterpolatedZeroCurve<Linear>) ---
    std::vector<Rate> zeros; zeros.push_back(0.030); zeros.push_back(0.032);
    zeros.push_back(0.035); zeros.push_back(0.037);
    ZeroCurve zc(dates, zeros, dc);
    std::cout << "zc_zero_node=" << zc.zeroRate(dNode, dc, Continuous, Annual).rate() << "\n";
    std::cout << "zc_zero_mid="  << zc.zeroRate(dMid,  dc, Continuous, Annual).rate() << "\n";
    std::cout << "zc_disc_node=" << zc.discount(dNode) << "\n";
    std::cout << "zc_disc_mid="  << zc.discount(dMid)  << "\n";

    // --- DiscountCurve (InterpolatedDiscountCurve<LogLinear>) ---
    std::vector<DiscountFactor> dfs; dfs.push_back(1.0); dfs.push_back(0.97);
    dfs.push_back(0.93); dfs.push_back(0.88);
    DiscountCurve dcurve(dates, dfs, dc);
    std::cout << "dc_disc_node=" << dcurve.discount(dNode) << "\n";
    std::cout << "dc_disc_mid="  << dcurve.discount(dMid)  << "\n";
    std::cout << "dc_zero_mid="  << dcurve.zeroRate(dMid, dc, Continuous, Annual).rate() << "\n";

    // --- ForwardCurve (InterpolatedForwardCurve<BackwardFlat>) ---
    std::vector<Rate> fwds; fwds.push_back(0.030); fwds.push_back(0.033);
    fwds.push_back(0.036); fwds.push_back(0.038);
    ForwardCurve fc(dates, fwds, dc);
    std::cout << "fc_disc_node=" << fc.discount(dNode) << "\n";
    std::cout << "fc_disc_mid="  << fc.discount(dMid)  << "\n";
    std::cout << "fc_fwd_mid="   << fc.forwardRate(dNode, dMid, dc, Continuous, Annual).rate() << "\n";

    return 0;
}
