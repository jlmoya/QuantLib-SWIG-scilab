// Task 10: price a European call under Black-Scholes (flat term structures) from
// Scilab 2026, against the loaded QuantLib slice.  Reference: the analytic
// Black-Scholes closed form (cross-checked against QuantLib AnalyticEuropeanEngine).
//
// Scenario (canonical textbook vanilla European call):
//   spot S      = 100
//   strike K    = 100
//   risk-free r = 5%   (flat, Actual365Fixed, continuous)
//   dividend q  = 0%   (flat)
//   vol  sigma  = 20%  (flat, BlackConstantVol)
//   eval date   = 2026-06-04 ; exercise = 2027-06-04 (365 days -> T = 1.0)
//   type        = Call
//
// Golden (Black-Scholes closed form):
//   npv   = 10.450584   delta = 0.636831   gamma = 0.018762   vega = 37.524035
//   theta = -6.414028   rho   = 53.232482

exec(get_absolute_file_path("t_european.sce") + "../out/loader.sce", -1);
mprintf("RESULT-BEGIN\n");

// 2b-2: Type_Call (Option::Type) not safely generated -- the OO backend names nested
// enums by their innermost enum name, so Option::Type::Call collides with
// Callability::Type::Call (=0, emitted later, last-write-wins). Keep hard-coded =1.
Option_Call = 1;   // QuantLib::Option::Call

today    = new_Date(4, 6, 2026);
exercise = new_Date(4, 6, 2027);

Settings_instance().setEvaluationDate(today);   // pin the global evaluation date

dc  = new_Actual365Fixed();
cal = new_TARGET();

spot = new_SimpleQuote(100.0);
rTS  = new_FlatForward(today, 0.05, dc);
qTS  = new_FlatForward(today, 0.00, dc);
vol  = new_BlackConstantVol(today, cal, 0.20, dc);

hSpot = new_QuoteHandle(spot);
hRTS  = new_YieldTermStructureHandle(rTS);
hQTS  = new_YieldTermStructureHandle(qTS);
hVol  = new_BlackVolTermStructureHandle(vol);

proc = new_BlackScholesMertonProcess(hSpot, hQTS, hRTS, hVol);

payoff = new_PlainVanillaPayoff(Option_Call, 100.0);
exer   = new_EuropeanExercise(exercise);
opt    = new_EuropeanOption(payoff, exer);

eng = new_AnalyticEuropeanEngine(proc);
opt.setPricingEngine(eng);

mprintf("npv=%.6f\n",   opt.NPV());
mprintf("delta=%.6f\n", opt.delta());
mprintf("gamma=%.6f\n", opt.gamma());
mprintf("vega=%.6f\n",  opt.vega());
mprintf("theta=%.6f\n", opt.theta());
mprintf("rho=%.6f\n",   opt.rho());
mprintf("RESULT-END\n");
