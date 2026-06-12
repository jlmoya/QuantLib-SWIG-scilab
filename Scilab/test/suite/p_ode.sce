// Port of QuantLib-SWIG Python/test/test_ode.py (OdeTest) to the Scilab OO
// binding.  Carries the SAME expected values as upstream.
//
// Upstream drives QuantLib's AdaptiveRungeKutta via ql.RungeKutta(1e-8)(f, y0,
// x0, x1).  In the OO Scilab slice the RungeKutta callback surface is exposed as
// the free function odeSolve(rhsName, y0_rowvec, x1, x2, eps=1e-8, ...): a Scilab
// right-hand side `dy = rhs(x, y)` is passed BY NAME and called back (the
// scilaboo::ScilabArrayToArrayFunction adapter wrapped in an AdaptiveRungeKutta
// OdeFct).  The default eps is 1e-8, matching ql.RungeKutta(1e-8).
//
// test1dODE: y' = y, y(0)=1 integrated to x=1 -> e  (assertAlmostEqual ..., 5).
// test2dODE: y1'=y2, y2'=-y1, y(0)=[0,1] integrated to pi/2 -> [sin,cos]=[1,0];
//            upstream checks element [0] == 1.0  (assertAlmostEqual ..., 5).

exec(get_absolute_file_path("p_ode.sce") + "assert.sce", -1);
exec(get_absolute_file_path("p_ode.sce") + "../../out/loader.sce", -1);
suite_reset();

mprintf("RESULT-BEGIN\n");

// ----------------------------------------------------------------- test1dODE
// dy/dx = y, y(0)=1 -> y(1) = e
function dy=ode_exp(x, y)
    dy = y;
endfunction
yEnd = odeSolve("ode_exp", [1], 0, 1);     // eps defaults to 1e-8 (== RungeKutta(1e-8))
assert_close(yEnd(1), exp(1), 0.5e-5, "1d ODE dy/dx=y at x=1 == e");

// ----------------------------------------------------------------- test2dODE
// y1'=y2, y2'=-y1, y(0)=[0,1] -> y(pi/2) = [sin(pi/2), cos(pi/2)] = [1, 0]
function dy=ode_harm(x, y)
    dy = [y(2), -y(1)];
endfunction
yh = odeSolve("ode_harm", [0 1], 0, %pi/2);
assert_close(yh(1), 1.0, 0.5e-5, "2d ODE harmonic component[0] at pi/2 == 1.0");

suite_report("ode");
mprintf("RESULT-END\n");
