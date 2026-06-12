// Port of QuantLib-SWIG Python/test/test_blackformula.py to the Scilab OO
// binding.  Carries the SAME market/option parameters and expected values as
// upstream.
//
// BlackFormulaTest setUp (Black-Scholes world):
//   type=Call, spot=100, strike=100, r=0.05, expiry=1,
//   forward = spot*exp(r*expiry), df = exp(-r*expiry),
//   vol = 0.2*sqrt(expiry)  (this is the stdDev passed to blackFormula),
//   displacement = 0.
//
// test_blackFormula: blackFormula(Call, strike, forward, vol, df, displacement)
//   == 10.4506 (delta 1e-4).  The free function blackFormula(enum,Real,Real,Real,
//   Real,Real) is emitted self-less by the OO slice -> blackFormula(...).
// test_black_formula_implied_stdev: blackFormulaImpliedStdDev(Call, strike,
//   forward, black_price=10.4506, df) == 0.2*sqrt(expiry) (delta 1e-4).
//
// SKIPPED -- BlackDeltaCalculatorTest (test_single_spot_delta,
//   test_spot_atm_delta_calculator): ql.BlackDeltaCalculator is NOT bound in the
//   OO slice (no new_BlackDeltaCalculator gateway; strikeFromDelta/atmStrike are
//   unreachable), so that whole TestCase needs an unbound feature.  The
//   DeltaVolQuote enums exist but the calculator that consumes them does not.

exec(get_absolute_file_path("p_blackformula.sce") + "assert.sce", -1);
exec(get_absolute_file_path("p_blackformula.sce") + "../../out/loader.sce", -1);
suite_reset();

mprintf("RESULT-BEGIN\n");

// ---- setUp parameters (identical to upstream) ----
option_type  = Option_Call;
spot         = 100.0;
strike       = 100.0;
risk_free    = 0.05;
expiry       = 1.0;
forward      = spot * exp(risk_free * expiry);
df           = exp(-risk_free * expiry);
vol          = 0.2 * sqrt(expiry);
displacement = 0.0;

// ----------------------------------------------------------- test_blackFormula
res = blackFormula(option_type, strike, forward, vol, df, displacement);
assert_close(res, 10.4506, 1e-4, "blackFormula BS price == 10.4506");

// ----------------------------------------------- test_black_formula_implied_stdev
black_price = 10.4506;
expected_isd = 0.2 * sqrt(expiry);
isd = blackFormulaImpliedStdDev(option_type, strike, forward, black_price, df);
assert_close(isd, expected_isd, 1e-4, "blackFormulaImpliedStdDev == 0.2*sqrt(T)");

suite_report("blackformula");
mprintf("RESULT-END\n");
