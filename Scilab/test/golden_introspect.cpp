// C++ golden for the Phase-2b-2 cashflow/leg/schedule INTROSPECTION batch: exercise the
// vector-of-objects RETURN surfaces that the OO backend now delivers as a Scilab
// list(...) of _EObj -- Bond::cashflows()/redemptions() (a Leg = vector<shared_ptr<
// CashFlow>>), VanillaSwap::fixedLeg()/floatingLeg() (Leg), Schedule::dates()
// (vector<Date>), the term-structure curve dates() (vector<Date>), and the free-function
// leg builder FixedRateLeg(...) (Leg).  Linked against the SAME Homebrew QuantLib 1.42.x
// that quantlib-swig/Scilab/build.sh links the Scilab backend against.
//
// Scenario mirrors test/t_introspect.sce exactly.  This C++ golden is the authoritative
// cross-check for every count/value the Scilab test pins.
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

    std::cout << std::fixed << std::setprecision(6);

    // ---------------- FixedRateBond cashflows() / redemptions() ----------------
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

    const Leg& cfs = fixedBond.cashflows();
    std::cout << "ncf=" << cfs.size() << "\n";
    // last cashflow is the redemption (amount 100 on the maturity payment date)
    std::cout << "cf_last_amt=" << cfs.back()->amount() << "\n";
    std::cout << "cf_last_date=" << cfs.back()->date().serialNumber() << "\n";
    // first coupon amount (5% on Thirty360 over the first annual period)
    std::cout << "cf0_amt=" << cfs.front()->amount() << "\n";

    const Leg& reds = fixedBond.redemptions();
    std::cout << "nred=" << reds.size() << "\n";
    std::cout << "red0_amt=" << reds.front()->amount() << "\n";

    // ---------------- Schedule::dates() ----------------
    const std::vector<Date>& sd = sched.dates();
    std::cout << "nsched=" << sd.size() << "\n";
    std::cout << "sched0=" << sd.front().serialNumber() << "\n";
    std::cout << "schedN=" << sd.back().serialNumber() << "\n";

    // ---------------- VanillaSwap fixedLeg()/floatingLeg() ----------------
    Handle<YieldTermStructure> hs(
        ext::shared_ptr<YieldTermStructure>(
            new FlatForward(2, cal, 0.007, dc365)));
    ext::shared_ptr<IborIndex> idx(new Euribor6M(hs));
    Date sstart(3, June, 2021);
    Date send(3, June, 2031);
    Schedule fix(sstart, send, Period(1, Years), cal,
                 ModifiedFollowing, ModifiedFollowing,
                 DateGeneration::Backward, false);
    Schedule flt(sstart, send, Period(6, Months), cal,
                 ModifiedFollowing, ModifiedFollowing,
                 DateGeneration::Backward, false);
    VanillaSwap sw(VanillaSwap::Payer, 1.0e6, fix, 0.01, Thirty360(Thirty360::BondBasis),
                   flt, idx, 0.0, Actual360());
    std::cout << "nfix=" << sw.fixedLeg().size() << "\n";
    std::cout << "nflt=" << sw.floatingLeg().size() << "\n";

    // ---------------- curve dates() (vector<Date>) ----------------
    std::vector<Date> cdates;
    cdates.push_back(Date(15, June, 2021));
    cdates.push_back(Date(15, June, 2023));
    cdates.push_back(Date(15, June, 2026));
    std::vector<Rate> crates;
    crates.push_back(0.02);
    crates.push_back(0.025);
    crates.push_back(0.03);
    ZeroCurve zc(cdates, crates, dc365);
    const std::vector<Date>& zd = zc.dates();
    std::cout << "ncurve=" << zd.size() << "\n";
    std::cout << "curve0=" << zd.front().serialNumber() << "\n";

    // ---------------- free-function leg builder FixedRateLeg(...) ----------------
    // Mirror the SWIG-exposed FLAT form _FixedRateLeg(schedule, dayCount, nominals,
    // couponRates) (cashflows.i), NOT the C++ builder chain: same 4-arg call the Scilab
    // FixedRateLeg(sched, fixDC, [100], [0.05]) gateway dispatches.
    QuantLib::FixedRateLeg maker = QuantLib::FixedRateLeg(sched)
        .withNotionals(std::vector<Real>(1, 100.0))
        .withPaymentAdjustment(Following)
        .withPaymentCalendar(sched.calendar())
        .withPaymentLag(0)
        .withFirstPeriodDayCounter(DayCounter())
        .withExCouponPeriod(Period(), Calendar(), Unadjusted, false);
    maker.withCouponRates(std::vector<Rate>(1, 0.05), fixDC, Simple, Annual);
    Leg legb = maker;
    std::cout << "nlegb=" << legb.size() << "\n";
    std::cout << "legb0_amt=" << legb.front()->amount() << "\n";

    return 0;
}
