// Port of QuantLib-SWIG Python/test/test_solvers1d.py (Solver1DTest) to the
// Scilab OO binding.  Carries the SAME objective (x^2-1, root=1), the SAME three
// accuracies (1e-4,1e-6,1e-8) and the SAME pass condition (|root-1| < accuracy)
// as upstream.
//
// Upstream loops over the bracketing solvers {Brent, Bisection, FalsePosition,
// Ridder, Secant} and the derivative solvers {Newton, NewtonSafe}, calling for
// each accuracy BOTH solve(f, acc, guess=1.5, step=0.1) (auto-bracketing) and
// solve(f, acc, guess=1.5, xMin=0.0, xMax=1.0) (bracketed).
//
// In the OO Scilab slice the 1-D root-finder callback surface is exposed as the
// free functions <Solver>_solve(name, accuracy, guess, xMin, xMax): a Scilab
// objective `y = f(x)` is passed BY NAME and called back (scilaboo::
// ScilabRealFunction adapter).  Only the BRACKETED 5-arg form is bound, for the
// five bracketing solvers; that is what we port (5 solvers x 3 accuracies).
//
// SKIPPED (need an unbound feature):
//   * the auto-bracketing solve(f, acc, guess, step) form -- only the 5-arg
//     bracketed overload <Solver>_solve(name, acc, guess, xMin, xMax) is bound
//     (there is no 4-arg guess+step gateway).
//   * Newton and NewtonSafe entirely -- they require a callback object exposing
//     BOTH value(x) and derivative(x) (upstream passes the Foo() instance); the
//     Scilab callback surface binds only a plain Real(Real) function, and no
//     Newton*_solve helper is generated.

exec(get_absolute_file_path("p_solvers1d.sce") + "assert.sce", -1);
exec(get_absolute_file_path("p_solvers1d.sce") + "../../out/loader.sce", -1);
suite_reset();

mprintf("RESULT-BEGIN\n");

// objective: f(x) = x^2 - 1, root in [0,1] is 1 (fresh value -> safe callback)
function y=f_poly(x)
    y = x*x - 1.0;
endfunction

accs = [1.0e-4, 1.0e-6, 1.0e-8];
guess = 1.5; xMin = 0.0; xMax = 1.0;

for k = 1:length(accs)
    acc = accs(k);
    tagk = " (acc=" + sprintf("%.0e", acc) + ")";

    rB = Brent_solve("f_poly", acc, guess, xMin, xMax);
    assert_true(abs(rB - 1.0) < acc, "Brent bracketed solve" + tagk);

    rBi = Bisection_solve("f_poly", acc, guess, xMin, xMax);
    assert_true(abs(rBi - 1.0) < acc, "Bisection bracketed solve" + tagk);

    rF = FalsePosition_solve("f_poly", acc, guess, xMin, xMax);
    assert_true(abs(rF - 1.0) < acc, "FalsePosition bracketed solve" + tagk);

    rR = Ridder_solve("f_poly", acc, guess, xMin, xMax);
    assert_true(abs(rR - 1.0) < acc, "Ridder bracketed solve" + tagk);

    rS = Secant_solve("f_poly", acc, guess, xMin, xMax);
    assert_true(abs(rS - 1.0) < acc, "Secant bracketed solve" + tagk);
end

suite_report("solvers1d");
mprintf("RESULT-END\n");
