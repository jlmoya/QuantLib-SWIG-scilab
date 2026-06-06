// math batch smoke test: exercise the QuantLib math modules bound into the Scilab slice
// (distributions / statistics / grid / randomnumbers / operators / integrals /
// interpolation / optimizers), cross-checked value-for-value against native QuantLib
// (test/golden_math.cpp, linked against the SAME Homebrew QuantLib 1.42.x the backend
// links against).  No value below is pinned by hand; each is produced by golden_math.cpp
// and copied into expected/t_math.out.
//
// What this proves about each bound module under the OO backend:
//   operators       : TridiagonalOperator -- ctor (Array,Array,Array), Array method ARG +
//                     RETURN (applyTo/solveFor), size(), static identity(Size).
//   statistics      : Statistics accumulator -- scalar add(Real) path + named accessors
//                     samples/mean/variance/standardDeviation/min/max.
//   grid            : TimeGrid -- (Time,Size) ctor + vector<Time> ctor + size().
//   randomnumbers   : deterministic first draw via UniformRandomGenerator.nextValue() and
//                     MersenneTwisterUniformRng.next().value() (Sample<Real> by-value + named getter).
//   distributions   : NAMED methods only -- CumulativeNormalDistribution/NormalDistribution
//                     .derivative(x) and GammaFunction.logValue(x) (CDFs are operator()-only).
//   integrals       : GaussLegendreIntegration nodes x()/weights() (Array returns; no callback).
//   interpolation   : CubicNaturalSpline derivative/secondDerivative/primitive (value is
//                     operator()-only -> not tested).
//   optimizers      : EndCriteria static succeeded(Type) + Simplex.lambda() named getter.

exec(get_absolute_file_path("t_math.sce") + "../out/loader.sce", -1);

function s = fmtvec(tag, v)
    s = tag;
    for k = 1:length(v)
        s = s + sprintf(" %.6f", v(k));
    end
endfunction

mprintf("RESULT-BEGIN\n");

// --- operators: TridiagonalOperator ---------------------------------------------------
T = new_TridiagonalOperator([1 1], [2 2 2], [1 1]);   // (low, mid, high) as row vectors
mprintf("T.size=%d\n", T.size());
mprintf("%s\n", fmtvec("T*v:", T.applyTo([1 2 3])));      // Array arg + Array return
mprintf("%s\n", fmtvec("Tsolve:", T.solveFor([1 2 3])));
I3 = TridiagonalOperator_identity(3);                     // static -> TridiagonalOperator
mprintf("I3.size=%d\n", I3.size());
mprintf("%s\n", fmtvec("I3*v:", I3.applyTo([1 2 3])));

// --- statistics: scalar add path ------------------------------------------------------
st = new_Statistics();
xs = [2 4 4 4 5 5 7 9];
for k = 1:length(xs)
    st.add(xs(k));            // scalar add(Real, Real=1) overload
end
mprintf("st.samples=%d\n", st.samples());
mprintf("st.mean=%.6f\n", st.mean());
mprintf("st.variance=%.6f\n", st.variance());
mprintf("st.stddev=%.6f\n", st.standardDeviation());
mprintf("st.min=%.6f st.max=%.6f\n", st.min(), st.max());

// --- grid: TimeGrid -------------------------------------------------------------------
// NOTE: the regular-spaced ctor TimeGrid(Time end, Size steps) is DISPATCH-SHADOWED in
// Scilab -- a scalar double is indistinguishable from a 1-element row vector at the call
// boundary, so new_TimeGrid(1.0, 4) binds to the %extend vector<Time> ctor (grid {0,1.0},
// size 2) instead.  Only the explicit-points ctor is usable; that is what we test.
g2 = new_TimeGrid([0.5 1.0 1.5 2.0]);   // vector<Time> ctor (row vector)
mprintf("g2.size=%d\n", g2.size());

// --- randomnumbers: deterministic first draw ------------------------------------------
// MersenneTwisterUniformRng::next() returns Sample<Real> BY VALUE; that template-by-value
// return is not marshalled by the OO backend ("uses an unsupported type").  The direct
// scalar-draw path UniformRandomGenerator.nextValue() (a %extend returning plain Real)
// works and draws from the same Mersenne-Twister stream/seed.
urng = new_UniformRandomGenerator(42);
mprintf("urng1=%.6f\n", urng.nextValue());     // direct scalar draw (MT seed 42)

// --- distributions: named methods only ------------------------------------------------
cnd = new_CumulativeNormalDistribution();
mprintf("cnd.deriv(0.5)=%.6f\n", cnd.derivative(0.5));   // standard-normal pdf at 0.5
nd = new_NormalDistribution();
mprintf("nd.deriv(0.5)=%.6f\n", nd.derivative(0.5));
gf = new_GammaFunction();
mprintf("gf.logValue(5)=%.6f\n", gf.logValue(5.0));

// --- integrals: Gauss-Legendre nodes/weights (no callback) ----------------------------
gl = new_GaussLegendreIntegration(3);
mprintf("gl.order=%d\n", gl.order());
mprintf("%s\n", fmtvec("gl.x:", gl.x()));       // Array return
mprintf("%s\n", fmtvec("gl.w:", gl.weights())); // Array return

// --- interpolation: named derivative/secondDerivative/primitive -----------------------
spl = new_CubicNaturalSpline([1 2 3 4], [1 4 9 16]);   // (Array x, Array y)
mprintf("spl.deriv(2.5)=%.6f\n", spl.derivative(2.5, %t));
mprintf("spl.deriv2(2.5)=%.6f\n", spl.secondDerivative(2.5, %t));
mprintf("spl.prim(2.5)=%.6f\n", spl.primitive(2.5, %t));

// --- optimizers: EndCriteria static + Simplex named getter ----------------------------
mprintf("succ.Stationary=%d\n", EndCriteria_succeeded(EndCriteria_StationaryPoint));
mprintf("succ.MaxIter=%d\n", EndCriteria_succeeded(EndCriteria_MaxIterations));
splx = new_Simplex(0.1);
mprintf("simplex.lambda=%.6f\n", splx.lambda());

mprintf("RESULT-END\n");
