// C++ golden for Phase-2b-2 (rate/swap batch): FRA, FxForward, OvernightIndexFuture,
// Cap, Floor, Swaption.  Linked against the SAME Homebrew QuantLib 1.42.x that
// quantlib-swig/Scilab/build.sh links the Scilab backend against
// (/opt/homebrew/lib/libQuantLib.dylib).  Mirrors test/t_rates.sce exactly.
//
// Build & run:
//   clang++ -std=c++17 -I/opt/homebrew/include -c golden_rates.cpp -o golden_rates.o
//   clang++ golden_rates.o -L/opt/homebrew/lib -lQuantLib -Wl,-rpath,/opt/homebrew/lib -o golden_rates
//   ./golden_rates
//
// Common market (all instruments):
//   eval date  = 2021-06-01 (TARGET-adjusted via Settings)
//   fwd/disc   = flat YieldTermStructureHandle(FlatForward(2, TARGET, r, Actual365Fixed))
//   index      = Euribor6M(handle) on the r=2% curve (FRA / cap / floor / swaption)
#include <ql/quantlib.hpp>
#include <iostream>
#include <iomanip>

using namespace QuantLib;

int main() {
    Calendar cal = TARGET();
    DayCounter dc365 = Actual365Fixed();
    Settings::instance().evaluationDate() = cal.adjust(Date(1, June, 2021));

    Handle<YieldTermStructure> h(ext::shared_ptr<YieldTermStructure>(
        new FlatForward(2, cal, Handle<Quote>(
            ext::shared_ptr<Quote>(new SimpleQuote(0.02))), dc365)));
    ext::shared_ptr<IborIndex> idx(new Euribor6M(h));

    std::cout << std::fixed << std::setprecision(6);

    // ---- FRA: 6M-into-12M FRA on Euribor6M, strike 2.5%, Long, 1e6 -----------
    ForwardRateAgreement fra(idx, Date(1, December, 2021), Position::Long, 0.025, 1.0e6, h);
    std::cout << "fra_forwardRate=" << fra.forwardRate().rate() << "\n";
    std::cout << "fra_amount=" << fra.amount() << "\n";

    // ---- FxForward: pay 1e6 EUR, receive 1.2e6 USD, 1Y, spot 1.15 -----------
    Currency eur = EURCurrency(), usd = USDCurrency();
    FxForward fx(1.0e6, eur, 1.2e6, usd, Date(1, June, 2022), true, 2, cal);
    Handle<YieldTermStructure> hEur(ext::shared_ptr<YieldTermStructure>(
        new FlatForward(2, cal, Handle<Quote>(ext::shared_ptr<Quote>(new SimpleQuote(0.01))), dc365)));
    Handle<YieldTermStructure> hUsd(ext::shared_ptr<YieldTermStructure>(
        new FlatForward(2, cal, Handle<Quote>(ext::shared_ptr<Quote>(new SimpleQuote(0.03))), dc365)));
    Handle<Quote> spot(ext::shared_ptr<Quote>(new SimpleQuote(1.15)));
    fx.setPricingEngine(ext::shared_ptr<PricingEngine>(
        new DiscountingFxForwardEngine(hEur, hUsd, spot)));
    std::cout << "fx_npv=" << fx.NPV() << "\n";
    std::cout << "fx_fairFwd=" << fx.fairForwardRate() << "\n";

    // ---- OvernightIndexFuture: Eonia, 2021-09-15 -> 2021-12-15 --------------
    ext::shared_ptr<OvernightIndex> on(new Eonia(h));
    OvernightIndexFuture oif(on, Date(15, September, 2021), Date(15, December, 2021));
    std::cout << "oif_npv=" << oif.NPV() << "\n";

    // ---- Cap / Floor: 5Y @ 1%, MakeCapFloor + Black engine (flat 20% quote) --
    Handle<Quote> hvolq(ext::shared_ptr<Quote>(new SimpleQuote(0.20)));
    ext::shared_ptr<PricingEngine> cfeng(new BlackCapFloorEngine(h, hvolq, dc365, 0.0));
    ext::shared_ptr<CapFloor> cap = MakeCapFloor(CapFloor::Cap, Period(5, Years), idx, 0.01)
        .withPricingEngine(cfeng);
    std::cout << "cap_npv=" << cap->NPV() << "\n";
    ext::shared_ptr<CapFloor> flr = MakeCapFloor(CapFloor::Floor, Period(5, Years), idx, 0.01)
        .withPricingEngine(cfeng);
    std::cout << "floor_npv=" << flr->NPV() << "\n";

    // ---- Swaption: 1Y option into 5Y payer swap @ 2.5%, Black engine (20%) ---
    Date start(3, June, 2022), end(3, June, 2027);
    Schedule fixS(start, end, Period(1, Years), cal, ModifiedFollowing, ModifiedFollowing,
                  DateGeneration::Backward, false);
    Schedule fltS(start, end, Period(6, Months), cal, ModifiedFollowing, ModifiedFollowing,
                  DateGeneration::Backward, false);
    ext::shared_ptr<VanillaSwap> sw(new VanillaSwap(
        VanillaSwap::Payer, 1.0e6, fixS, 0.025, Thirty360(Thirty360::BondBasis),
        fltS, idx, 0.0, Actual360()));
    ext::shared_ptr<Exercise> exer(new EuropeanExercise(cal.adjust(Date(1, June, 2022))));
    Swaption swo(sw, exer, Settlement::Physical, Settlement::PhysicalOTC);
    swo.setPricingEngine(ext::shared_ptr<PricingEngine>(
        new BlackSwaptionEngine(h, hvolq, dc365, 0.0, BlackSwaptionEngine::DiscountCurve)));
    std::cout << "swaption_npv=" << swo.NPV() << "\n";
    return 0;
}
