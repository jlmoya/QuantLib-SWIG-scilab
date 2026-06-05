// C++ golden for Task 7 (Phase 2b-1): price a standard fixed-vs-Euribor6M
// VanillaSwap.  Linked against the SAME Homebrew QuantLib 1.42.x that
// quantlib-swig/Scilab/build.sh links the Scilab backend against
// (/opt/homebrew/lib/libQuantLib.dylib).
//
// Scenario:
//   eval date     = 2021-06-01 (TARGET-adjusted via Settings)
//   term struct   = flat YieldTermStructureHandle(FlatForward(2, TARGET, 0.007,
//                   Actual365Fixed)) used for BOTH forwarding and discounting
//   index         = Euribor6M(handle)
//   fixed leg     = Schedule(2021-06-03 -> 2031-06-03, Period(1,Years), TARGET,
//                   ModifiedFollowing/ModifiedFollowing, Backward, eom=false),
//                   Thirty360(BondBasis), fixed rate 0.01
//   float leg     = Schedule(2021-06-03 -> 2031-06-03, Period(6,Months), TARGET,
//                   ModifiedFollowing/ModifiedFollowing, Backward, eom=false),
//                   Actual360, spread 0
//   nominal       = 1e6 ; type = Payer
//   engine        = DiscountingSwapEngine(handle)
//
// Prints NPV, fairRate, and the par-swap NPV (NPV of a swap struck at fairRate ~ 0).
#include <ql/quantlib.hpp>
#include <iostream>
#include <iomanip>

using namespace QuantLib;

int main() {
    Calendar cal = TARGET();
    DayCounter dc365 = Actual365Fixed();

    Date evalDate = cal.adjust(Date(1, June, 2021));
    Settings::instance().evaluationDate() = evalDate;

    Handle<YieldTermStructure> h(
        ext::shared_ptr<YieldTermStructure>(
            new FlatForward(2, cal, Handle<Quote>(
                ext::shared_ptr<Quote>(new SimpleQuote(0.007))), dc365)));

    ext::shared_ptr<IborIndex> idx(new Euribor6M(h));

    Date start(3, June, 2021);
    Date end(3, June, 2031);

    Schedule fixSched(start, end, Period(1, Years), cal,
                      ModifiedFollowing, ModifiedFollowing,
                      DateGeneration::Backward, false);
    Schedule fltSched(start, end, Period(6, Months), cal,
                      ModifiedFollowing, ModifiedFollowing,
                      DateGeneration::Backward, false);

    Real nominal = 1.0e6;
    Rate fixedRate = 0.01;
    Spread spread = 0.0;
    DayCounter fixDC = Thirty360(Thirty360::BondBasis);
    DayCounter fltDC = Actual360();

    VanillaSwap swap(VanillaSwap::Payer, nominal,
                     fixSched, fixedRate, fixDC,
                     fltSched, idx, spread, fltDC);
    swap.setPricingEngine(ext::shared_ptr<PricingEngine>(
        new DiscountingSwapEngine(h)));

    std::cout << std::fixed << std::setprecision(6);
    std::cout << "npv=" << swap.NPV() << "\n";
    Rate fair = swap.fairRate();
    std::cout << "fair=" << fair << "\n";

    VanillaSwap parSwap(VanillaSwap::Payer, nominal,
                        fixSched, fair, fixDC,
                        fltSched, idx, spread, fltDC);
    parSwap.setPricingEngine(ext::shared_ptr<PricingEngine>(
        new DiscountingSwapEngine(h)));
    std::cout << std::setprecision(4);
    std::cout << "parnpv=" << parSwap.NPV() << "\n";
    return 0;
}
