// C++ golden for the VOLATILITY-SURFACE engine paths: pricing a Cap with
// BlackCapFloorEngine(discountHandle, Handle<OptionletVolatilityStructure>) and a
// Swaption with BlackSwaptionEngine(discountHandle, Handle<SwaptionVolatilityStructure>).
// Previously these vol-structure Handle overloads CRASHED at pricing time (the engine
// ctor's same-arity Handle<Quote> overload was selected instead, reinterpret-casting the
// vol-structure Handle as a Handle<Quote>); now the OO backend's class-aware ctor-overload
// discriminator routes them to the right overload.  Mirrors test/t_volengine.sce exactly.
//
// Linked against the SAME Homebrew QuantLib 1.42.x as quantlib-swig/Scilab/build.sh.
//
// Build & run:
//   clang++ -std=c++17 -I/opt/homebrew/include -c golden_volengine.cpp -o golden_volengine.o
//   clang++ golden_volengine.o -L/opt/homebrew/lib -lQuantLib -Wl,-rpath,/opt/homebrew/lib -o golden_volengine
//   ./golden_volengine
//
// Common market:
//   eval date  = 2021-06-01 (TARGET-adjusted via Settings)
//   disc curve = flat YieldTermStructureHandle(FlatForward(2, TARGET, 2%, Actual365Fixed))
//   index      = Euribor6M(handle)
#include <ql/quantlib.hpp>
#include <iostream>
#include <iomanip>

using namespace QuantLib;

int main() {
    Calendar cal = TARGET();
    DayCounter dc365 = Actual365Fixed();
    BusinessDayConvention MF = ModifiedFollowing;
    BusinessDayConvention FOLL = Following;
    Date today = cal.adjust(Date(1, June, 2021));
    Settings::instance().evaluationDate() = today;

    std::cout << std::fixed << std::setprecision(6);

    Handle<YieldTermStructure> h(ext::shared_ptr<YieldTermStructure>(
        new FlatForward(2, cal, 0.02, dc365)));
    ext::shared_ptr<IborIndex> idx(new Euribor6M(h));

    // --- Cap: 5Y @ 1%, BlackCapFloorEngine on a ConstantOptionletVolatility SURFACE ---
    //     (flat 20% caplet vol) wrapped in Handle<OptionletVolatilityStructure>.
    ext::shared_ptr<OptionletVolatilityStructure> cov(
        new ConstantOptionletVolatility(today, cal, FOLL, 0.20, dc365));
    Handle<OptionletVolatilityStructure> hcov(cov);
    ext::shared_ptr<PricingEngine> cfeng(new BlackCapFloorEngine(h, hcov));
    ext::shared_ptr<CapFloor> cap =
        MakeCapFloor(CapFloor::Cap, Period(5, Years), idx, 0.01, Period(0, Days))
            .withPricingEngine(cfeng);
    std::cout << "cap_npv_volsurface=" << cap->NPV() << "\n";

    // --- Swaption: 1Y into 5Y payer swap @ 2.5%, BlackSwaptionEngine on a
    //     ConstantSwaptionVolatility SURFACE (flat 20% vol) wrapped in
    //     Handle<SwaptionVolatilityStructure>. ---
    Date start(3, June, 2022), ed(3, June, 2027);
    Schedule fixS(start, ed, Period(1, Years), cal, MF, MF, DateGeneration::Backward, false);
    Schedule fltS(start, ed, Period(6, Months), cal, MF, MF, DateGeneration::Backward, false);
    ext::shared_ptr<VanillaSwap> sw(new VanillaSwap(
        VanillaSwap::Payer, 1.0e6, fixS, 0.025, Thirty360(Thirty360::BondBasis),
        fltS, idx, 0.0, Actual360()));
    ext::shared_ptr<Exercise> exer(new EuropeanExercise(cal.adjust(Date(1, June, 2022))));
    ext::shared_ptr<Swaption> swo(new Swaption(
        sw, exer, Settlement::Physical, Settlement::PhysicalOTC));

    ext::shared_ptr<SwaptionVolatilityStructure> csv(
        new ConstantSwaptionVolatility(today, cal, FOLL, 0.20, dc365));
    Handle<SwaptionVolatilityStructure> hcsv(csv);
    swo->setPricingEngine(ext::shared_ptr<PricingEngine>(
        new BlackSwaptionEngine(h, hcsv)));
    std::cout << "swaption_npv_volsurface=" << swo->NPV() << "\n";

    return 0;
}
