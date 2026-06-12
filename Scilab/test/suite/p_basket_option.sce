// Port of QuantLib-SWIG Python/test/test_basket_option.py (BasketOptionTest) to the
// Scilab OO binding.  Eval date = Date(26, October, 2024).
//
// test_basket_option has two sub-tests:
//
//  testThreeAssetSpreadOption -- SKIPPED IN FULL (every payoff/engine it needs is
//    unbound in this slice): AverageBasketPayoff, GeneralizedBlackScholesProcessVector,
//    ChoiBasketEngine, DengLiZhouBasketEngine, MCEuropeanBasketEngine,
//    FdndimBlackScholesVanillaEngine, UnsignedIntVector are none of them generated.
//
//  testTwoAssetSpreadOption -- spread option on two BlackProcess assets, put, K=10,
//    rho=-0.75, 6M European exercise; expected = 17.96241322097977. Upstream prices it
//    with 8 engines; the 4 that are bound in this slice are ported here (Kirk,
//    BjerksundStensland, OperatorSplitting First & Second, Fd2d), each at the SAME
//    decimal precision the upstream assertAlmostEqual uses. The ChoiBasketEngine,
//    DengLiZhouBasketEngine, FdndimBlackScholesVanillaEngine and MCEuropeanBasketEngine
//    assertions are skipped (those engines / the GeneralizedBlackScholesProcessVector /
//    UnsignedIntVector they need are not bound).
//
// Binding notes:
//   - BlackProcess(QuoteHandle, YieldTermStructureHandle, BlackVolTermStructureHandle),
//     SpreadBasketPayoff(payoff), BasketOption(payoff, exercise), KirkEngine,
//     BjerksundStenslandSpreadEngine, OperatorSplittingSpreadEngine(+First/Second),
//     Fd2dBlackScholesVanillaEngine are all bound.
//   - assertAlmostEqual(got, exp, N) == |got-exp| <= 0.5e-N. We reproduce that exactly
//     via assert_close(got-exp, 0, 0.5e-N, ...) (with exp=0 the suite's abs+rel
//     threshold collapses to the pure absolute bound), keeping upstream's per-engine N.

exec(get_absolute_file_path("p_basket_option.sce") + "assert.sce", -1);
exec(get_absolute_file_path("p_basket_option.sce") + "../../out/loader.sce", -1);
suite_reset();

// faithful reproduction of Python's assertAlmostEqual(got, exp, ndigits):
// |got - exp| <= 0.5 * 10^(-ndigits).
function assert_almost(got, exp, ndigits, msg)
    assert_close(got - exp, 0.0, 0.5 * 10^(-ndigits), msg);
endfunction

mprintf("RESULT-BEGIN\n");

today = new_Date(26, Month_October, 2024);
Settings_instance().setEvaluationDate(today);
dc = new_Actual365Fixed();

Months = TimeUnit_Months;

// build_process(s, v) := BlackProcess(QuoteHandle(SimpleQuote(s)),
//   YieldTermStructureHandle(FlatForward(today,0.05,Act365)),
//   BlackVolTermStructureHandle(BlackConstantVol(today,TARGET(),v,Act365)))
function p = build_process(s, v)
    p = new_BlackProcess(new_QuoteHandle(new_SimpleQuote(s)), ...
            new_YieldTermStructureHandle(new_FlatForward(today, 0.05, dc)), ...
            new_BlackVolTermStructureHandle(new_BlackConstantVol(today, new_TARGET(), v, dc)));
endfunction

// upstream: testThreeAssetSpreadOption is skipped in full -- AverageBasketPayoff,
// GeneralizedBlackScholesProcessVector, ChoiBasketEngine, DengLiZhouBasketEngine,
// MCEuropeanBasketEngine, FdndimBlackScholesVanillaEngine and UnsignedIntVector are all
// unbound in this slice.

// =================================================== testTwoAssetSpreadOption (17.9624)
p1  = build_process(100, 0.3);
p2  = build_process(90, 0.45);
rho = -0.75;

exercise = new_EuropeanExercise(today.plus(new_Period(6, Months)));
payoff   = new_PlainVanillaPayoff(Option_Put, 10.0);
basket_option = new_BasketOption(new_SpreadBasketPayoff(payoff), exercise);

expected = 17.96241322097977;

// ChoiBasketEngine / DengLiZhouBasketEngine assertions: upstream-only -- those engines
// (and GeneralizedBlackScholesProcessVector) are not bound. SKIPPED.

basket_option.setPricingEngine(new_KirkEngine(p1, p2, rho));
assert_almost(basket_option.NPV(), expected, 1, "KirkEngine NPV ~= 17.9624 (1 dp)");

basket_option.setPricingEngine(new_BjerksundStenslandSpreadEngine(p1, p2, rho));
assert_almost(basket_option.NPV(), expected, 2, "BjerksundStenslandSpreadEngine NPV ~= 17.9624 (2 dp)");

basket_option.setPricingEngine(new_OperatorSplittingSpreadEngine(p1, p2, rho, OperatorSplittingSpreadEngine_First));
assert_almost(basket_option.NPV(), expected, 1, "OperatorSplitting(First) NPV ~= 17.9624 (1 dp)");

basket_option.setPricingEngine(new_OperatorSplittingSpreadEngine(p1, p2, rho, OperatorSplittingSpreadEngine_Second));
assert_almost(basket_option.NPV(), expected, 2, "OperatorSplitting(Second) NPV ~= 17.9624 (2 dp)");

// FdndimBlackScholesVanillaEngine + MCEuropeanBasketEngine assertions: upstream-only --
// FdndimBlackScholesVanillaEngine / UnsignedIntVector / MCEuropeanBasketEngine are not
// bound. SKIPPED.

basket_option.setPricingEngine(new_Fd2dBlackScholesVanillaEngine(p1, p2, rho, 25, 25, 15));
assert_almost(basket_option.NPV(), expected, 1, "Fd2dBlackScholesVanillaEngine NPV ~= 17.9624 (1 dp)");

suite_report("basket_option");
mprintf("RESULT-END\n");
