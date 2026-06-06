// C++ golden for the CALIBRATION + CURVE-INTROSPECTION batch (container method
// args/returns).  Linked against the SAME Homebrew QuantLib 1.42.x that
// quantlib-swig/Scilab/build.sh links the Scilab backend against
// (/opt/homebrew/lib/libQuantLib.dylib).
//
// Mirrors test/t_calibration.sce EXACTLY (same inputs, same printed quantities, same
// formatting) so every value printed by the Scilab smoke test can be diffed against the
// genuine QuantLib computation.  No value in t_calibration.sce is pinned by hand.
//
// Build:
//   clang++ -std=c++17 -I/opt/homebrew/include golden_calibration.cpp \
//     -L/opt/homebrew/lib -lQuantLib -Wl,-rpath,/opt/homebrew/lib -o /tmp/golden_calibration
//   /tmp/golden_calibration
//
// (a) Calibrate a HullWhite short-rate model to TWO co-terminal SwaptionHelpers (flat
//     vol, JamshidianSwaptionEngine, LevenbergMarquardt + EndCriteria) -- the optimizer
//     fit is entirely internal to QuantLib (no callback), reached from Scilab through the
//     self-ful gateway CalibratedModel_calibrate(model, list(h1,h2), method, endCriteria).
// (b) Read an InterpolatedZeroCurve's times()/data() (std::vector<Time>/<Real> method
//     returns -> Scilab row vectors via the vec-return path).
#include <ql/quantlib.hpp>
#include <iostream>
#include <iomanip>

using namespace QuantLib;

int main() {
    std::cout << std::fixed << std::setprecision(8);

    Calendar cal = TARGET();
    DayCounter dc = Actual365Fixed();

    Date evalDate = cal.adjust(Date(15, February, 2002));
    Settings::instance().evaluationDate() = evalDate;

    Handle<YieldTermStructure> h(
        ext::shared_ptr<YieldTermStructure>(
            new FlatForward(2, cal, 0.04875825, dc)));

    std::cout << "RESULT-BEGIN\n";

    // ---- (a) HullWhite calibration to two swaption helpers --------------------
    ext::shared_ptr<HullWhite> hw(new HullWhite(h));   // default a=0.1, sigma=0.01
    ext::shared_ptr<PricingEngine> jeng(new JamshidianSwaptionEngine(hw, h));
    ext::shared_ptr<IborIndex> idx(new Euribor6M(h));

    // Two co-terminal swaptions (1y-into-4y and 2y-into-3y), flat Black vol 0.1148.
    std::vector<ext::shared_ptr<CalibrationHelper> > helpers;
    {
        Handle<Quote> volq(ext::shared_ptr<Quote>(new SimpleQuote(0.1148)));
        ext::shared_ptr<SwaptionHelper> sh1(new SwaptionHelper(
            Period(1, Years), Period(4, Years), volq, idx,
            Period(1, Years), dc, dc, h,
            BlackCalibrationHelper::RelativePriceError));
        sh1->setPricingEngine(jeng);
        helpers.push_back(sh1);
    }
    {
        Handle<Quote> volq(ext::shared_ptr<Quote>(new SimpleQuote(0.1148)));
        ext::shared_ptr<SwaptionHelper> sh2(new SwaptionHelper(
            Period(2, Years), Period(3, Years), volq, idx,
            Period(1, Years), dc, dc, h,
            BlackCalibrationHelper::RelativePriceError));
        sh2->setPricingEngine(jeng);
        helpers.push_back(sh2);
    }

    LevenbergMarquardt om(1.0e-8, 1.0e-8, 1.0e-8);
    EndCriteria ec(10000, 100, 1.0e-8, 1.0e-8, 1.0e-8);
    hw->calibrate(helpers, om, ec);

    Array p = hw->params();
    std::cout << "cal_nparams=" << p.size() << "\n";
    std::cout << "cal_a=" << p[0] << "\n";
    std::cout << "cal_sigma=" << p[1] << "\n";

    // ---- (b) InterpolatedZeroCurve times()/data() (vector method returns) ------
    // Explicit calendar dates (Feb 15 of 2002/2003/2004/2007) so the Scilab mirror can
    // build the identical list(new_Date(...)) without any Date+Period / calendar-adjust
    // semantics to match.
    std::vector<Date>   cdates;
    std::vector<Rate>   crates;
    cdates.push_back(Date(15, February, 2002)); crates.push_back(0.030);
    cdates.push_back(Date(15, February, 2003)); crates.push_back(0.035);
    cdates.push_back(Date(15, February, 2004)); crates.push_back(0.040);
    cdates.push_back(Date(15, February, 2007)); crates.push_back(0.050);
    ext::shared_ptr<ZeroCurve> zc(new InterpolatedZeroCurve<Linear>(cdates, crates, dc));

    std::vector<Time> zt = zc->times();
    std::vector<Real> zd = zc->data();
    std::cout << "zc_ntimes=" << zt.size() << "\n";
    std::cout << "zc_t1=" << zt[1] << "\n";
    std::cout << "zc_t3=" << zt[3] << "\n";
    std::cout << "zc_d0=" << zd[0] << "\n";
    std::cout << "zc_d3=" << zd[3] << "\n";

    std::cout << "RESULT-END\n";
    return 0;
}
