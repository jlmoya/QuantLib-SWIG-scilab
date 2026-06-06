// Independent native-QuantLib reference for t_volcube.sce.
// Exercises the Phase-2b-2 SWAP-INDEX + VOL-SURFACE/CUBE surface that became bindable
// once (a) SwapIndex/SwapSpreadIndex were un-ignored (the OO backend now recovers
// shared_ptr<Derived> ctor args via dynamic_cast through the stored hierarchy root) and
// (b) the OO %extend default-arg-overload param-retention fix landed (reduced overloads
// bind dropped defaulted args to their defaults), un-blocking BlackVarianceCurve/Surface,
// SwaptionVolatilityMatrix and the SABR swaption vol cube.
//
// Common market: eval date 2026-06-04, Act/365 Fixed, TARGET calendar.
//
// Build (Homebrew QuantLib 1.42.1):
//   clang++ -std=c++17 -I/opt/homebrew/include golden_volcube.cpp \
//     -L/opt/homebrew/lib -lQuantLib -o /tmp/golden_volcube && /tmp/golden_volcube
#include <ql/quantlib.hpp>
#include <iostream>
#include <iomanip>
using namespace QuantLib;

int main() {
    Date today(4, June, 2026);
    Settings::instance().evaluationDate() = today;
    DayCounter dc = Actual365Fixed();
    Calendar cal = TARGET();

    std::cout << std::fixed << std::setprecision(6);

    // ---- (1) SwapIndex: EuriborSwapIsdaFixA(2y) on a flat 3% forwarding curve -------
    //     SwapIndex's ctor takes an IborIndex + yield-curve handle (both supported).
    //     EuriborSwapIsdaFixA(tenor, forwarding) builds the underlying Euribor + ISDA
    //     fixed-leg conventions internally.  We read the index identity (fixingDays /
    //     family name / tenor) and a live forward swap rate via fixing(Date).
    Handle<YieldTermStructure> fwd(
        ext::make_shared<FlatForward>(today, 0.03, dc));
    ext::shared_ptr<SwapIndex> swapIdx =
        ext::make_shared<EuriborSwapIsdaFixA>(Period(2, Years), fwd);
    std::cout << "swapindex_fixingDays=" << (int)swapIdx->fixingDays() << "\n";
    std::cout << "swapindex_familyName=" << swapIdx->familyName() << "\n";
    std::cout << "swapindex_tenor_years=" << (int)swapIdx->tenor().length() << "\n";
    // forward 2y swap rate fixed on a valid future fixing date (2027-06-04 is a TARGET
    // business day).  Flat 3% fwd curve -> par swap rate ~3% modulo daycount/compounding.
    Date fixingDate(4, June, 2027);
    std::cout << "swapindex_forwardSwapRate_1y="
              << swapIdx->fixing(fixingDate, true) << "\n";

    // ---- (2) SwaptionVolatilityMatrix: 2x2 option/swap grid, flat-ish vols ----------
    //     Native ctor (refDate, cal, bdc, optionDates, swapTenors, Matrix vols, dc).
    //     Query volatility(optionDate, swapTenor, strike) at a grid node and a
    //     blackVariance.
    std::vector<Date> optionDates = { Date(4, June, 2027), Date(4, June, 2028) };
    std::vector<Period> swapTenors = { Period(1, Years), Period(5, Years) };
    Matrix vols(2, 2);
    vols[0][0] = 0.20; vols[0][1] = 0.18;
    vols[1][0] = 0.19; vols[1][1] = 0.17;
    SwaptionVolatilityMatrix svm(today, cal, Following, optionDates, swapTenors,
                                 vols, dc);
    std::cout << "swaptionvolmatrix_vol_node00="
              << svm.volatility(optionDates[0], swapTenors[0], 0.03) << "\n";
    std::cout << "swaptionvolmatrix_vol_node11="
              << svm.volatility(optionDates[1], swapTenors[1], 0.03) << "\n";
    std::cout << "swaptionvolmatrix_blackVariance_node00="
              << svm.blackVariance(optionDates[0], swapTenors[0], 0.03) << "\n";

    // ---- (3) BlackVarianceSurface: 2 expiries x 3 strikes, bilinear (default) -------
    //     %extend ctor (refDate, cal, dates, strikes, Matrix blackVols, dc [,...]); the
    //     trailing Extrapolation/interpolator defaults are bound by the OO backend.
    std::vector<Date> surfDates = { Date(4, June, 2027), Date(4, June, 2028) };
    std::vector<Real> strikes = { 90.0, 100.0, 110.0 };
    Matrix bvols(3, 2);            // rows = strikes, cols = dates
    bvols[0][0] = 0.22; bvols[0][1] = 0.21;
    bvols[1][0] = 0.20; bvols[1][1] = 0.19;
    bvols[2][0] = 0.18; bvols[2][1] = 0.17;
    BlackVarianceSurface bvs(today, cal, surfDates, strikes, bvols, dc);
    // query a node and an interpolated point.
    std::cout << "blackvariancesurface_blackVol_node_K100_T1="
              << bvs.blackVol(surfDates[0], 100.0) << "\n";
    std::cout << "blackvariancesurface_blackVol_K100_T1p5="
              << bvs.blackVol(1.5, 100.0, true) << "\n";
    std::cout << "blackvariancesurface_blackVariance_K90_T2="
              << bvs.blackVariance(surfDates[1], 90.0) << "\n";

    return 0;
}
