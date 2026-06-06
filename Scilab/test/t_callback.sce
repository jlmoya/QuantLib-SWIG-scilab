// Scilab-function CALLBACK batch: pass a Scilab function BY NAME to QuantLib's
// 1-D solvers + integrators (scilaboo::ScilabRealFunction adapter, OO runtime header).
// Cross-checked value-for-value against native QuantLib (test/golden_callback.cpp,
// linked against the SAME Homebrew QuantLib 1.42.x the backend links against).
// No value below is pinned by hand; each is produced by golden_callback.cpp and copied
// into expected/t_callback.out.  All targets are analytic (sqrt(S); integrals of x^2,
// sin, exp), so the math is independently verifiable.
//
// What this proves: a Scilab function can be passed to C++ and called back -- once
// (single eval) and repeatedly (the solver/integrator drives it many times) -- with
// the numeric result returned to Scilab.  This closes the documented CALLBACK gap for
// the Real(Real) 1-D surface (root-finders + integrators).
exec(get_absolute_file_path("t_callback.sce") + "../out/loader.sce", -1);
mprintf("RESULT-BEGIN\n");

// objective for the root solvers: x^2 - S = 0  (root = sqrt(S))
S = 2;
function y=fsq(x)
  y = x*x - S;          // closes over S (=2)
endfunction

// All five 1-D solvers root-find the SAME Scilab function on [0,4], guess 1.0.
mprintf("brent_sqrt2=%.8f\n",         Brent_solve("fsq", 1e-12, 1.0, 0.0, 4.0));
mprintf("bisection_sqrt2=%.8f\n",     Bisection_solve("fsq", 1e-12, 1.0, 0.0, 4.0));
mprintf("falseposition_sqrt2=%.8f\n", FalsePosition_solve("fsq", 1e-12, 1.0, 0.0, 4.0));
mprintf("ridder_sqrt2=%.8f\n",        Ridder_solve("fsq", 1e-12, 1.0, 0.0, 4.0));
mprintf("secant_sqrt2=%.8f\n",        Secant_solve("fsq", 1e-12, 1.0, 0.0, 4.0));

S = 5;   // re-point the same function name at a new constant -> sqrt(5)
mprintf("brent_sqrt5=%.8f\n",         Brent_solve("fsq", 1e-12, 1.0, 0.0, 4.0));

// integrands
function y=fx2(x)
  y = x*x;
endfunction
function y=fsin(x)
  y = sin(x);
endfunction
function y=fexp(x)
  y = exp(x);
endfunction

// SimpsonIntegral(accuracy, maxIterations) integrate(name, a, b)
mprintf("simpson_x2_01=%.8f\n", SimpsonIntegral_integrate("fx2", 1e-10, 1000, 0.0, 1.0));
mprintf("simpson_x2_03=%.8f\n", SimpsonIntegral_integrate("fx2", 1e-10, 1000, 0.0, 3.0));

// GaussKronrodAdaptive(tolerance, maxEvaluations) integrate(name, a, b)
mprintf("gk_sin_0pi=%.8f\n", GaussKronrodAdaptive_integrate("fsin", 1e-10, 1000, 0.0, %pi));
mprintf("gk_exp_01=%.8f\n",  GaussKronrodAdaptive_integrate("fexp", 1e-10, 1000, 0.0, 1.0));

mprintf("RESULT-END\n");
