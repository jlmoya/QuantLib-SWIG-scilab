// C++ golden for the inflation / spread-curve / fitted-curve / Monte-Carlo / discrete-Asian
// + Cliquet smoke test (t_inflation_mc).  Mirrors EXACTLY what test/t_inflation_mc.sce does
// from Scilab against the generated libsciquantlib, and is linked against the SAME Homebrew
// QuantLib 1.42.x the Scilab backend links (/opt/homebrew/lib/libQuantLib.dylib).
//
// Build:
//   clang++ -std=c++17 -I/opt/homebrew/include golden_inflation_mc.cpp \
//           -o /tmp/golden_inflation_mc -L/opt/homebrew/lib -lQuantLib -Wl,-rpath,/opt/homebrew/lib
//
// Common scenario: eval date 2026-06-04, Actual365Fixed, TARGET calendar.
#include <ql/quantlib.hpp>
#include <iostream>
#include <iomanip>

using namespace QuantLib;

int main() {
    DayCounter dc = Actual365Fixed();
    Calendar cal = TARGET();
    Date today(4, June, 2026);
    Settings::instance().evaluationDate() = today;
    BigInteger s0 = today.serialNumber();

    std::cout << std::fixed << std::setprecision(6);

    // ============================================================ SPREAD DISCOUNT CURVE
    // A base flat-forward curve (3% continuous) with an interpolated spread expressed as
    // discount factors over [t0,+1y,+2y,+3y]; query the spread-discount at a +1.5y mid-point.
    {
        Handle<YieldTermStructure> base(
            ext::make_shared<FlatForward>(today, 0.03, dc));
        std::vector<Date> dates;
        dates.push_back(Date(s0));
        dates.push_back(Date(s0 + 365));
        dates.push_back(Date(s0 + 730));
        dates.push_back(Date(s0 + 1095));
        std::vector<DiscountFactor> dfs;
        dfs.push_back(1.0); dfs.push_back(0.990); dfs.push_back(0.985); dfs.push_back(0.980);
        InterpolatedSpreadDiscountCurve<LogLinear> sc(base, dates, dfs);
        Date dMid(s0 + 547);
        std::cout << "spread_disc_node=" << sc.discount(Date(s0 + 365)) << "\n";
        std::cout << "spread_disc_mid="  << sc.discount(dMid) << "\n";
    }

    // ============================================================ FITTED BOND DISCOUNT CURVE
    // Three fixed-rate bond helpers (1y/2y/3y, 4% annual coupon, clean prices) fitted with
    // exponential splines; query the fitted discount at +1y and +2y.
    {
        std::vector<ext::shared_ptr<BondHelper> > helpers;
        Real faceAmount = 100.0;
        Size settlementDays = 0;
        // a small helper-builder lambda mirroring the Scilab calls
        struct B { Real price; int years; Rate coupon; };
        B bs[3] = { {100.5, 1, 0.040}, {101.0, 2, 0.040}, {101.5, 3, 0.040} };
        for (int i = 0; i < 3; ++i) {
            Date maturity(s0 + 365 * bs[i].years);
            Schedule sched(today, maturity, Period(Annual), cal,
                           Unadjusted, Unadjusted, DateGeneration::Backward, false);
            std::vector<Rate> coupons(1, bs[i].coupon);
            Handle<Quote> q(ext::make_shared<SimpleQuote>(bs[i].price));
            helpers.push_back(ext::make_shared<FixedRateBondHelper>(
                q, settlementDays, faceAmount, sched, coupons, dc));
        }
        ExponentialSplinesFitting fitting(true);
        FittedBondDiscountCurve fbc(settlementDays, cal, helpers, dc, fitting,
                                    1.0e-10, 10000);
        std::cout << "fitted_disc_1y=" << fbc.discount(Date(s0 + 365)) << "\n";
        std::cout << "fitted_disc_2y=" << fbc.discount(Date(s0 + 730)) << "\n";
        // (numberOfIterations() is an optimizer artifact -- intentionally NOT pinned.)
    }

    // ============================================================ INFLATION INDEX + ZERO CURVE
    // USCPI: add a past monthly fixing then read it back.  A flat-ish InterpolatedZero-
    // InflationCurve (Linear) over [+0,+1y,+2y,+3y] at 2.5%/2.6%/2.7%/2.8%, query zeroRate.
    {
        ext::shared_ptr<USCPI> cpi = ext::make_shared<USCPI>();
        // USCPI is a monthly index; add a fixing for the start-of-month observation date.
        Date fixDate(1, March, 2026);
        cpi->addFixing(fixDate, 310.0, true);   // forceOverwrite to be safe
        std::cout << "cpi_fixing=" << cpi->fixing(fixDate) << "\n";

        std::vector<Date> idates;
        idates.push_back(Date(s0));
        idates.push_back(Date(s0 + 365));
        idates.push_back(Date(s0 + 730));
        idates.push_back(Date(s0 + 1095));
        std::vector<Rate> irates;
        irates.push_back(0.025); irates.push_back(0.026);
        irates.push_back(0.027); irates.push_back(0.028);
        InterpolatedZeroInflationCurve<Linear> zic(
            today, idates, irates, Monthly, dc);
        Date qd(s0 + 547);
        std::cout << "infl_zero_node=" << zic.zeroRate(Date(s0 + 365)) << "\n";
        std::cout << "infl_zero_mid="  << zic.zeroRate(qd) << "\n";
    }

    // ============================================================ DISCRETE-AVERAGING ASIAN
    // Geometric discrete-average price Asian call under Black-Scholes, 4 monthly fixings,
    // priced with the analytic discrete geometric average price engine.
    {
        ext::shared_ptr<SimpleQuote> spot(ext::make_shared<SimpleQuote>(100.0));
        Handle<Quote> hSpot(spot);
        Handle<YieldTermStructure> rTS(ext::make_shared<FlatForward>(today, 0.05, dc));
        Handle<YieldTermStructure> qTS(ext::make_shared<FlatForward>(today, 0.00, dc));
        Handle<BlackVolTermStructure> vTS(
            ext::make_shared<BlackConstantVol>(today, cal, 0.20, dc));
        ext::shared_ptr<BlackScholesMertonProcess> proc(
            ext::make_shared<BlackScholesMertonProcess>(hSpot, qTS, rTS, vTS));

        std::vector<Date> fixingDates;
        for (int k = 1; k <= 4; ++k)
            fixingDates.push_back(Date(s0 + 91 * k));   // ~quarterly out to ~1y
        ext::shared_ptr<StrikedTypePayoff> payoff(
            ext::make_shared<PlainVanillaPayoff>(Option::Call, 100.0));
        ext::shared_ptr<Exercise> exercise(
            ext::make_shared<EuropeanExercise>(Date(s0 + 365)));

        DiscreteAveragingAsianOption asian(Average::Geometric, 0.0, 0,
                                           fixingDates, payoff, exercise);
        asian.setPricingEngine(
            ext::make_shared<AnalyticDiscreteGeometricAveragePriceAsianEngine>(proc));
        std::cout << "asian_npv=" << asian.NPV() << "\n";

        // ===================================================== CLIQUET
        // Cliquet (forward-start ratchet) call, percentage strike (moneyness 1.0),
        // reset dates quarterly, priced with the analytic cliquet engine.
        std::vector<Date> resetDates;
        for (int k = 1; k <= 3; ++k)
            resetDates.push_back(Date(s0 + 91 * k));
        ext::shared_ptr<PercentageStrikePayoff> pctPayoff(
            ext::make_shared<PercentageStrikePayoff>(Option::Call, 1.0));
        ext::shared_ptr<EuropeanExercise> cliqExercise(
            ext::make_shared<EuropeanExercise>(Date(s0 + 365)));
        CliquetOption cliquet(pctPayoff, cliqExercise, resetDates);
        cliquet.setPricingEngine(ext::make_shared<AnalyticCliquetEngine>(proc));
        std::cout << "cliquet_npv=" << cliquet.NPV() << "\n";
    }

    // ============================================================ MONTE-CARLO TOOLS
    // BrownianBridge(steps) size; getCovariance(vols, correlations) -> covariance matrix.
    {
        BrownianBridge bb(4);
        std::cout << "bb_size=" << bb.size() << "\n";

        Array vols(2);
        vols[0] = 0.20; vols[1] = 0.30;
        Matrix correl(2, 2);
        correl[0][0] = 1.0; correl[0][1] = 0.5;
        correl[1][0] = 0.5; correl[1][1] = 1.0;
        Matrix cov = getCovariance(vols.begin(), vols.end(), correl);
        std::cout << "cov_00=" << cov[0][0] << "\n";
        std::cout << "cov_01=" << cov[0][1] << "\n";
        std::cout << "cov_11=" << cov[1][1] << "\n";
    }

    return 0;
}
