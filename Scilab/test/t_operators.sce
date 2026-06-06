// operator()->.call smoke test: the value/pricing-spine operations that the OO
// backend previously could NOT reach because it skipped every C++ operator.  The
// backend now exposes operator() as the NAMED method .call (and the common binary
// operators as plus/minus/...), so the distribution CDF/PDF, the interpolated value,
// and the payoff value are all callable from Scilab.
//
// Cross-checked value-for-value against native QuantLib (test/golden_operators.cpp,
// linked against the SAME Homebrew QuantLib 1.42.x the backend links against).  No
// value below is pinned by hand; each is produced by golden_operators.cpp and copied
// into expected/t_operators.out.
//
// What this proves now works under the OO backend (was unreachable before):
//   distributions : CumulativeNormalDistribution.call(x) (the standard-normal CDF) and
//                   NormalDistribution.call(x) (the standard-normal PDF) -- operator()(x).
//   interpolation : CubicNaturalSpline.call(x) -- the interpolated VALUE (operator()(x)),
//                   resolved on the Safe* backing class through method inheritance.
//   payoff        : PlainVanillaPayoff.call(price) -- the payoff VALUE (operator()(price)),
//                   resolved up the StrikedTypePayoff->TypePayoff->Payoff base chain.

exec(get_absolute_file_path("t_operators.sce") + "../out/loader.sce", -1);

mprintf("RESULT-BEGIN\n");

// --- distributions: operator() is the CDF / PDF VALUE (now .call) ---------------------
cnd = new_CumulativeNormalDistribution();
mprintf("cnd.call(0)=%.6f\n", cnd.call(0.0));   // standard-normal CDF at 0 = 0.5
mprintf("cnd.call(1)=%.6f\n", cnd.call(1.0));   // CDF at 1
nd = new_NormalDistribution();
mprintf("nd.call(0)=%.6f\n", nd.call(0.0));     // standard-normal PDF at 0

// --- interpolation: operator() is the interpolated VALUE (now .call) ------------------
spl = new_CubicNaturalSpline([1 2 3 4], [1 4 9 16]);   // (Array x, Array y)
mprintf("spl.call(2.5)=%.6f\n", spl.call(2.5));        // interpolated value at 2.5

// --- payoff: operator()(price) is the payoff VALUE (now .call) ------------------------
callPayoff = new_PlainVanillaPayoff(Option_Call, 100.0);
mprintf("call.payoff(120)=%.6f\n", callPayoff.call(120.0));   // max(120-100,0) = 20
mprintf("call.payoff(80)=%.6f\n", callPayoff.call(80.0));     // max(80-100,0)  = 0
putPayoff = new_PlainVanillaPayoff(Option_Put, 100.0);
mprintf("put.payoff(80)=%.6f\n", putPayoff.call(80.0));       // max(100-80,0)  = 20

mprintf("RESULT-END\n");
