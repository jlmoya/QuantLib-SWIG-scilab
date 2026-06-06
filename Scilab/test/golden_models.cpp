// C++ golden for the MODEL batch (parameter / calibratedmodel / shortratemodels /
// calibrationhelpers / gaussian1dmodel / lmm / slv).  Linked against the SAME Homebrew
// QuantLib 1.42.x that quantlib-swig/Scilab/build.sh links the Scilab backend against
// (/opt/homebrew/lib/libQuantLib.dylib).
//
// Mirrors test/t_models.sce EXACTLY (same inputs, same printed quantities, same
// formatting) so every value printed by the Scilab smoke test can be diffed against the
// genuine QuantLib computation.  No value in t_models.sce is pinned by hand.
//
// Build:
//   clang++ -std=c++17 -I/opt/homebrew/include golden_models.cpp \
//     -L/opt/homebrew/lib -lQuantLib -Wl,-rpath,/opt/homebrew/lib -o /tmp/golden_models
//   /tmp/golden_models
#include <ql/quantlib.hpp>
#include <iostream>
#include <iomanip>

using namespace QuantLib;

int main() {
    std::cout << std::fixed;

    Calendar cal = TARGET();
    DayCounter dc = Actual365Fixed();

    Date evalDate = cal.adjust(Date(15, February, 2002));
    Settings::instance().evaluationDate() = evalDate;

    Handle<YieldTermStructure> h(
        ext::shared_ptr<YieldTermStructure>(
            new FlatForward(2, cal, 0.04875825, dc)));

    std::cout << "RESULT-BEGIN\n";

    // ---- HullWhite(yts, a, sigma) -----------------------------------------
    ext::shared_ptr<HullWhite> hw(new HullWhite(h, 0.05, 0.01));
    Array hwp = hw->params();
    std::cout << std::setprecision(8);
    std::cout << "hw_a=" << hwp[0] << "\n";
    std::cout << "hw_sigma=" << hwp[1] << "\n";
    std::cout << "hw_discountBond=" << hw->discountBond(1.0, 5.0, 0.03) << "\n";
    std::cout << "hw_discount=" << hw->discount(2.0) << "\n";
    std::cout << "hw_convexityBias=" << HullWhite::convexityBias(98.0, 0.25, 0.5, 0.01, 0.05) << "\n";

    // ---- Vasicek(r0, a, b, sigma, lambda) ---------------------------------
    ext::shared_ptr<Vasicek> va(new Vasicek(0.03, 0.1, 0.05, 0.01, 0.0));
    Array vap = va->params();
    std::cout << "va_nparams=" << vap.size() << "\n";
    std::cout << "va_a=" << vap[0] << "\n";
    std::cout << "va_b=" << vap[1] << "\n";
    std::cout << "va_discountBond=" << va->discountBond(1.0, 5.0, 0.03) << "\n";

    // ---- G2(yts, a, sigma, b, eta, rho) -----------------------------------
    ext::shared_ptr<G2> g2(new G2(h, 0.1, 0.01, 0.1, 0.01, -0.75));
    Array g2p = g2->params();
    std::cout << "g2_nparams=" << g2p.size() << "\n";
    std::cout << "g2_rho=" << g2p[4] << "\n";
    std::cout << "g2_discount=" << g2->discount(3.0) << "\n";

    // ---- ConstantParameter(value, NoConstraint) ---------------------------
    ConstantParameter cp(0.123, NoConstraint());
    std::cout << "cp_size=" << cp.size() << "\n";
    std::cout << "cp_value=" << cp.params()[0] << "\n";

    // ---- CalibrationHelper: SwaptionHelper marketValue (helper wiring) -----
    // Build a 1y-into-4y co-terminal swaption helper, price with
    // JamshidianSwaptionEngine(HullWhite) -- exercises the helper + engine end to end.
    ext::shared_ptr<IborIndex> idx(new Euribor6M(h));
    ext::shared_ptr<PricingEngine> jeng(new JamshidianSwaptionEngine(hw, h));
    Handle<Quote> volq(ext::shared_ptr<Quote>(new SimpleQuote(0.1148)));
    ext::shared_ptr<SwaptionHelper> sh(new SwaptionHelper(
        Period(1, Years), Period(4, Years), volq, idx,
        Period(1, Years), dc, dc, h,
        BlackCalibrationHelper::RelativePriceError));
    sh->setPricingEngine(jeng);
    std::cout << "sh_market=" << sh->marketValue() << "\n";
    std::cout << "sh_black=" << sh->blackPrice(0.1148) << "\n";

    // ---- Gsr (Gaussian1d) -------------------------------------------------
    // One vol step date, single vol + reversion -> 1 vol param + 1 reversion param.
    std::vector<Date> volsteps;
    volsteps.push_back(Date(15, February, 2004));
    std::vector<Handle<Quote> > vols;
    vols.push_back(Handle<Quote>(ext::shared_ptr<Quote>(new SimpleQuote(0.01))));
    vols.push_back(Handle<Quote>(ext::shared_ptr<Quote>(new SimpleQuote(0.01))));
    std::vector<Handle<Quote> > revs;
    revs.push_back(Handle<Quote>(ext::shared_ptr<Quote>(new SimpleQuote(0.01))));
    ext::shared_ptr<Gsr> gsr(new Gsr(h, volsteps, vols, revs, 60.0));
    std::cout << "gsr_nparams=" << gsr->params().size() << "\n";
    Array gsrvol = gsr->volatility();
    std::cout << "gsr_vol0=" << gsrvol[0] << "\n";
    // zerobond(T) from the model (deterministic at y=0)
    std::cout << "gsr_zerobond=" << gsr->zerobond(5.0, 0.0, 0.0) << "\n";

    // ---- LMM: AbcdMathFunction / AbcdFunction (scalar surface) ------------
    AbcdMathFunction abcd(0.1, 0.2, 0.3, 0.4);
    std::cout << "abcd_a=" << abcd.a() << "\n";
    std::cout << "abcd_deriv1=" << abcd.derivative(1.0) << "\n";
    std::cout << "abcd_primitive1=" << abcd.primitive(1.0) << "\n";
    std::cout << "abcd_defint=" << abcd.definiteIntegral(0.0, 1.0) << "\n";
    AbcdFunction af(-0.06, 0.17, 0.54, 0.17);
    std::cout << "af_longterm=" << af.longTermVolatility() << "\n";
    std::cout << "af_inst=" << af.instantaneousVolatility(1.0, 2.0) << "\n";

    // ---- LMM: LMMCurveState ----------------------------------------------
    std::vector<Time> rateTimes;
    rateTimes.push_back(1.0); rateTimes.push_back(2.0);
    rateTimes.push_back(3.0); rateTimes.push_back(4.0);
    LMMCurveState cs(rateTimes);
    std::vector<Rate> fwds;
    fwds.push_back(0.03); fwds.push_back(0.035); fwds.push_back(0.04);
    cs.setOnForwardRates(fwds);
    std::cout << "cs_nrates=" << cs.numberOfRates() << "\n";
    std::cout << "cs_fwd1=" << cs.forwardRate(1) << "\n";
    std::cout << "cs_swap=" << cs.swapRate(0, 3) << "\n";

    // ---- SLV: HestonSLVProcess size --------------------------------------
    // Heston process on the same curve + flat local vol; the SLV process is 2-D.
    Handle<Quote> s0(ext::shared_ptr<Quote>(new SimpleQuote(100.0)));
    Handle<YieldTermStructure> qts(
        ext::shared_ptr<YieldTermStructure>(new FlatForward(2, cal, 0.0, dc)));
    ext::shared_ptr<HestonProcess> hp(new HestonProcess(
        h, qts, s0, 0.04, 1.0, 0.04, 0.5, -0.5));
    ext::shared_ptr<LocalVolTermStructure> lv(
        new LocalConstantVol(evalDate, 0.2, dc));
    HestonSLVProcess slv(hp, lv, 1.0);
    std::cout << "slv_size=" << slv.size() << "\n";
    std::cout << "slv_factors=" << slv.factors() << "\n";

    std::cout << "RESULT-END\n";
    return 0;
}
