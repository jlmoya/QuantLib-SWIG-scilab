// C++ golden for the Scilab-function CALLBACK optimizer + ODE batch.
// Linked against the SAME Homebrew QuantLib 1.42.x that quantlib-swig/Scilab/build.sh
// links the Scilab backend against (/opt/homebrew/lib/libQuantLib.dylib).
//
// Mirrors test/t_optimize.sce EXACTLY (same cost/residual/rhs functions, same inputs,
// same printed quantities, same formatting).  In Scilab the objective/rhs is a Scilab
// function passed BY NAME to C++ via scilaboo::ScilabArrayFunction /
// ScilabArrayToArrayFunction (wrapped in QuantLib::CostFunction / an OdeFct); here it is
// the equivalent native C++ functor.  Every value printed by t_optimize.sce is produced
// here and copied into expected/t_optimize.out.  All targets are analytic:
//
//   quadratic (v1-3)^2+(v2-5)^2 minimized -> [3,5]      (Simplex / ConjugateGradient / BFGS)
//   least-squares residuals [v1-3, v2-5] -> [3,5]       (LevenbergMarquardt)
//   Rosenbrock residuals [10(v2-v1^2), 1-v1] -> [1,1]   (LevenbergMarquardt)
//   ODE y'=y, y(0)=1 at x=1 -> e = 2.718282
//   ODE system y1'=y2, y2'=-y1, y(0)=[0,1] at pi/2 -> [sin, cos] = [1, 0]
//
// Build (manual; the harness diffs Scilab output vs the baked expected/ file):
//   clang++ -std=c++17 -I/opt/homebrew/include golden_optimize.cpp \
//       -L/opt/homebrew/lib -lQuantLib -o /tmp/golden_optimize && /tmp/golden_optimize
#include <ql/quantlib.hpp>
#include <cmath>
#include <iostream>
#include <iomanip>
#include <vector>

using namespace QuantLib;

namespace {

// Scalar cost: (v1-3)^2 + (v2-5)^2.  values() length-1 (drives value()).
class Quad : public CostFunction {
  public:
    Real value(const Array& v) const override {
        return (v[0]-3.0)*(v[0]-3.0) + (v[1]-5.0)*(v[1]-5.0);
    }
    Array values(const Array& v) const override { return Array(1, value(v)); }
};

// Residual cost [v1-3, v2-5]; value() = default sqrt(mean(r^2)).
class Res : public CostFunction {
  public:
    Array values(const Array& v) const override {
        Array r(2); r[0] = v[0]-3.0; r[1] = v[1]-5.0; return r;
    }
};

// Rosenbrock residuals [10(v2-v1^2), 1-v1].
class Rosen : public CostFunction {
  public:
    Array values(const Array& v) const override {
        Array r(2); r[0] = 10.0*(v[1]-v[0]*v[0]); r[1] = 1.0-v[0]; return r;
    }
};

Array minimize(CostFunction& f, const Array& x0, OptimizationMethod& m, EndCriteria& ec) {
    NoConstraint c;
    Problem p(f, c, x0);
    m.minimize(p, ec);
    return p.currentValue();
}

}  // namespace

int main() {
    std::cout << std::fixed << std::setprecision(5);
    std::cout << "RESULT-BEGIN\n";

    Array x0(2); x0[0] = 0.0; x0[1] = 0.0;

    Quad quad;
    { Simplex m(0.1);            EndCriteria ec(1000,100,1e-8,1e-8,1e-8);
      Array x = minimize(quad, x0, m, ec);
      std::cout << "simplex=" << x[0] << "," << x[1] << "\n"; }
    { ConjugateGradient m;       EndCriteria ec(1000,100,1e-8,1e-8,1e-8);
      Array x = minimize(quad, x0, m, ec);
      std::cout << "cg=" << x[0] << "," << x[1] << "\n"; }
    { BFGS m;                    EndCriteria ec(1000,100,1e-8,1e-8,1e-8);
      Array x = minimize(quad, x0, m, ec);
      std::cout << "bfgs=" << x[0] << "," << x[1] << "\n"; }

    Res res;
    { LevenbergMarquardt m(1e-10,1e-10,1e-10); EndCriteria ec(1000,100,1e-10,1e-10,1e-10);
      Array x = minimize(res, x0, m, ec);
      std::cout << "lm=" << x[0] << "," << x[1] << "\n"; }

    Rosen rosen;
    Array xr(2); xr[0] = -1.2; xr[1] = 1.0;
    { LevenbergMarquardt m(1e-10,1e-10,1e-10); EndCriteria ec(10000,1000,1e-12,1e-12,1e-12);
      NoConstraint c; Problem p(rosen, c, xr); m.minimize(p, ec);
      Array x = p.currentValue();
      std::cout << "rosen=" << x[0] << "," << x[1] << "\n"; }

    std::cout << std::setprecision(6);
    // ODE y'=y, y(0)=1 -> y(1)=e
    {
        AdaptiveRungeKutta<Real> rk(1e-8, 1e-4, 0.0);
        AdaptiveRungeKutta<Real>::OdeFct f =
            [](const Real, const std::vector<Real>& y){ return std::vector<Real>(y); };
        std::vector<Real> y0(1, 1.0);
        std::vector<Real> ye = rk(f, y0, 0.0, 1.0);
        std::cout << "ode_exp1=" << ye[0] << "\n";
    }
    // ODE system y1'=y2, y2'=-y1, y(0)=[0,1] -> y(pi/2)=[1,0]
    {
        AdaptiveRungeKutta<Real> rk(1e-8, 1e-4, 0.0);
        AdaptiveRungeKutta<Real>::OdeFct f =
            [](const Real, const std::vector<Real>& y){
                std::vector<Real> dy(2); dy[0] = y[1]; dy[1] = -y[0]; return dy; };
        std::vector<Real> y0(2); y0[0] = 0.0; y0[1] = 1.0;
        std::vector<Real> ye = rk(f, y0, 0.0, M_PI/2.0);
        std::cout << "ode_sin=" << ye[0] << " ode_cos=" << ye[1] << "\n";
    }

    std::cout << "RESULT-END\n";
    return 0;
}
