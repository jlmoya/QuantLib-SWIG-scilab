// C++ golden for the math batch (distributions / statistics / grid / randomnumbers /
// operators / integrals / interpolation / optimizers).  Linked against the SAME Homebrew
// QuantLib 1.42.x that quantlib-swig/Scilab/build.sh links the Scilab backend against
// (/opt/homebrew/lib/libQuantLib.dylib).
//
// Mirrors test/t_math.sce EXACTLY (same inputs, same printed quantities, same formatting)
// so every value printed by the Scilab smoke test can be diffed against the genuine
// QuantLib computation.  No value in t_math.sce is pinned by hand; each one is produced
// here and copied into expected/t_math.out.
//
// Scenario inputs:
//   TridiagonalOperator T: low=[1,1]  mid=[2,2,2]  high=[1,1]   (3x3, sub/diag/super)
//      v=[1,2,3]  ->  applyTo(v) ; rhs=[1,2,3] -> solveFor(rhs) ; identity(3)
//   Statistics: samples [2,4,4,4,5,5,7,9] (the classic population-stddev=2 set)
//   TimeGrid(1.0, 4)           -> size (=5: t0 + 4 steps)
//   TimeGrid([0.5,1.0,1.5,2.0])-> size
//   MersenneTwisterUniformRng(seed=42).next().value()    (1st draw, deterministic)
//   UniformRandomGenerator(seed=42).nextValue()          (1st draw, deterministic)
//   CumulativeNormalDistribution().derivative(0.5)   (== standard-normal pdf at 0.5)
//   NormalDistribution().derivative(0.5)             (pdf'(x) = -x*pdf(x))
//   GammaFunction().logValue(5.0)                    (== ln 4! = ln 24)
//   GaussLegendreIntegration(3): order, x() nodes, weights()
//   CubicNaturalSpline on x=[1,2,3,4], y=[1,4,9,16]: derivative/secondDerivative/primitive at 2.5
//   EndCriteria::succeeded(StationaryPoint)=true / succeeded(MaxIterations)=false
//   Simplex(0.1).lambda()
#include <ql/quantlib.hpp>
#include <iostream>
#include <iomanip>

using namespace QuantLib;

static void printArray(const char* tag, const Array& a) {
    std::cout << tag;
    for (Size i = 0; i < a.size(); ++i)
        std::cout << " " << a[i];
    std::cout << "\n";
}

int main() {
    std::cout << std::fixed << std::setprecision(6);

    // --- operators: TridiagonalOperator ---
    Array low(2), mid(3), high(2);
    low[0]=1; low[1]=1;
    mid[0]=2; mid[1]=2; mid[2]=2;
    high[0]=1; high[1]=1;
    TridiagonalOperator T(low, mid, high);
    std::cout << "T.size=" << T.size() << "\n";
    Array v(3); v[0]=1; v[1]=2; v[2]=3;
    printArray("T*v:", T.applyTo(v));
    Array rhs(3); rhs[0]=1; rhs[1]=2; rhs[2]=3;
    printArray("Tsolve:", T.solveFor(rhs));
    TridiagonalOperator I3 = TridiagonalOperator::identity(3);
    std::cout << "I3.size=" << I3.size() << "\n";
    printArray("I3*v:", I3.applyTo(v));

    // --- statistics: scalar add path ---
    Statistics st;
    double xs[8] = {2,4,4,4,5,5,7,9};
    for (int i=0;i<8;++i) st.add(xs[i]);
    std::cout << "st.samples=" << st.samples() << "\n";
    std::cout << "st.mean=" << st.mean() << "\n";
    std::cout << "st.variance=" << st.variance() << "\n";
    std::cout << "st.stddev=" << st.standardDeviation() << "\n";
    std::cout << "st.min=" << st.min() << " st.max=" << st.max() << "\n";

    // --- grid: TimeGrid (vector-of-points ctor; the (Time,Size) form is dispatch-shadowed
    // in Scilab -- a scalar double is read as a 1-element row vector, so it binds to the
    // %extend vector<Time> ctor; only the explicit-points ctor is used) ---
    std::vector<Time> pts; pts.push_back(0.5); pts.push_back(1.0); pts.push_back(1.5); pts.push_back(2.0);
    TimeGrid g2(pts.begin(), pts.end());
    std::cout << "g2.size=" << g2.size() << "\n";

    // --- randomnumbers: deterministic first draw via the direct-double path.
    // (MersenneTwisterUniformRng::next() returns Sample<Real> BY VALUE; that template-by-
    // value return is not marshalled by the OO backend, so we use UniformRandomGenerator's
    // %extend nextValue() which returns a plain Real.  Same Mersenne-Twister stream/seed.) ---
    PseudoRandom::urng_type urng(42);
    std::cout << "urng1=" << urng.next().value << "\n";

    // --- distributions: named methods only (operator() CDFs not callable from Scilab) ---
    CumulativeNormalDistribution cnd;
    std::cout << "cnd.deriv(0.5)=" << cnd.derivative(0.5) << "\n";   // == pdf(0.5)
    NormalDistribution nd;
    std::cout << "nd.deriv(0.5)=" << nd.derivative(0.5) << "\n";
    GammaFunction gf;
    std::cout << "gf.logValue(5)=" << gf.logValue(5.0) << "\n";

    // --- integrals: Gauss-Legendre nodes/weights (the no-callback surface) ---
    GaussLegendreIntegration gl(3);
    std::cout << "gl.order=" << gl.order() << "\n";
    printArray("gl.x:", gl.x());
    printArray("gl.w:", gl.weights());

    // --- interpolation: named derivative/secondDerivative/primitive (value is operator()-only) ---
    Array ix(4), iy(4);
    ix[0]=1; ix[1]=2; ix[2]=3; ix[3]=4;
    iy[0]=1; iy[1]=4; iy[2]=9; iy[3]=16;
    CubicNaturalSpline spline(ix.begin(), ix.end(), iy.begin());
    spline.enableExtrapolation();
    std::cout << "spl.deriv(2.5)=" << spline.derivative(2.5) << "\n";
    std::cout << "spl.deriv2(2.5)=" << spline.secondDerivative(2.5) << "\n";
    std::cout << "spl.prim(2.5)=" << spline.primitive(2.5) << "\n";

    // --- optimizers: EndCriteria static + Simplex named getter ---
    std::cout << "succ.Stationary=" << (EndCriteria::succeeded(EndCriteria::StationaryPoint) ? 1 : 0) << "\n";
    std::cout << "succ.MaxIter=" << (EndCriteria::succeeded(EndCriteria::MaxIterations) ? 1 : 0) << "\n";
    Simplex splx(0.1);
    std::cout << "simplex.lambda=" << splx.lambda() << "\n";

    return 0;
}
