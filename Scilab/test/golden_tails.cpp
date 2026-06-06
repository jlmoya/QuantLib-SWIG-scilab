// C++ golden for the "remaining %ignore-tail" batch: the CashFlows::npvbps pair return,
// the CashFlows::previousCashFlow/nextCashFlow %extend-static iterators, the inflationPeriod
// pair<Date,Date> free function, and a FdHestonHullWhiteVanillaEngine-priced VanillaOption.
// Linked against the SAME Homebrew QuantLib 1.42.x that quantlib-swig/Scilab/build.sh links
// the Scilab backend against (/opt/homebrew/lib/libQuantLib.dylib).  This is the authoritative
// cross-check for every pin in test/t_tails.sce.
//
// Scenario (mirrors test/t_tails.sce exactly):
//   eval date   = 2021-06-01 (TARGET-adjusted via Settings)
//   discount TS = flat YieldTermStructureHandle(FlatForward(2, TARGET, 0.03, Actual365Fixed))
//   FixedRateBond : settlementDays=3, face=100,
//                   Schedule(2021-06-15 -> 2026-06-15, Period(Annual), TARGET,
//                            Following/Following, Backward, eom=false),
//                   coupons {0.05}, Thirty360(BondBasis), redemption 100
//   * leg = fixedBond.cashflows().  All CashFlows analytics below use an explicit
//     settlement/npv date of 2023-01-01 (refDate) with includeSettlementDateFlows=false, so
//     a non-null discount-time and a non-empty previous/next coupon are exercised (a null
//     Date() settlement combined with a pre-reference cashflow raises "negative time").
//   * CashFlows::npvbps(leg, **h, false, refDate, refDate) -> (NPV, BPS).
//   * CashFlows::previousCashFlow / nextCashFlow(leg, false, refDate) -> a CashFlow; print
//     its amount() + date().serialNumber() (the 2022-06-15 and 2023-06-15 coupons).
//   * inflationPeriod(Date(15,June,2021), Monthly) -> (start, end); print both serials.
//
//   Heston-HullWhite FD engine (build + price):
//     spot 100, rTS/qTS flat 0.05/0.00 (Actual365Fixed), Heston(v0=.04,kappa=1,theta=.04,
//       sigma=.2,rho=-.3), HullWhiteProcess(rTS, a=.05, sigma=.01), corr=.0,
//       FdHestonHullWhiteVanillaEngine(hestonModel, hwProcess, corr, tGrid=50, xGrid=100,
//       vGrid=20, rGrid=10) on a European call (strike 100, expiry 2022-06-01).
//
// Prints one key=value per line; ALL keys are reproduced EXACTLY from Scilab by t_tails.sce.
//
// Compile (match build.sh's effective header resolution -- /opt/homebrew/include FIRST so
// <ql/quantlib.hpp> resolves to the Homebrew 1.42.1 headers that the linked dylib was built
// from; the source $QL tree is 1.43-dev and would ABI-mismatch the 1.42.1 lib):
//   clang++ -std=c++17 -stdlib=libc++ -I/opt/homebrew/include golden_tails.cpp \
//     -o /tmp/golden_tails -L/opt/homebrew/lib -lQuantLib -Wl,-rpath,/opt/homebrew/lib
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
            new FlatForward(2, cal, 0.03, dc365)));

    // --- FixedRateBond (its cashflows() Leg drives the CashFlows analytics) ---
    Integer settlementDays = 3;
    Real face = 100.0;
    Date issue(15, June, 2021);
    Date maturity(15, June, 2026);
    Schedule sched(issue, maturity, Period(Annual), cal,
                   Following, Following,
                   DateGeneration::Backward, false);
    DayCounter fixDC = Thirty360(Thirty360::BondBasis);
    std::vector<Rate> coupons(1, 0.05);

    FixedRateBond fixedBond(settlementDays, face, sched, coupons, fixDC,
                            Following, 100.0, issue);
    fixedBond.setPricingEngine(ext::shared_ptr<PricingEngine>(
        new DiscountingBondEngine(h)));

    const Leg& leg = fixedBond.cashflows();

    std::cout << std::fixed << std::setprecision(6);

    // Settlement/npv date AFTER the first coupon (2022-06-15) so prev & next are non-empty,
    // and a real discount time is used (no pre-reference "negative time").
    Date refDate(1, January, 2023);

    // --- CashFlows::npvbps -> std::pair<Real,Real> (the pair-return capability) ---
    std::pair<Real,Real> nb = CashFlows::npvbps(leg, **h, false, refDate, refDate);
    std::cout << "npvbps_npv=" << nb.first << "\n";
    std::cout << "npvbps_bps=" << nb.second << "\n";

    // --- CashFlows::previousCashFlow / nextCashFlow (%extend-static iterators) ---
    Leg::const_reverse_iterator pit = CashFlows::previousCashFlow(leg, false, refDate);
    if (pit != leg.rend()) {
        std::cout << "prev_amt=" << (*pit)->amount() << "\n";
        std::cout << "prev_date=" << (*pit)->date().serialNumber() << "\n";
    }
    Leg::const_iterator nit = CashFlows::nextCashFlow(leg, false, refDate);
    if (nit != leg.end()) {
        std::cout << "next_amt=" << (*nit)->amount() << "\n";
        std::cout << "next_date=" << (*nit)->date().serialNumber() << "\n";
    }

    // --- inflationPeriod -> std::pair<Date,Date> (free-function pair return) ---
    std::pair<Date,Date> ip = inflationPeriod(Date(15, June, 2021), Monthly);
    std::cout << "infl_start=" << ip.first.serialNumber() << "\n";
    std::cout << "infl_end=" << ip.second.serialNumber() << "\n";

    // --- FdHestonHullWhiteVanillaEngine: build + price a European call ---
    Date optExpiry(1, June, 2022);
    Handle<Quote> hSpot(ext::shared_ptr<Quote>(new SimpleQuote(100.0)));
    Handle<YieldTermStructure> rTS(
        ext::shared_ptr<YieldTermStructure>(new FlatForward(evalDate, 0.05, dc365)));
    Handle<YieldTermStructure> qTS(
        ext::shared_ptr<YieldTermStructure>(new FlatForward(evalDate, 0.00, dc365)));

    ext::shared_ptr<HestonProcess> hestonProc(
        new HestonProcess(rTS, qTS, hSpot, 0.04, 1.0, 0.04, 0.2, -0.3));
    ext::shared_ptr<HestonModel> hestonModel(new HestonModel(hestonProc));
    ext::shared_ptr<HullWhiteProcess> hwProc(
        new HullWhiteProcess(rTS, 0.05, 0.01));

    VanillaOption opt(
        ext::shared_ptr<StrikedTypePayoff>(new PlainVanillaPayoff(Option::Call, 100.0)),
        ext::shared_ptr<Exercise>(new EuropeanExercise(optExpiry)));
    opt.setPricingEngine(ext::shared_ptr<PricingEngine>(
        new FdHestonHullWhiteVanillaEngine(hestonModel, hwProc, 0.0,
                                           50, 100, 20, 10)));
    std::cout << "hhw_npv=" << opt.NPV() << "\n";

    return 0;
}
