// Phase-2 (free functions): smoke-test the GLOBAL free functions from blackformula.i,
// now emitted by the OO backend as self-less Scilab gateways callable as funcName(args).
// These are closed-form Black/Bachelier helpers -- no market objects required.
//
// Scenario: optionType = Call, strike = 100, forward = 100, stdDev = 0.20, discount = 0.95.
//
// Every value is independently cross-checked against a native QuantLib C++ run
// (test/golden_blackformula.cpp); see expected/t_blackformula.out:
//   blackFormula(Call,100,100,0.20,0.95)                 = 7.567289
//   bachelierBlackFormula(Call,100,100,0.20,0.95)        = 0.075799
//   blackFormulaImpliedStdDev(Call,100,100,7.567289,0.95)= 0.200000  (round-trips blackFormula)
//   blackFormulaCashItmProbability(Call,100,100,0.20)    = 0.460172

exec(get_absolute_file_path("t_blackformula.sce") + "../out/loader.sce", -1);
mprintf("RESULT-BEGIN\n");

type     = Option_Call;
strike   = 100.0;
forward  = 100.0;
stdDev   = 0.20;
discount = 0.95;

// --- (a) Black (lognormal) option value: enum + 4 doubles (arity-5 overload) ---------
bf = blackFormula(type, strike, forward, stdDev, discount);
mprintf("blackFormula_call=%.6f\n", bf);

// --- (b) Bachelier (normal) option value: enum + 4 doubles ---------------------------
bach = bachelierBlackFormula(type, strike, forward, stdDev, discount);
mprintf("bachelierBlackFormula_call=%.6f\n", bach);

// --- (c) Implied stdDev round-trips (a): feed the (a) price back -> recover stdDev ----
isd = blackFormulaImpliedStdDev(type, strike, forward, bf, discount);
mprintf("blackFormulaImpliedStdDev_call=%.6f\n", isd);

// --- (d) Cash in-the-money probability: enum + 3 doubles (arity-4 overload) -----------
cashItm = blackFormulaCashItmProbability(type, strike, forward, stdDev);
mprintf("blackFormulaCashItmProbability_call=%.6f\n", cashItm);

mprintf("RESULT-END\n");
