// Independent native-QuantLib reference for t_vol.sce.
// Exercises the Phase-2b-2 VOLATILITY batch (volatilities.i / localvolatilities.i /
// volatilitymodels.i / old_volatility.i), using CONCRETE vol objects (not Handles)
// for method dispatch where possible (the Handle<T> pointee-method path is a known
// backend gap).
//
// Common market: eval date 2026-06-04, Act/365 Fixed, TARGET calendar.
//
// Build (Homebrew QuantLib 1.42.1):
//   clang++ -std=c++17 -I/opt/homebrew/include golden_vol.cpp \
//     -L/opt/homebrew/lib -lQuantLib -o /tmp/golden_vol && /tmp/golden_vol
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

    // (1) BlackConstantVol: flat 20% lognormal Black vol.
    //     T = 1y maturity 2027-06-04, strike irrelevant for a flat surface.
    Date mat(4, June, 2027);
    BlackConstantVol bcv(today, cal, 0.20, dc);
    std::cout << "blackconstantvol_blackVol_T1_K100="
              << bcv.blackVol(mat, 100.0) << "\n";
    std::cout << "blackconstantvol_blackVariance_T1_K100="
              << bcv.blackVariance(mat, 100.0) << "\n";
    // forward vol between 1y and 2y (flat -> still 20%); forward variance.
    Date mat2(4, June, 2028);
    std::cout << "blackconstantvol_blackForwardVol_1y2y="
              << bcv.blackForwardVol(mat, mat2, 100.0) << "\n";

    // (2) ConstantOptionletVolatility: flat 25% caplet vol.
    ConstantOptionletVolatility cov(today, cal, Following, 0.25, dc);
    std::cout << "constantoptionletvol_volatility_T1_K3pct="
              << cov.volatility(mat, 0.03) << "\n";
    std::cout << "constantoptionletvol_blackVariance_T1_K3pct="
              << cov.blackVariance(mat, 0.03) << "\n";

    // (3) ConstantSwaptionVolatility: flat 18% swaption vol.
    //     volatility(optionDate, swapTenor, strike).
    ConstantSwaptionVolatility csv(today, cal, Following, 0.18, dc);
    std::cout << "constantswaptionvol_volatility_1y_5y_K4pct="
              << csv.volatility(mat, Period(5, Years), 0.04) << "\n";

    // (4) LocalConstantVol: flat 30% local vol.
    LocalConstantVol lcv(today, 0.30, dc);
    std::cout << "localconstantvol_localVol_T1_K100="
              << lcv.localVol(mat, 100.0) << "\n";

    // (5) LocalVolSurface built over a flat BlackConstantVol(22%) with flat r=5%,q=0%.
    //     For a CONSTANT Black vol with flat rates, the Dupire local vol equals the
    //     constant Black vol (22%) everywhere.
    Handle<Quote> spot(ext::make_shared<SimpleQuote>(100.0));
    Handle<YieldTermStructure> rTS(ext::make_shared<FlatForward>(today, 0.05, dc));
    Handle<YieldTermStructure> qTS(ext::make_shared<FlatForward>(today, 0.00, dc));
    Handle<BlackVolTermStructure> blackTS(
        ext::make_shared<BlackConstantVol>(today, cal, 0.22, dc));
    LocalVolSurface lvs(blackTS, rTS, qTS, 100.0);
    // evaluate a little forward in time (t=0 is degenerate for Dupire).
    std::cout << "localvolsurface_localVol_T0p5_K100="
              << lvs.localVol(0.5, 100.0, true) << "\n";

    // (6) FlatSmileSection: flat 21% smile at T=1y, atmLevel=100.
    FlatSmileSection fss(mat, 0.21, dc, today, 100.0);
    std::cout << "flatsmilesection_volatility_K100=" << fss.volatility(100.0) << "\n";
    std::cout << "flatsmilesection_variance_K100=" << fss.variance(100.0) << "\n";
    std::cout << "flatsmilesection_atmLevel=" << fss.atmLevel() << "\n";

    // (7) SabrSmileSection at T=1y, forward=100, params (alpha,beta,nu,rho).
    //     sabrParameters order is {alpha, beta, nu, rho}.
    std::vector<Real> sabrParams = {0.15, 0.5, 0.4, -0.3};
    SabrSmileSection sabr(mat, 100.0, sabrParams, today, dc);
    std::cout << "sabrsmilesection_alpha=" << sabr.alpha() << "\n";
    std::cout << "sabrsmilesection_beta=" << sabr.beta() << "\n";
    std::cout << "sabrsmilesection_nu=" << sabr.nu() << "\n";
    std::cout << "sabrsmilesection_rho=" << sabr.rho() << "\n";
    std::cout << "sabrsmilesection_volatility_K90=" << sabr.volatility(90.0) << "\n";
    std::cout << "sabrsmilesection_volatility_K110=" << sabr.volatility(110.0) << "\n";

    // (8) free function sabrVolatility(strike, forward, expiryTime, alpha,beta,nu,rho).
    std::cout << "sabrVolatility_free_K90="
              << sabrVolatility(90.0, 100.0, 1.0, 0.15, 0.5, 0.4, -0.3) << "\n";

    // (9) CapFloorTermVolCurve: vol curve over Period lengths (nodes at 1y/2y/3y).
    //     Queried via the Time overload volatility(Time, strike, extrapolate); the
    //     Period overload misroutes through the Scilab-OO overload set (reported gap),
    //     so the smoke test uses the (verified) Time overload at t = 2.005479 (the
    //     Act/365 year-fraction of the 2y node) -> the 0.22 node value.
    std::vector<Period> lengths = {Period(1, Years), Period(2, Years), Period(3, Years)};
    std::vector<Volatility> vols = {0.20, 0.22, 0.24};
    CapFloorTermVolCurve cftvc(today, cal, Following, lengths, vols, dc);
    std::cout << "capfloortermvolcurve_volatility_t2y_K3pct="
              << cftvc.volatility(2.005479, 0.03, true) << "\n";

    return 0;
}
