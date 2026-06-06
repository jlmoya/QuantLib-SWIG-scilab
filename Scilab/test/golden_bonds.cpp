// C++ golden for the Phase-2b-2 cashflow/bond batch: price a FixedRateBond and a
// ZeroCouponBond on a flat discount curve via DiscountingBondEngine, exercise a
// couple of BondFunctions statics, and price a BondForward over the FixedRateBond.
// Linked against the SAME Homebrew QuantLib 1.42.x that
// quantlib-swig/Scilab/build.sh links the Scilab backend against
// (/opt/homebrew/lib/libQuantLib.dylib).
//
// Scenario (mirrors test/t_bonds.sce exactly):
//   eval date     = 2021-06-01 (TARGET-adjusted via Settings)
//   discount TS   = flat YieldTermStructureHandle(FlatForward(2, TARGET, 0.03,
//                   Actual365Fixed))
//   FixedRateBond : settlementDays=3, face=100,
//                   Schedule(2021-06-15 -> 2026-06-15, Period(Annual), TARGET,
//                            Following/Following, Backward, eom=false),
//                   coupons {0.05}, Thirty360(BondBasis), redemption 100
//   ZeroCouponBond: settlementDays=3, face=100, TARGET, maturity 2026-06-15,
//                   Following, redemption 100
//   engine        = DiscountingBondEngine(handle)  (both bonds)
//
//   BondFunctions: yield(fixedBond, cleanPrice, Thirty360(BondBasis), Compounded,
//                  Annual) ; duration(fixedBond, irRate, Modified) where irRate is the
//                  InterestRate(yld, Thirty360(BondBasis), Compounded, Annual).
//
//   BondForward  : valueDate=settlementDate, maturityDate=2024-06-17 (TARGET-adjusted),
//                  Position::Long, strike=100, settlementDays=3,
//                  Thirty360(BondBasis), TARGET, Following, bond=fixedBond,
//                  discountCurve=handle.  Prints forwardPrice + cleanForwardPrice.
//
// Prints one key=value per line.  The Scilab smoke test (t_bonds.sce) reproduces the
// FIRST SEVEN keys (fixed_* / zero_*) exactly -- those go through bond INSTANCE methods,
// which the OO backend recovers correctly.  The remaining keys (bf_yield / bf_duration /
// fwd_price / fwd_clean) are NATIVE-ONLY cross-checks: they prove the scenario and the
// BondForward + BondFunctions APIs are sound in C++.  They are NOT reproduced from
// Scilab because the current OO backend SIGSEGVs on a `const Bond&` static arg
// (BondFunctions) and on a `shared_ptr<Bond>` ctor arg (BondForward) -- it recovers the
// declared type with a plain static_cast on the Observable-rooted store pointer, missing
// the base-subobject offset.  See quantlib_slice.i / the task report.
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

    // --- FixedRateBond ---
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

    std::cout << std::fixed << std::setprecision(6);
    std::cout << "fixed_npv=" << fixedBond.NPV() << "\n";
    std::cout << "fixed_clean=" << fixedBond.cleanPrice() << "\n";
    std::cout << "fixed_dirty=" << fixedBond.dirtyPrice() << "\n";
    std::cout << "fixed_accrued=" << fixedBond.accruedAmount() << "\n";

    // --- ZeroCouponBond ---
    ZeroCouponBond zero(settlementDays, cal, face, maturity,
                        Following, 100.0, issue);
    zero.setPricingEngine(ext::shared_ptr<PricingEngine>(
        new DiscountingBondEngine(h)));
    std::cout << "zero_npv=" << zero.NPV() << "\n";
    std::cout << "zero_clean=" << zero.cleanPrice() << "\n";
    std::cout << "zero_dirty=" << zero.dirtyPrice() << "\n";

    // --- BondFunctions: yield + duration from the model clean price ---
    Real cp = fixedBond.cleanPrice();
    Rate yld = BondFunctions::yield(fixedBond,
                                    Bond::Price(cp, Bond::Price::Clean),
                                    fixDC, Compounded, Annual);
    std::cout << "bf_yield=" << yld << "\n";

    InterestRate ir(yld, fixDC, Compounded, Annual);
    Time dur = BondFunctions::duration(fixedBond, ir,
                                       Duration::Modified);
    std::cout << "bf_duration=" << dur << "\n";

    // --- BondForward over the FixedRateBond ---
    Date fwdMaturity = cal.adjust(Date(17, June, 2024));
    BondForward bf(fixedBond.settlementDate(), fwdMaturity,
                   Position::Long, 100.0, settlementDays,
                   fixDC, cal, Following,
                   ext::shared_ptr<Bond>(new FixedRateBond(fixedBond)),
                   h, h);
    std::cout << "fwd_price=" << bf.forwardPrice() << "\n";
    std::cout << "fwd_clean=" << bf.cleanForwardPrice() << "\n";

    return 0;
}
