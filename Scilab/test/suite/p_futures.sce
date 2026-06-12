// Port of QuantLib-SWIG Python/test/test_futures.py (PerpetualFuturesTest) to the Scilab
// OO binding.  Prices a PerpetualFutures by discounted-cashflow (DiscountingPerpetual-
// FuturesEngine) and checks it against the closed-form analytic prices from
//   Ackerer, Hugonnier, Jermann (2024), "Perpetual Futures Pricing"
// reproduced inline below (the SAME formulae the upstream test evaluates in Python).
//
// Market (upstream): val date 20-Jun-2025; NullCalendar; ActualActual(ISDA);
//   flat_rate(r) = FlatForward(0, NullCalendar, makeQuoteHandle(r), ActualActual(ISDA));
//   domYC = YieldTermStructureHandle(flat_rate(domRate));
//   btcYC = YieldTermStructureHandle(flat_rate(btcYield));
//   spot  = QuoteHandle(SimpleQuote(spot));
//   engine = DiscountingPerpetualFuturesEngine(domYC, btcYC, spot,
//                [0.0], [fundingRate], [rateDiff], PiecewiseConstant).
//
// Six scenarios (4 discrete @ 3M funding, 2 continuous @ 0M funding) over the
// {Linear,Inverse} x {FundingWithPreviousSpot,FundingWithCurrentSpot} matrix, each
// asserted to the engine NPV with the upstream relative tolerance (1e-6).
//
// All enums/ctors are bound: PerpetualFutures(payoff, funding, freq, cal, dc);
// DiscountingPerpetualFuturesEngine(...,(InterpolationType)PiecewiseConstant);
// Period.length()/units() drive the analytic dt exactly as upstream.

exec(get_absolute_file_path("p_futures.sce") + "assert.sce", -1);
exec(get_absolute_file_path("p_futures.sce") + "../../out/loader.sce", -1);
suite_reset();

mprintf("RESULT-BEGIN\n");

DC  = new_ActualActual(ActualActual_ISDA);
CAL = new_NullCalendar();

Settings_instance().setEvaluationDate(new_Date(20, 6, 2025));

Linear  = PerpetualFutures_Linear;
Inverse = PerpetualFutures_Inverse;
PrevSpot = PerpetualFutures_FundingWithPreviousSpot;
CurrSpot = PerpetualFutures_FundingWithCurrentSpot;

// scenario rows: [payoff, funding, freqMonths, spot, domRate, btcYield, fundingRate, rateDiff, tol]
scen = list( ..
  list(Linear,  PrevSpot, 3, 10000.0, 0.04, 0.02, 0.01, 0.005, 1.0e-6), ..
  list(Linear,  CurrSpot, 3, 10000.0, 0.04, 0.02, 0.01, 0.005, 1.0e-6), ..
  list(Inverse, PrevSpot, 3, 10000.0, 0.04, 0.02, 0.01, 0.005, 1.0e-6), ..
  list(Inverse, CurrSpot, 3, 10000.0, 0.04, 0.02, 0.01, 0.005, 1.0e-6), ..
  list(Linear,  PrevSpot, 0, 10000.0, 0.04, 0.02, 0.20, 0.005, 1.0e-6), ..
  list(Inverse, PrevSpot, 0, 10000.0, 0.04, 0.02, 0.20, 0.005, 1.0e-6) );

for k = 1:size(scen)
    row = scen(k);
    payoff = row(1); funding = row(2); freqM = row(3);
    spotv = row(4); domR = row(5); btcY = row(6); fund = row(7); rdiff = row(8); tol = row(9);

    per = new_Period(freqM, TimeUnit_Months);
    pf  = new_PerpetualFutures(payoff, funding, per, CAL, DC);

    // flat_rate uses a plain double rate (the FlatForward(days, cal, rate, dc) gateway takes
    // a scalar, not a Handle<Quote>; a flat curve is identical -- cf. t_swap.sce note).
    domYC = new_YieldTermStructureHandle(new_FlatForward(0, CAL, domR, DC));
    btcYC = new_YieldTermStructureHandle(new_FlatForward(0, CAL, btcY, DC));
    spot  = new_QuoteHandle(new_SimpleQuote(spotv));

    eng = new_DiscountingPerpetualFuturesEngine(domYC, btcYC, spot, [0.0], [fund], [rdiff], ..
              DiscountingPerpetualFuturesEngine_PiecewiseConstant);
    pf.setPricingEngine(eng);
    npv = pf.NPV();

    // --- analytic price (Months -> dt in years; freq 0 => continuous limit) ----------
    len = per.length();
    if len > 0 then
        dt = len / 12.0;     // all discrete scenarios use Months
        if payoff == Linear then
            if funding == PrevSpot then
                // Eq. (12)
                expected = spotv * (fund - rdiff) * exp(btcY*dt) / ..
                           (exp(btcY*dt) - exp(domR*dt) + fund*exp(btcY*dt));
            else
                expected = spotv * (fund - rdiff) * exp(domR*dt) / ..
                           (exp(btcY*dt) - exp(domR*dt) + fund*exp(domR*dt));
            end
        else  // Inverse
            if funding == PrevSpot then
                // Proposition 2
                expected = spotv * ..
                    (exp(domR*dt) - exp(btcY*dt) + fund*exp(domR*dt)) / ..
                    (fund - rdiff) / exp(domR*dt);
            else
                expected = spotv * ..
                    (exp(domR*dt) - exp(btcY*dt) + fund*exp(btcY*dt)) / ..
                    (fund - rdiff) / exp(btcY*dt);
            end
        end
    else
        // continuous time (freq 0)
        if payoff == Linear then
            // Proposition 3
            expected = spotv * (fund - rdiff) / (btcY - domR + fund);
        else
            // Proposition 4
            expected = spotv * (domR - btcY + fund) / (fund - rdiff);
        end
    end

    // upstream uses a pure relative delta (tol*expected); assert that directly so the
    // tolerance matches the Python test exactly (the harness assert_close adds an abs
    // term we don't want here).
    assert_true(abs(npv - expected) <= tol * abs(expected), ..
                "PerpetualFutures scenario " + string(k) + " NPV vs analytic" + ..
                " (npv=" + sprintf("%.10g", npv) + " exp=" + sprintf("%.10g", expected) + ")");
end

suite_report("futures");
mprintf("RESULT-END\n");
