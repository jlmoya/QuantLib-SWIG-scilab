// C++ golden for the LAST residual %ignore-tail batch (Items A + B of the
// scilab-oo backend extension):
//   * Item A-arg : EvolutionDescription(vector<Time>, vector<pair<Size,Size>>) -- the
//                  std::vector<std::pair<unsigned int,unsigned int>> relevanceRates ctor
//                  arg (the multi-token "unsigned int" mangling fix) + relevanceRates()
//                  return (a vecpair RETURN -> list of [a b] pairs).
//   * Item A-ret : InterpolatedDiscountCurve<LogLinear>::nodes() -> vector<pair<Date,
//                  DiscountFactor>> (a MIXED vecpair RETURN -> list of list(dateSerial, df)).
//   * Item B     : CashFlows::npv(leg, const InterestRate&, ...) -- the InterestRate
//                  overload (same arity as the YieldTermStructure overload, distinguished
//                  ONLY by the arg's CLASS -> needs the class-aware static-overload
//                  dispatch); and CapFloorTermVolCurve::volatility(const Period&, Rate) --
//                  the Period overload (same arity as the Date overload, both valobj ->
//                  needs the class-aware METHOD-overload dispatch).
//
// Linked against the SAME Homebrew QuantLib 1.42.x that quantlib-swig/Scilab/build.sh links
// the Scilab backend against (/opt/homebrew/lib/libQuantLib.dylib).  This is the
// authoritative cross-check for every pin in test/t_residuals.sce.
//
// Compile (match build.sh's effective header resolution -- /opt/homebrew/include FIRST so
// <ql/quantlib.hpp> resolves to the Homebrew 1.42.1 headers the linked dylib was built from):
//   clang++ -std=c++17 -stdlib=libc++ -I/opt/homebrew/include golden_residuals.cpp \
//     -o /tmp/golden_residuals -L/opt/homebrew/lib -lQuantLib -Wl,-rpath,/opt/homebrew/lib
#include <ql/quantlib.hpp>
#include <iostream>
#include <iomanip>
#include <vector>
#include <utility>

using namespace QuantLib;

int main() {
    Calendar cal = TARGET();
    DayCounter dc365 = Actual365Fixed();
    std::cout << std::fixed << std::setprecision(6);

    // ------------------------------------------------------------------
    // Item A-arg: EvolutionDescription(rateTimes, evolutionTimes, relevanceRates)
    //   rateTimes      = {0.5, 1.0, 1.5, 2.0}  (4 times -> 3 rates, 3 steps default)
    //   relevanceRates = {(0,1),(1,2),(2,3)}   (a vector<pair<Size,Size>>)
    // ------------------------------------------------------------------
    std::vector<Time> rateTimes = {0.5, 1.0, 1.5, 2.0};
    std::vector<Time> evolTimes = {0.5, 1.0, 1.5};
    std::vector<std::pair<Size,Size> > rel = {{0,1},{1,2},{2,3}};
    EvolutionDescription evo(rateTimes, evolTimes, rel);
    std::cout << "evo_nrates=" << evo.numberOfRates() << "\n";   // 3
    std::cout << "evo_nsteps=" << evo.numberOfSteps() << "\n";   // 3
    const std::vector<std::pair<Size,Size> >& rr = evo.relevanceRates();
    std::cout << "evo_rr_n=" << rr.size() << "\n";               // 3
    std::cout << "evo_rr2=" << rr[1].first << "," << rr[1].second << "\n";  // 1,2
    // firstAliveRate() is a %extend vecu (vector<unsigned int>) return -- bound + readable
    // from Scilab.  relevanceRates() (a vecpair-returning %extend MEMBER) is ALSO bound now
    // (via the self-ful method gateway's %extend-body trampoline) and read back in
    // t_residuals (evo_rr_*).  Native QuantLib returns std::vector<Size>; the SWIG %extend
    // widens it to vector<unsigned int> (both marshal to the same Scilab row vector).
    std::vector<Size> fa = evo.firstAliveRate();
    std::cout << "evo_fa_n=" << fa.size() << "\n";               // 3 (one per step)
    std::cout << "evo_fa=" << fa[0] << "," << fa[1] << "," << fa[2] << "\n";

    // ------------------------------------------------------------------
    // Item A-ret: InterpolatedDiscountCurve<LogLinear>::nodes() (DiscountCurve in the slice)
    //   built DIRECTLY from dates + discount factors -> nodes() returns exactly those pairs.
    // ------------------------------------------------------------------
    Date d0(15, June, 2023);
    Settings::instance().evaluationDate() = d0;
    std::vector<Date> dates = { Date(15, June, 2023), Date(15, June, 2024),
                                Date(15, June, 2025), Date(15, June, 2026) };
    std::vector<DiscountFactor> dfs = { 1.0, 0.96, 0.915, 0.86 };
    InterpolatedDiscountCurve<LogLinear> dcurve(dates, dfs, dc365);
    std::vector<std::pair<Date,DiscountFactor> > nodes = dcurve.nodes();
    std::cout << "nodes_n=" << nodes.size() << "\n";                          // 4
    std::cout << "node1_serial=" << nodes[0].first.serialNumber() << "\n";    // 15-Jun-2023
    std::cout << "node1_df=" << nodes[0].second << "\n";                      // 1.000000
    std::cout << "node4_serial=" << nodes[3].first.serialNumber() << "\n";    // 15-Jun-2026
    std::cout << "node4_df=" << nodes[3].second << "\n";                      // 0.860000

    // ------------------------------------------------------------------
    // Item B (static, class-aware): CashFlows::npv(leg, const InterestRate&, incl, settle, npv)
    //   leg  = a FixedRateBond's cashflows; yield = flat InterestRate(0.04, Actual365Fixed,
    //          Compounded, Annual).  This is the InterestRate overload -- SAME arity as the
    //          YieldTermStructure overload, distinguished only by the 2nd arg's CLASS.
    // ------------------------------------------------------------------
    Integer settlementDays = 3;
    Real face = 100.0;
    Date issue(15, June, 2023);
    Date maturity(15, June, 2026);
    Schedule sched(issue, maturity, Period(Annual), cal,
                   Following, Following, DateGeneration::Backward, false);
    DayCounter fixDC = Thirty360(Thirty360::BondBasis);
    std::vector<Rate> coupons(1, 0.05);
    FixedRateBond fixedBond(settlementDays, face, sched, coupons, fixDC,
                            Following, 100.0, issue);
    const Leg& leg = fixedBond.cashflows();
    Date refDate(1, January, 2024);   // after the first coupon -> prev & next non-empty
    InterestRate yld(0.04, Actual365Fixed(), Compounded, Annual);
    Real npvIR = CashFlows::npv(leg, yld, false, refDate, refDate);
    std::cout << "npv_ir=" << npvIR << "\n";

    // ------------------------------------------------------------------
    // Item B (method, class-aware): CapFloorTermVolCurve::volatility(const Period&, Rate)
    //   the Period overload (same arity as the Date overload, both by-value -> the
    //   class-aware method-overload dispatch routes Period vs Date correctly).
    // ------------------------------------------------------------------
    std::vector<Period> lengths = { Period(1, Years), Period(2, Years),
                                    Period(3, Years), Period(5, Years) };
    std::vector<Volatility> vols = { 0.20, 0.22, 0.25, 0.30 };
    CapFloorTermVolCurve cftv(0, cal, Following, lengths, vols, dc365);
    // Period overload: volatility(Period length, Rate strike, bool extrapolate)
    Volatility volP = cftv.volatility(Period(2, Years), 0.05, true);
    std::cout << "vol_period=" << volP << "\n";
    // Date overload (cross-check the OTHER overload still works): the 2Y date.
    Date d2y = cal.advance(cftv.referenceDate(), Period(2, Years));
    Volatility volD = cftv.volatility(d2y, 0.05, true);
    std::cout << "vol_date=" << volD << "\n";

    return 0;
}
