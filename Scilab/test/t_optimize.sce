// Scilab-function CALLBACK: optimizers (Array->Real cost) + vector ODE (Array->Array rhs).
// A Scilab cost / residual / ODE-rhs function is passed BY NAME to C++, which calls it back
// repeatedly (scilaboo::ScilabArrayFunction / ScilabArrayToArrayFunction adapters, OO runtime
// header; wrapped in QuantLib::CostFunction / an AdaptiveRungeKutta OdeFct in the slice).
// Cross-checked value-for-value against native QuantLib (test/golden_optimize.cpp, linked
// against the SAME Homebrew QuantLib 1.42.x).  Every value is analytic:
//
//   minimize  (v1-3)^2+(v2-5)^2 -> [3,5]      via Simplex / ConjugateGradient / BFGS
//   minimizeLeastSquares residuals [v1-3,v2-5] -> [3,5]      via LevenbergMarquardt
//   minimizeLeastSquares Rosenbrock [10(v2-v1^2),1-v1] -> [1,1]   via LevenbergMarquardt
//   odeSolve y'=y, y(0)=1 at x=1 -> e
//   odeSolve system y1'=y2, y2'=-y1, y(0)=[0,1] at pi/2 -> [sin, cos] = [1, 0]
//
// This closes the documented CALLBACK gap for the multidimensional Array->Real surface
// (QuantLib optimizers) and the Array->Array surface (vector ODE right-hand sides).
exec(get_absolute_file_path("t_optimize.sce") + "../out/loader.sce", -1);
mprintf("RESULT-BEGIN\n");

// ---- (a) scalar-cost minimizers: quadratic with minimum at [3,5] ----
function y=quad(v)
  y = (v(1)-3)^2 + (v(2)-5)^2;       // analytic minimum [3,5], value 0
endfunction
xs = minimize("quad", [0 0], new_Simplex(0.1), ...
              new_EndCriteria(1000,100,1e-8,1e-8,1e-8), new_NoConstraint());
mprintf("simplex=%.5f,%.5f\n", xs(1), xs(2));
xc = minimize("quad", [0 0], new_ConjugateGradient(), ...
              new_EndCriteria(1000,100,1e-8,1e-8,1e-8), new_NoConstraint());
mprintf("cg=%.5f,%.5f\n", xc(1), xc(2));
xb = minimize("quad", [0 0], new_BFGS(), ...
              new_EndCriteria(1000,100,1e-8,1e-8,1e-8), new_NoConstraint());
mprintf("bfgs=%.5f,%.5f\n", xb(1), xb(2));

// ---- (b) least-squares (LevenbergMarquardt) on a residual vector ----
function r=res(v)
  r = [v(1)-3, v(2)-5];               // sum(r.^2)->0 at [3,5]
endfunction
xl = minimizeLeastSquares("res", [0 0], new_LevenbergMarquardt(1e-10,1e-10,1e-10), ...
                          new_EndCriteria(1000,100,1e-10,1e-10,1e-10), new_NoConstraint());
mprintf("lm=%.5f,%.5f\n", xl(1), xl(2));

// Rosenbrock as a least-squares residual: minimum [1,1].
function r=rosen(v)
  r = [10*(v(2)-v(1)^2), 1-v(1)];
endfunction
xr = minimizeLeastSquares("rosen", [-1.2 1.0], new_LevenbergMarquardt(1e-10,1e-10,1e-10), ...
                          new_EndCriteria(10000,1000,1e-12,1e-12,1e-12), new_NoConstraint());
mprintf("rosen=%.5f,%.5f\n", xr(1), xr(2));

// ---- (c) vector ODE via AdaptiveRungeKutta ----
function dy=rhs(x,y)
  dy = y;                             // y'=y, y(0)=1 -> y(1)=e
endfunction
ye = odeSolve("rhs", [1], 0, 1);
mprintf("ode_exp1=%.6f\n", ye(1));

function dy=harm(x,y)
  dy = [y(2), -y(1)];                 // y1'=y2, y2'=-y1, y(0)=[0,1] -> [sin,cos]
endfunction
yh = odeSolve("harm", [0 1], 0, %pi/2);
mprintf("ode_sin=%.6f ode_cos=%.6f\n", yh(1), yh(2));

mprintf("RESULT-END\n");
