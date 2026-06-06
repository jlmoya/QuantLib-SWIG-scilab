// C++ golden for the credit + value-type batch (Phase 2b-2).  Linked against the
// SAME Homebrew QuantLib 1.42.1 that quantlib-swig/Scilab/build.sh links the Scilab
// backend against (/opt/homebrew/lib/libQuantLib.dylib).
//
// Mirrors test/t_credit.sce exactly so the Scilab-bound results can be cross-checked
// against a native run.  Covers:
//   1. Money value type + base accessors                 -> money_eur, money_sum
//   2. ExchangeRate (direct) + exchange() + chain()      -> fx_rate, usd_value, chain_rate
//   3. Rounding (ClosestRounding applied in C++ only; Scilab cannot call operator())
//   4. FlatHazardRate survival probability at 5Y         -> surv5y, haz5y
//   5. CreditDefaultSwap priced with MidPointCdsEngine   -> cds_npv, fair_spread, coupon_npv, default_npv
//   6. ConvertibleFixedCouponBond + BinomialCRRConvertibleEngine -> conv_npv
//
// Build:  clang++ -std=c++17 -I/opt/homebrew/include golden_credit.cpp \
//                 -L/opt/homebrew/lib -lQuantLib -o /tmp/golden_credit && /tmp/golden_credit

#include <ql/quantlib.hpp>
#include <iostream>
#include <iomanip>

using namespace QuantLib;

int main() {
    std::cout << std::fixed;

    // ---- 1. Money -----------------------------------------------------------
    Currency eur = EURCurrency();
    Currency usd = USDCurrency();
    Money m1(eur, 100.0);
    Money m2(eur, 250.0);
    Money sum = m1 + m2;                 // same-currency add (NoConversion default)
    std::cout << std::setprecision(2);
    std::cout << "money_eur=" << m1.value() << "\n";
    std::cout << "money_sum=" << sum.value() << "\n";

    // ---- 2. ExchangeRate ----------------------------------------------------
    ExchangeRate eurusd(eur, usd, 1.25);          // 1 EUR = 1.25 USD
    Money inUsd = eurusd.exchange(m1);            // 100 EUR -> 125 USD
    std::cout << std::setprecision(4);
    std::cout << "fx_rate=" << eurusd.rate() << "\n";
    std::cout << std::setprecision(2);
    std::cout << "usd_value=" << inUsd.value() << "\n";

    Currency gbp = GBPCurrency();
    ExchangeRate usdgbp(usd, gbp, 0.80);          // 1 USD = 0.80 GBP
    ExchangeRate chained = ExchangeRate::chain(eurusd, usdgbp);  // EUR->GBP = 1.0
    std::cout << std::setprecision(4);
    std::cout << "chain_rate=" << chained.rate() << "\n";

    // ---- 3. Rounding -------------------------------------------------------
    // ClosestRounding(2) is CONSTRUCTIBLE from Scilab but its operator() (the round
    // entry point) is not %rename'd under SWIGSCILAB, so it cannot be invoked from
    // Scilab.  Not printed here -- the Scilab test only constructs it to prove the
    // ctor binds.

    // ---- shared market setup for credit ------------------------------------
    Calendar cal = TARGET();
    DayCounter dc365 = Actual365Fixed();
    Date evalDate = cal.adjust(Date(1, June, 2021));
    Settings::instance().evaluationDate() = evalDate;

    // flat 2% hazard-rate default curve
    Handle<Quote> hazQuote(ext::shared_ptr<Quote>(new SimpleQuote(0.02)));
    ext::shared_ptr<DefaultProbabilityTermStructure> flatHaz(
        new FlatHazardRate(2, cal, hazQuote, dc365));
    Handle<DefaultProbabilityTermStructure> defaultCurve(flatHaz);

    // ---- 4. FlatHazardRate survival probability ----------------------------
    Date d5y = cal.advance(evalDate, Period(5, Years));
    Probability surv5y = flatHaz->survivalProbability(d5y);
    Real haz5y = flatHaz->hazardRate(d5y);
    std::cout << std::setprecision(6);
    std::cout << "surv5y=" << surv5y << "\n";
    std::cout << "haz5y=" << haz5y << "\n";

    // flat 3% discount curve
    Handle<YieldTermStructure> discCurve(
        ext::shared_ptr<YieldTermStructure>(
            new FlatForward(2, cal, 0.03, dc365)));

    // ---- 5. CreditDefaultSwap priced with MidPointCdsEngine ----------------
    Real recovery = 0.4;
    Schedule cdsSched(Date(20, June, 2021), Date(20, June, 2026),
                      Period(Quarterly), cal,
                      Following, Unadjusted,
                      DateGeneration::TwentiethIMM, false);
    CreditDefaultSwap cds(Protection::Buyer, 1.0e7, 0.01,
                          cdsSched, Following, Actual360());
    cds.setPricingEngine(ext::shared_ptr<PricingEngine>(
        new MidPointCdsEngine(defaultCurve, recovery, discCurve)));

    std::cout << std::setprecision(2);
    std::cout << "cds_npv=" << cds.NPV() << "\n";
    std::cout << std::setprecision(6);
    std::cout << "fair_spread=" << cds.fairSpread() << "\n";
    std::cout << std::setprecision(2);
    std::cout << "coupon_npv=" << cds.couponLegNPV() << "\n";
    std::cout << "default_npv=" << cds.defaultLegNPV() << "\n";

    // ---- 6. Convertible fixed-coupon bond ----------------------------------
    // equity process: spot 50, flat 3% rfr, 0% div yield, 20% vol
    Handle<Quote> spot(ext::shared_ptr<Quote>(new SimpleQuote(50.0)));
    Handle<YieldTermStructure> qTS(
        ext::shared_ptr<YieldTermStructure>(new FlatForward(2, cal, 0.0, dc365)));
    Handle<YieldTermStructure> rTS(
        ext::shared_ptr<YieldTermStructure>(new FlatForward(2, cal, 0.03, dc365)));
    Handle<BlackVolTermStructure> volTS(
        ext::shared_ptr<BlackVolTermStructure>(
            new BlackConstantVol(2, cal, 0.20, dc365)));
    ext::shared_ptr<GeneralizedBlackScholesProcess> bsm(
        new BlackScholesMertonProcess(spot, qTS, rTS, volTS));

    ext::shared_ptr<Exercise> exercise(
        new EuropeanExercise(Date(20, June, 2026)));
    Real conversionRatio = 1.5;
    std::vector<ext::shared_ptr<Callability> > noCall;
    std::vector<Rate> coupons(1, 0.05);
    Schedule bondSched(Date(20, June, 2021), Date(20, June, 2026),
                       Period(Annual), cal,
                       Following, Following,
                       DateGeneration::Backward, false);
    ConvertibleFixedCouponBond convBond(
        exercise, conversionRatio, noCall,
        Date(20, June, 2021), 2, coupons,
        Thirty360(Thirty360::BondBasis), bondSched, 100.0);
    Handle<Quote> creditSpread(ext::shared_ptr<Quote>(new SimpleQuote(0.01)));
    convBond.setPricingEngine(ext::shared_ptr<PricingEngine>(
        new BinomialConvertibleEngine<CoxRossRubinstein>(bsm, 128, creditSpread)));

    std::cout << std::setprecision(4);
    std::cout << "conv_npv=" << convBond.NPV() << "\n";

    return 0;
}
