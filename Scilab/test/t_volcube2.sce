// Phase-2b-2: construct a SabrSwaptionVolatilityCube from Scilab.  This exercises the
// two NEW ctor-arg marshalling capabilities the SABR/ZABR cube ctors need (and which
// previously blocked them, falling back to an unreachable flat ctor):
//   * std::vector<bool> ctor arg ("vecbool"): the cube's `isParameterFixed` flags arrive
//     from a Scilab boolean row vector [%f %t %f %f] (fix beta only).
//   * NESTED std::vector<std::vector<Handle<Quote>>> ctor arg ("vecvecvalobj"): the
//     `volSpreads` (vol smile) and `parametersGuess` (SABR alpha/beta/nu/rho) matrices
//     arrive from a Scilab list-of-lists of QuoteHandle _EObj and are rebuilt by value.
// The cube's volatility()/atmStrike()/smileSection() methods already bound (inherited
// from SwaptionVolatilityStructure); only the CTOR was blocked by these two arg types.
//
// Every value is cross-checked against a native QuantLib C++ run
// (test/golden_volcube2.cpp); see expected/t_volcube2.out.  No value is pinned by hand.
//
// Common market: eval date 2026-06-04, Act/365 Fixed, TARGET calendar.

exec(get_absolute_file_path("t_volcube2.sce") + "../out/loader.sce", -1);
mprintf("RESULT-BEGIN\n");

today = new_Date(4, 6, 2026);
Settings_instance().setEvaluationDate(today);
dc   = new_Actual365Fixed();
cal  = new_TARGET();
FOLL = BusinessDayConvention_Following;

// --- SwapIndex + short SwapIndex: EuriborSwapIsdaFixA on a flat 3% fwd curve ----------
fwdTS = new_FlatForward(today, 0.03, dc);
fwd   = new_YieldTermStructureHandle(fwdTS);
swapIndex      = new_EuriborSwapIsdaFixA(new_Period(5, TimeUnit_Years), fwd);
shortSwapIndex = new_EuriborSwapIsdaFixA(new_Period(1, TimeUnit_Years), fwd);

// --- ATM vol structure: flat 20% lognormal swaption vol -------------------------------
atmQuote = new_QuoteHandle(new_SimpleQuote(0.20));
atmVol   = new_SwaptionVolatilityStructureHandle(new_ConstantSwaptionVolatility(today, cal, FOLL, atmQuote, dc));

// --- cube grid: 2 option tenors (1Y,2Y) x 2 swap tenors (5Y,10Y) ----------------------
optionTenors = list(new_Period(1, TimeUnit_Years), new_Period(2, TimeUnit_Years));
swapTenors   = list(new_Period(5, TimeUnit_Years), new_Period(10, TimeUnit_Years));

// --- strike spreads (around ATM) + vol-spread smile -----------------------------------
strikeSpreads = [-0.02 -0.01 0.0 0.01 0.02];
volSpreadVals = [0.0060 0.0020 0.0 0.0025 0.0070];
// volSpreads: one inner list per (optionTenor x swapTenor) node -- 4 rows (2x2); each
// inner list is the 5 per-strike vol-spread QuoteHandles.  Same smile on every node.
function row=spreadRow()
    row = list();
    for j = 1:size(volSpreadVals, "*")
        row($+1) = new_QuoteHandle(new_SimpleQuote(volSpreadVals(j)));
    end
endfunction
volSpreads = list(spreadRow(), spreadRow(), spreadRow(), spreadRow());

// --- SABR parameters guess: alpha, beta, nu, rho per node (4 nodes) -------------------
guess = [0.05 0.50 0.40 0.00];
function row=guessRow()
    row = list();
    for k = 1:size(guess, "*")
        row($+1) = new_QuoteHandle(new_SimpleQuote(guess(k)));
    end
endfunction
parametersGuess = list(guessRow(), guessRow(), guessRow(), guessRow());

// --- isParameterFixed: fix beta only (Scilab BOOLEAN row vector -> std::vector<bool>) -
//     This is the std::vector<bool> capability under test (boolean row vector).
isParameterFixed = [%f %t %f %f];

// --- construct the SABR cube ----------------------------------------------------------
//   The two SCALAR bool args (vegaWeightedSmileFit, isAtmCalibrated) are passed as
//   numeric 0/1 (the established idiom for scalar-bool args in this binding; the cube's
//   isParameterFixed VECTOR is the std::vector<bool> capability exercised here).
vegaWeightedSmileFit = 0;
isAtmCalibrated      = 0;
cube = new_SabrSwaptionVolatilityCube(atmVol, optionTenors, swapTenors, strikeSpreads, ..
                                      volSpreads, swapIndex, shortSwapIndex, vegaWeightedSmileFit, ..
                                      parametersGuess, isParameterFixed, isAtmCalibrated);
cube.enableExtrapolation();

// --- queries (cross-checked vs native QuantLib; all via smileSection(Period,Period)) ---
//   smileSection(optionTenor, swapTenor) is the bound SwaptionVolatilityStructure
//   overload taking two Periods; the returned SmileSection's atmLevel()/volatility(strike)
//   are bound too.  These derived quantities prove the cube calibrated and the vol smile +
//   ATM level round-tripped through the vecvecvalobj/vecbool ctor args.
optTenor = new_Period(1, TimeUnit_Years);
swTenor  = new_Period(5, TimeUnit_Years);
smile = cube.smileSection(optTenor, swTenor);
atmK = smile.atmLevel();
mprintf("sabrcube_atmLevel=%.6f\n", atmK);
mprintf("sabrcube_vol_atm=%.6f\n", smile.volatility(atmK));
mprintf("sabrcube_vol_m100=%.6f\n", smile.volatility(atmK - 0.01));
mprintf("sabrcube_vol_p100=%.6f\n", smile.volatility(atmK + 0.01));
mprintf("sabrcube_smile_vol_p50=%.6f\n", smile.volatility(atmK + 0.005));

// --- ZabrSwaptionVolatilityCube: SAME ctor shape (vecvecvalobj + vecbool args) --------
//   Zabr's SABR-guess has 5 params per node (alpha, beta, nu, rho, gamma); beta fixed.
guessZ = [0.05 0.50 0.40 0.00 1.00];
function row=guessRowZ()
    row = list();
    for k = 1:size(guessZ, "*")
        row($+1) = new_QuoteHandle(new_SimpleQuote(guessZ(k)));
    end
endfunction
parametersGuessZ = list(guessRowZ(), guessRowZ(), guessRowZ(), guessRowZ());
isParameterFixedZ = [%f %t %f %f %f];
zcube = new_ZabrSwaptionVolatilityCube(atmVol, optionTenors, swapTenors, strikeSpreads, ..
                                       volSpreads, swapIndex, shortSwapIndex, 0, ..
                                       parametersGuessZ, isParameterFixedZ, 0);
zcube.enableExtrapolation();
zsmile = zcube.smileSection(optTenor, swTenor);
zAtmK = zsmile.atmLevel();
mprintf("zabrcube_atmLevel=%.6f\n", zAtmK);
mprintf("zabrcube_vol_atm=%.6f\n", zsmile.volatility(zAtmK));
mprintf("zabrcube_vol_p100=%.6f\n", zsmile.volatility(zAtmK + 0.01));

mprintf("RESULT-END\n");
