// Task 12 (the §5 combined done-scenario): price a European call whose risk-free
// term structure is the Task-11 deposit-bootstrapped PiecewiseFlatForward curve
// (NOT a flat curve).  Combines Task 10 (option pricing) + Task 11 (curve bootstrap)
// end-to-end from Scilab 2026, against the loaded QuantLib slice.  Reference: a small
// C++ program (test/golden_priced_on_curve.cpp) linked against the SAME Homebrew
// QuantLib that build.sh links the backend against.
//
// Scenario:
//   eval date     = 2023-06-15 ; settlementDays = 2 -> settlement = TARGET.advance
//   risk-free TS  = PiecewiseFlatForward bootstrapped from the 5 Task-11 deposits
//                   [(1M,4.581%),(2M,4.573%),(3M,4.557%),(6M,4.496%),(9M,4.490%)]
//                   dayCounter Actual360, calendar TARGET, ModifiedFollowing, eom=false
//                   (extrapolation enabled: deepest node is 9M ~0.76y, expiry is 1Y)
//   dividend q    = 0% flat (Actual365Fixed)
//   vol  sigma    = 20% flat (BlackConstantVol, TARGET, Actual365Fixed)
//   spot S        = 100 ; strike K = 100 ; type Call ; exercise = 2024-06-15 (1Y)
//
// Golden (Homebrew QuantLib, golden_priced_on_curve.cpp):
//   npv = 10.156877   delta = 0.625919   vega = 37.942013

exec(get_absolute_file_path("t_priced_on_curve.sce") + "../out/loader.sce", -1);
mprintf("RESULT-BEGIN\n");

// Enum values now come from the generated loader constants (no hard-coded ints):
// TimeUnit Days=0, Months=2 ; BusinessDayConvention ModifiedFollowing=1.
Days = TimeUnit_Days; Months = TimeUnit_Months;
ModifiedFollowing = BusinessDayConvention_ModifiedFollowing;
// 2b-2: Type_Call (Option::Type) not safely generated -- the OO backend names nested
// enums by their innermost enum name, so Option::Type::Call collides with
// Callability::Type::Call (=0, emitted later, last-write-wins). Keep hard-coded =1.
Option_Call = 1;
settlementDays = 2;

today    = new_Date(15, 6, 2023);
exercise = new_Date(15, 6, 2024);
Settings_instance().setEvaluationDate(today);        // pin the global evaluation date

// --- risk-free TS: bootstrap the deposit curve (as t_curve.sce) -------------
dcDep = new_Actual360();
cal   = new_TARGET();
settlement = cal.advance(today, settlementDays, Days);

function h = dep(rate, n)
    h = new_DepositRateHelper(new_QuoteHandle(new_SimpleQuote(rate/100)), ...
                              new_Period(n, Months), settlementDays, cal, ...
                              ModifiedFollowing, 0, dcDep);
endfunction

helpers = list(dep(4.581,1), dep(4.573,2), dep(4.557,3), dep(4.496,6), dep(4.490,9));
curve = new_PiecewiseFlatForward(settlement, helpers, dcDep);
curve.enableExtrapolation();               // 9M node < 1Y expiry -> flat-extrapolate

// --- the bootstrapped curve, wrapped as a Handle, IS the risk-free TS -------
rfHandle = new_YieldTermStructureHandle(curve);

// --- dividend + vol (flat) --------------------------------------------------
dc  = new_Actual365Fixed();
divTS = new_FlatForward(today, 0.0, dc);
vol   = new_BlackConstantVol(today, cal, 0.20, dc);

spot    = new_SimpleQuote(100.0);
hSpot   = new_QuoteHandle(spot);
hDivTS  = new_YieldTermStructureHandle(divTS);
hVol    = new_BlackVolTermStructureHandle(vol);

proc = new_BlackScholesMertonProcess(hSpot, hDivTS, rfHandle, hVol);

payoff = new_PlainVanillaPayoff(Option_Call, 100.0);
exer   = new_EuropeanExercise(exercise);
opt    = new_EuropeanOption(payoff, exer);

eng = new_AnalyticEuropeanEngine(proc);
opt.setPricingEngine(eng);

mprintf("npv=%.6f\n",   opt.NPV());
mprintf("delta=%.6f\n", opt.delta());
mprintf("vega=%.6f\n",  opt.vega());
mprintf("RESULT-END\n");
