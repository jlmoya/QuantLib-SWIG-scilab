// Port of QuantLib-SWIG Python/test/test_integrals.py (IntegralTest) to the
// Scilab OO binding.  Carries the SAME six integrand cases and the SAME 1e-4
// tolerance as upstream.
//
// Upstream singleTest(I) integrates six functions over [a,b] and checks each
// result to abs tolerance 1e-4:
//     f(x)=1     on [0,1]      -> 1
//     f(x)=x     on [0,1]      -> 0.5
//     f(x)=x^2   on [0,1]      -> 1/3
//     f(x)=sin x on [0,pi]     -> 2
//     f(x)=cos x on [0,pi]     -> 0
//     f(x)=Gauss on [-10,10]   -> 1   (standard-normal pdf)
// run against SegmentIntegral(10000), TrapezoidIntegralDefault(1e-4,1000),
// SimpsonIntegral(1e-4,1000) and GaussKronrodAdaptive(1e-4).
//
// In the OO Scilab slice the integrator callback surface is exposed as two free
// functions that take the integrand BY NAME and call it back (scilaboo::
// ScilabRealFunction adapter): SimpsonIntegral_integrate(name, accuracy, maxIter,
// a, b) and GaussKronrodAdaptive_integrate(name, tol, maxEval, a, b).  Those two
// integrators are ported in full (all six cases each).
//
// SKIPPED integrators (no Scilab-callback helper is bound for them):
//   * testSegment   (ql.SegmentIntegral)          -- no SegmentIntegral_integrate
//   * testTrapezoid (ql.TrapezoidIntegralDefault)  -- no Trapezoid*_integrate
//   Only Simpson and Gauss-Kronrod expose the Real(Real) callback gateway, so the
//   Segment/Trapezoid sub-tests need an unbound feature and are not ported.
//
// NOTE on integrand bodies: the f(x)=1 and f(x)=x cases are written in their NATURAL
// verbatim forms -- `y=1` (a bare literal) and `y=x` (the input argument object returned
// unchanged).  These used to trip a lifetime double-free in the scilaboo::ScilabRealFunction
// output marshalling (the output aliased an interpreter-owned input temporary); that adapter
// now reads the result before freeing and dedups pointers across inputs U outputs (bug #2
// fixed), so the verbatim integrands are safe and exercise the aliasing path directly.

exec(get_absolute_file_path("p_integrals.sce") + "assert.sce", -1);
exec(get_absolute_file_path("p_integrals.sce") + "../../out/loader.sce", -1);
suite_reset();

mprintf("RESULT-BEGIN\n");

tol = 1e-4;

// six integrands (verbatim bare-literal / return-the-input bodies -- see header)
function y=i_one(x);   y = 1;              endfunction      // f(x)=1  (bare literal)
function y=i_x(x);     y = x;              endfunction      // f(x)=x  (returns the input)
function y=i_x2(x);    y = x*x;            endfunction      // f(x)=x^2
function y=i_sin(x);   y = sin(x);         endfunction      // f(x)=sin x
function y=i_cos(x);   y = cos(x);         endfunction      // f(x)=cos x
function y=i_gauss(x); y = exp(-x*x/2.0)/sqrt(2*%pi); endfunction  // standard-normal pdf

// ------------------------------------------------------ testSimpson (all six)
// SimpsonIntegral(1e-4, 1000)
assert_close(SimpsonIntegral_integrate("i_one",   tol, 1000, 0.0, 1.0),   1.0,     tol, "simpson f=1 on [0,1]");
assert_close(SimpsonIntegral_integrate("i_x",     tol, 1000, 0.0, 1.0),   0.5,     tol, "simpson f=x on [0,1]");
assert_close(SimpsonIntegral_integrate("i_x2",    tol, 1000, 0.0, 1.0),   1.0/3.0, tol, "simpson f=x^2 on [0,1]");
assert_close(SimpsonIntegral_integrate("i_sin",   tol, 1000, 0.0, %pi),   2.0,     tol, "simpson f=sin on [0,pi]");
assert_close(SimpsonIntegral_integrate("i_cos",   tol, 1000, 0.0, %pi),   0.0,     tol, "simpson f=cos on [0,pi]");
assert_close(SimpsonIntegral_integrate("i_gauss", tol, 1000, -10.0, 10.0), 1.0,    tol, "simpson Gauss on [-10,10]");

// ------------------------------------------------------ testKronrod (all six)
// GaussKronrodAdaptive(1e-4)  (maxEvaluations large enough for the adaptive rule)
assert_close(GaussKronrodAdaptive_integrate("i_one",   tol, 100000, 0.0, 1.0),   1.0,     tol, "kronrod f=1 on [0,1]");
assert_close(GaussKronrodAdaptive_integrate("i_x",     tol, 100000, 0.0, 1.0),   0.5,     tol, "kronrod f=x on [0,1]");
assert_close(GaussKronrodAdaptive_integrate("i_x2",    tol, 100000, 0.0, 1.0),   1.0/3.0, tol, "kronrod f=x^2 on [0,1]");
assert_close(GaussKronrodAdaptive_integrate("i_sin",   tol, 100000, 0.0, %pi),   2.0,     tol, "kronrod f=sin on [0,pi]");
assert_close(GaussKronrodAdaptive_integrate("i_cos",   tol, 100000, 0.0, %pi),   0.0,     tol, "kronrod f=cos on [0,pi]");
assert_close(GaussKronrodAdaptive_integrate("i_gauss", tol, 100000, -10.0, 10.0), 1.0,    tol, "kronrod Gauss on [-10,10]");

suite_report("integrals");
mprintf("RESULT-END\n");
