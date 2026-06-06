// C++ golden for t_volcube2.sce -- the SABR swaption VOL CUBE CONSTRUCTOR.
// Linked against the SAME Homebrew QuantLib 1.42.x that quantlib-swig/Scilab/build.sh
// links the Scilab backend against (/opt/homebrew/lib/libQuantLib.dylib).
//
// Mirrors test/t_volcube2.sce EXACTLY (same inputs, same printed quantities, same
// formatting) so every value printed by the Scilab smoke test is diffed against genuine
// QuantLib.  No value in t_volcube2.sce is pinned by hand; each is produced here and
// copied into expected/t_volcube2.out.
//
// What this cross-checks about the new backend capabilities (Phase-2b-2):
//   * std::vector<bool> CONSTRUCTOR arg ("vecbool"): SabrSwaptionVolatilityCube's
//     `isParameterFixed` flags arrive from a Scilab boolean row vector [%f %t %f %f].
//   * NESTED std::vector<std::vector<Handle<Quote>>> CONSTRUCTOR arg ("vecvecvalobj"):
//     the cube's `volSpreads` and `parametersGuess` vol-spread/SABR-guess matrices arrive
//     from a Scilab list-of-lists of QuoteHandle _EObj and are rebuilt by value.
//   * (already-supported) Handle<SwaptionVolatilityStructure>, vector<Period> (vecvalobj),
//     vector<Spread> (vec), shared_ptr<SwapIndex> (obj, dynamic_cast through stored root).
// The SABR cube's volatility()/smileSection() methods already bound; only the CTOR was
// blocked by the vecbool + vecvecvalobj arg types, which this exercise un-blocks.
//
// Build (Homebrew QuantLib 1.42.1):
//   clang++ -std=c++17 -I/opt/homebrew/include golden_volcube2.cpp \
//     -L/opt/homebrew/lib -lQuantLib -o /tmp/golden_volcube2 && /tmp/golden_volcube2
//
// Common market: eval date 2026-06-04, Act/365 Fixed, TARGET calendar.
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

    // ---- SwapIndex + short SwapIndex: EuriborSwapIsdaFixA on a flat 3% fwd curve -----
    Handle<YieldTermStructure> fwd(ext::make_shared<FlatForward>(today, 0.03, dc));
    ext::shared_ptr<SwapIndex> swapIndex =
        ext::make_shared<EuriborSwapIsdaFixA>(Period(5, Years), fwd);
    ext::shared_ptr<SwapIndex> shortSwapIndex =
        ext::make_shared<EuriborSwapIsdaFixA>(Period(1, Years), fwd);

    // ---- ATM vol structure: flat 20% lognormal swaption vol --------------------------
    Handle<SwaptionVolatilityStructure> atmVol(
        ext::make_shared<ConstantSwaptionVolatility>(
            today, cal, Following,
            Handle<Quote>(ext::make_shared<SimpleQuote>(0.20)), dc));

    // ---- cube grid: 2 option tenors (1Y,2Y) x 2 swap tenors (5Y,10Y) -----------------
    //   (QuantLib's Cube requires >=2 option tenors AND >=2 swap tenors).
    std::vector<Period> optionTenors = { Period(1, Years), Period(2, Years) };
    std::vector<Period> swapTenors   = { Period(5, Years), Period(10, Years) };

    // ---- strike spreads (around ATM) + vol-spread smile ------------------------------
    //   5 strikes: -200bp, -100bp, ATM, +100bp, +200bp; a small symmetric vol smile.
    std::vector<Spread> strikeSpreads = { -0.02, -0.01, 0.0, 0.01, 0.02 };
    std::vector<Real> volSpreadVals   = { 0.0060, 0.0020, 0.0, 0.0025, 0.0070 };
    // volSpreads: one ROW per (optionTenor x swapTenor) node -- 4 rows (2x2), in the order
    // QuantLib iterates (option-major: (1Y,5Y),(1Y,10Y),(2Y,5Y),(2Y,10Y)); COLUMNS = strikes.
    // Same smile on every node (keeps the golden value reproducible).
    std::vector<std::vector<Handle<Quote> > > volSpreads(4);
    for (Size i = 0; i < 4; ++i)
        for (Size j = 0; j < strikeSpreads.size(); ++j)
            volSpreads[i].push_back(
                Handle<Quote>(ext::make_shared<SimpleQuote>(volSpreadVals[j])));

    // ---- SABR parameters guess: alpha, beta, nu, rho per node (4 nodes) --------------
    //   beta is FIXED (isParameterFixed[1]=true); the other three are calibrated.
    std::vector<Real> guess = { 0.05, 0.50, 0.40, 0.00 };
    std::vector<std::vector<Handle<Quote> > > parametersGuess(4);
    for (Size i = 0; i < 4; ++i)
        for (Size k = 0; k < guess.size(); ++k)
            parametersGuess[i].push_back(
                Handle<Quote>(ext::make_shared<SimpleQuote>(guess[k])));

    // ---- isParameterFixed: fix beta only ---------------------------------------------
    std::vector<bool> isParameterFixed = { false, true, false, false };

    // ---- construct the SABR cube (vegaWeighted=false, atmCalibrated=false) ------------
    SabrSwaptionVolatilityCube cube(
        atmVol, optionTenors, swapTenors, strikeSpreads, volSpreads,
        swapIndex, shortSwapIndex,
        /*vegaWeightedSmileFit=*/false,
        parametersGuess,
        isParameterFixed,
        /*isAtmCalibrated=*/false);
    cube.enableExtrapolation();

    // ---- queries (all through smileSection(Period,Period) -- the bound API surface) ----
    //   We query the cube via its smileSection at the (1Y option, 5Y swap) node, which is
    //   the SwaptionVolatilityStructure-bound overload taking two Periods, then read the
    //   SmileSection's atmLevel()/volatility(strike) (also bound).  These derived
    //   quantities prove the cube CALIBRATED and the smile (strike spreads) + ATM level
    //   round-tripped through the vecvecvalobj/vecbool ctor args.
    Period optTenor(1, Years), swTenor(5, Years);
    ext::shared_ptr<SmileSection> smile = cube.smileSection(optTenor, swTenor);
    Rate atmK = smile->atmLevel();
    std::cout << "sabrcube_atmLevel=" << atmK << "\n";
    std::cout << "sabrcube_vol_atm=" << smile->volatility(atmK) << "\n";
    std::cout << "sabrcube_vol_m100=" << smile->volatility(atmK - 0.01) << "\n";
    std::cout << "sabrcube_vol_p100=" << smile->volatility(atmK + 0.01) << "\n";
    std::cout << "sabrcube_smile_vol_p50=" << smile->volatility(atmK + 0.005) << "\n";

    // ---- ZabrSwaptionVolatilityCube: SAME ctor shape (vecvecvalobj + vecbool args) ----
    //   Zabr's SABR-guess has 5 params per node (alpha, beta, nu, rho, gamma); beta fixed.
    std::vector<Real> zguess = { 0.05, 0.50, 0.40, 0.00, 1.00 };
    std::vector<std::vector<Handle<Quote> > > zParametersGuess(4);
    for (Size i = 0; i < 4; ++i)
        for (Size k = 0; k < zguess.size(); ++k)
            zParametersGuess[i].push_back(
                Handle<Quote>(ext::make_shared<SimpleQuote>(zguess[k])));
    std::vector<bool> zIsParameterFixed = { false, true, false, false, false };
    ZabrSwaptionVolatilityCube zcube(
        atmVol, optionTenors, swapTenors, strikeSpreads, volSpreads,
        swapIndex, shortSwapIndex, /*vegaWeightedSmileFit=*/false,
        zParametersGuess, zIsParameterFixed, /*isAtmCalibrated=*/false);
    zcube.enableExtrapolation();
    ext::shared_ptr<SmileSection> zsmile = zcube.smileSection(optTenor, swTenor);
    Rate zAtmK = zsmile->atmLevel();
    std::cout << "zabrcube_atmLevel=" << zAtmK << "\n";
    std::cout << "zabrcube_vol_atm=" << zsmile->volatility(zAtmK) << "\n";
    std::cout << "zabrcube_vol_p100=" << zsmile->volatility(zAtmK + 0.01) << "\n";

    return 0;
}
