// Port of QuantLib-SWIG Python/test/test_extrapolation.py (ExtrapolationTest) to
// the Scilab OO binding.
//
// Upstream (both tests) Richardson-extrapolate f(x)=exp(1+x) to x->1 and check
// the result == exp(1) to 4 decimals:
//   testKnownExpExtrapolation:   RichardsonExtrapolation(f, 0.01, 1.0)(4.0)
//   testUnknownExpExtrapolation: RichardsonExtrapolation(f, 0.01)(4.0, 2.0)
//
// BOTH assertions are SKIPPED -- they need an unbound feature:
//   ql.RichardsonExtrapolation is NOT constructible from the Scilab OO slice.
//   In SWIG/interpolation.i its only public constructor takes a Python callable
//   (PyObject* fct) under `#if defined(SWIGPYTHON)`; for every other target
//   (the `#else` branch, which the Scilab build follows) the constructor is
//   declared `private`.  Unlike the 1-D solvers / integrators / ODE -- which have
//   bespoke hand-written Scilab-function-callback free functions in the slice
//   (Brent_solve, SimpsonIntegral_integrate, odeSolve, ...) -- no analogous
//   RichardsonExtrapolation(name, delta_h, n) callback adapter is emitted, so an
//   instance can never be created and operator()(t) / operator()(t,s) are
//   unreachable.  Porting either assertion would require adding that adapter to
//   the backend, which is out of scope here.
//
// This test therefore runs no asserts; it records the skip explicitly in the
// result block (rather than silently reporting a hollow 0-check pass).

exec(get_absolute_file_path("p_extrapolation.sce") + "assert.sce", -1);
exec(get_absolute_file_path("p_extrapolation.sce") + "../../out/loader.sce", -1);
suite_reset();

mprintf("RESULT-BEGIN\n");
mprintf("SKIP: RichardsonExtrapolation is unbound (Python-only ctor; private otherwise) -- both ExtrapolationTest assertions skipped\n");
suite_report("extrapolation");
mprintf("RESULT-END\n");
