%module sciquantlib

// Pull in all QuantLib headers first, before any common.i %{ %} blocks that use
// QuantLib types (Error, Handle, Integer, ...).  This %{ %} block is emitted into
// the generated wrapper before the downstream %include blocks.
//
// Scilab's headers define macros that clash with QuantLib names:
//   core_math.h  : Abs, Min, Max, Log, Exp, Sqrt, Sign
//   localization.h: _d(Domain,String) -> dgettext
// We must #undef them before including ql/quantlib.hpp.
%{
#ifdef Abs
#  undef Abs
#endif
#ifdef Min
#  undef Min
#endif
#ifdef Max
#  undef Max
#endif
#ifdef Log
#  undef Log
#endif
#ifdef Exp
#  undef Exp
#endif
#ifdef Sqrt
#  undef Sqrt
#endif
#ifdef Sign
#  undef Sign
#endif
// localization.h defines _d(Domain,String) which clashes with local Date variables in calendar.hpp
#ifdef _d
#  undef _d
#endif
#include <ql/quantlib.hpp>

// The Scilab-OO runtime (scilaboo_runtime.hxx, included earlier) declares its own
// `namespace ext` with only the boost smart-pointer aliases (it cannot depend on
// QuantLib). QuantLib code wrapped here uses ext::optional / ext::nullopt / ext::function
// etc. from QuantLib::ext. Now that <ql/quantlib.hpp> is included, fold those names into
// the global `ext` namespace so the generated wrappers compile under SWIGSCILAB.
namespace ext {
    using QuantLib::ext::optional;
    using QuantLib::ext::nullopt;
}

// The Heston-HullWhite engines (options.i: AnalyticHestonHullWhiteEngine, AnalyticH1HWEngine,
// FdHestonHullWhiteVanillaEngine) declare ctor args as ext::shared_ptr<HullWhite> /
// ext::shared_ptr<HullWhiteProcess> -- spelled UNQUALIFIED.  options.i's using-declaration only
// brings the engine NAME into the wrapper scope, not the pointee HullWhite (whose
// using QuantLib::HullWhite lives in shortratemodels.i, which this slice does NOT include) --
// so the emitted ctor gateway referenced an unresolved HullWhite.  HullWhiteProcess IS in scope
// (stochasticprocess.i is included before options.i).  Folding HullWhite into the wrapper scope
// here (it is a real QuantLib class fully declared by ql/quantlib.hpp above, no Scilab-macro
// clash) lets the engine ctor gateways compile.  NB: a HullWhite model object cannot be
// CONSTRUCTED from Scilab (shortratemodels.i is out of slice), so the AnalyticHestonHullWhite /
// H1HW engines are build-only (no Scilab ctor arg to supply the model);
// FdHestonHullWhiteVanillaEngine takes a HullWhiteProcess (which IS bound) and is fully
// constructible + priceable.
using QuantLib::HullWhite;

// NOTE on QuantLib::Null:  many engine %extend builder ctors use Null<Size>() /
// Null<Real>() (and -Null<Real>()) as default-arg values, emitted verbatim into the
// generated wrapper.  We do NOT do `using QuantLib::Null;` here: Scilab's
// <ExternalObjects.h> declares a global enum constant `Null` (SAE_NULL), so a global
// using-declaration clashes with it (and bare `Null<...>` would bind to the enumerator,
// not the template).  Instead the Scilab-OO backend qualifies the bare `Null<` token to
// `QuantLib::Null<` when it materializes the %extend-ctor helper signature.  No
// wrapper-scope using-declaration is needed.
%}

%include exception.i
%exception { try { $action } catch (const std::exception& e) { SWIG_exception(SWIG_RuntimeError, e.what()); } }
%include stl.i

// Make doubleOrNull/intOrNull visible to SWIG as plain double/int so that
// parameters of those types (e.g. SimpleQuote::setValue) are marshalled as
// doubles by the Scilab-OO backend.  null.i uses %{ %} blocks (C code only)
// for SWIGSCILAB, so SWIG itself never sees the typedefs without this.
typedef double doubleOrNull;
typedef int    intOrNull;

// Suppress %extend-only Python special methods: our OO backend calls them as native
// C++ members but they only exist as SWIG %extend free-functions.  Suppressing avoids
// a compile error; the methods simply won't appear on the Scilab OO object (a Task-A item).
%ignore QuantLib::Period::__str__;
%ignore QuantLib::Period::__repr__;
%ignore QuantLib::Period::__neg__;
%ignore QuantLib::Period::__eq__;
%ignore QuantLib::Period::__ne__;
%ignore QuantLib::Date::__str__;
%ignore QuantLib::Date::__repr__;
%ignore QuantLib::Date::__hash__;
%ignore QuantLib::Date::__lt__;
%ignore QuantLib::Date::__gt__;
%ignore QuantLib::Date::__le__;
%ignore QuantLib::Date::__ge__;
%ignore QuantLib::Date::__eq__;
%ignore QuantLib::Date::__ne__;
%ignore QuantLib::Date::__add__;
%ignore QuantLib::Date::__sub__;
%ignore QuantLib::Date::__inc__;
%ignore QuantLib::Date::__dec__;
%ignore QuantLib::Date::__iadd__;
%ignore QuantLib::Date::__isub__;
// ISO() is another %extend method that doesn't exist natively
%ignore QuantLib::Date::ISO;

// Non-spine index/quote types pulled in transitively by marketelements/indexes.i.
// SwapIndex / SwapSpreadIndex constructors take shared_ptr<Derived> args (e.g.
// shared_ptr<IborIndex>) whose stored hierarchy-root cast (to Observable) did not match
// the ctor signature.  2b-2: the OO backend now recovers shared_ptr<Base>/shared_ptr<Derived>
// ctor args via dynamic_cast through the stored root, so SwapIndex/SwapSpreadIndex are
// UN-ignored here -- this unblocks CMS coupons/bonds, Gaussian1dModel::swapRate/swapAnnuity,
// and the swaption vol cubes.
// LastFixingQuote / FuturesConvAdjustmentQuote remain ignored (still non-spine quote types).
%ignore LastFixingQuote;
%ignore FuturesConvAdjustmentQuote;
%ignore QuantLib::LastFixingQuote;
%ignore QuantLib::FuturesConvAdjustmentQuote;

// Non-spine model/engine/vol classes dragged in transitively via options.i ->
// dividends/calibratedmodel/LFM/vol-curves.  Not part of the European-option spine
// (we only need the analytic European engine + Black-Scholes process).  Ignoring
// them removes the constructor/extend-template wrappers that don't compile.
// The .i files declare these with a `using QuantLib::X;` + bare `class X`, so SWIG
// registers the unqualified name; %ignore must use the unqualified spelling.
%ignore CmsMarketCalibration;            // ctor takes non-const lvalue refs
%ignore AnalyticHestonEngine;            // ::OptimalAlpha ctor wants raw engine ptr; std::complex mismatches
// FdHestonHullWhiteVanillaEngine: was %ignore'd "unqualified HullWhite typedef".  The real
// cause was the UNQUALIFIED `HullWhite`/`HullWhiteProcess` pointee names in the emitted ctor
// gateway (shortratemodels.i out of slice -> no `using QuantLib::HullWhite;`).  `HullWhite` is
// now folded into the wrapper scope above (and HullWhiteProcess is already in scope via
// stochasticprocess.i), so the ctor gateway compiles.  HullWhiteProcess IS bound, so this
// engine is fully constructible + priceable from Scilab.  UN-ignored.
//   %ignore FdHestonHullWhiteVanillaEngine;
// BlackVarianceCurve / BlackVarianceSurface / SwaptionVolatilityMatrix /
// SabrSwaptionVolatilityCube / ZabrSwaptionVolatilityCube were %ignore'd because each
// has a %extend method/ctor with a DEFAULTED arg whose body references it (e.g.
// setInterpolation(const std::string& x=""), smileSection(...) with an `extrapolate`
// default).  SWIG default-arg expansion emits a reduced overload whose body kept the
// dropped param -> "use of undeclared identifier".  2b-2: the OO backend now binds the
// dropped defaulted args to their default values inside the reduced %extend helper, so
// these are UN-ignored and bind.
// 2b-2 (vol-cube CTOR batch): the SABR/ZABR swaption-vol-cube CONSTRUCTORS additionally
// take a std::vector<bool> isParameterFixed ("vecbool") and TWO nested
// std::vector<std::vector<Handle<Quote>>> matrices (volSpreads, parametersGuess --
// "vecvecvalobj").  Both ctor-arg shapes are now first-class in the OO backend (vector<bool>
// marshalled from a Scilab boolean/numeric row vector; the nested list-of-lists of _EObj
// rebuilt by value via the single-level vecvalobj reader per inner row), so the SABR/ZABR
// cube ctors are now CONSTRUCTIBLE from Scilab (previously the ctor silently fell back to an
// unreachable flat overload).  See test/t_volcube2.sce (+ native golden_volcube2.cpp): both
// cubes construct and their smileSection()/volatility() match QuantLib exactly.
// AnalyticHestonHullWhiteEngine / AnalyticH1HWEngine: were %ignore'd "unqualified HullWhite
// typedef".  Same root cause + fix as FdHestonHullWhiteVanillaEngine above (the unqualified
// `ext::shared_ptr<HullWhite>` pointee now resolves via the wrapper-scope `using
// QuantLib::HullWhite;`).  The ctor gateways compile.  NB: a HullWhite *model* cannot be
// CONSTRUCTED from Scilab (shortratemodels.i is out of slice), so these two are build-only
// (no Scilab arg to supply the HullWhite model); they register but are not driven in t_tails.
// UN-ignored (they build).
//   %ignore AnalyticHestonHullWhiteEngine;
//   %ignore AnalyticH1HWEngine;
// 2b-2 (linearalgebra batch): QuantLib::Array is now a FIRST-CLASS marshalled type.
// The Scilab-OO backend recognises QuantLib::Array by name (category "qlarray") and
// marshals it to/from a Scilab double ROW VECTOR as a method/ctor/static arg AND as a
// return (see scilab.cxx swigOOvecToContainer/swigOOcontainerToVec).  The earlier
// ctor ambiguity (ext::make_shared<Array>(double,double) vs the Array(InputIterator,
// InputIterator) template ctor) is gone because we no longer construct Array from two
// doubles: a Scilab row vector is read in the gateway and handed to the iterator ctor.
// We therefore UN-ignore Array::Array.  The size+fill ctor Array(Size n, Real fill)
// still classifies as (double,double) and emits a make_shared<Array>(n,fill) gateway;
// that 2-arg form is AMBIGUOUS against the real header's Array(InputIterator,
// InputIterator) template ctor (make_shared<Array>(double,double) matches the iterator
// ctor exactly, then fails inside std::distance), so we suppress ONLY that 2-arg
// size+fill overload via a typed %ignore.  The 1-arg size ctor Array(Size) (=
// new_Array(5)) and the row-vector path new_Array([...]) (read in the gateway and
// handed to the iterator ctor through the copy ctor) remain the construction paths.
// linearalgebra.i declares the class as global `Array` with params Size/Real, so the
// typed %ignore must use those exact (unqualified) spellings.
%ignore Array::Array(Size, Real);
%ignore Array::Array(Size n, Real fill = 0.0);

// --- linearalgebra operations for Scilab ------------------------------------
// linearalgebra.i's Array/Matrix arithmetic operators + DotProduct/Norm2 helpers are
// declared ONLY under #if SWIGPYTHON||SWIGR (operator overloading + free functions are
// not callable from Scilab through the OO backend), and the standalone free functions
// (inverse/transpose/outerProduct/pseudoSqrt/Cholesky*) are GLOBAL -> dropped in OO
// mode.  To make the Array/Matrix algebra usable from Scilab -- and to exercise the new
// qlarray/qlmatrix marshalling as both METHOD ARGS and METHOD RETURNS -- expose the
// operations as NAMED %extend instance methods (operator names can't map to Scilab).
// The bodies forward to the real QuantLib operators / free functions, so every result
// is the genuine QuantLib computation (cross-checked vs native in golden_linalg.cpp).
// These %extend blocks precede the (transitive) parse of linearalgebra.i, so SWIG
// attaches them to the Array/Matrix classes it then sees.
%extend Array {
    // scalar / elementwise arithmetic -> Array (qlarray arg + return)
    Array plusScalar(Real a)        { return *$self + a; }
    Array minusScalar(Real a)       { return *$self - a; }
    Array timesScalar(Real a)       { return *$self * a; }
    Array divScalar(Real a)         { return *$self / a; }
    Array plusArray(const Array& a)  { return *$self + a; }
    Array minusArray(const Array& a) { return *$self - a; }
    Array timesArray(const Array& a) { return *$self * a; }   // elementwise
    Array timesMatrix(const Matrix& m){ return *$self * m; }  // row-vector * matrix
    // reductions -> Real
    Real dotProduct(const Array& a) { return QuantLib::DotProduct(*$self, a); }
    Real norm2()                    { return QuantLib::Norm2(*$self); }
    Real at(Size i)                 { return (*$self)[i]; }
}
%extend Matrix {
    Real at(Size i, Size j)          { return (*$self)(i, j); }
    Matrix plusMatrix(const Matrix& m){ return *$self + m; }
    Matrix minusMatrix(const Matrix& m){ return *$self - m; }
    Matrix timesScalar(Real a)        { return *$self * a; }
    Matrix timesMatrix(const Matrix& m){ return *$self * m; }
    Array  timesArray(const Array& a) { return *$self * a; }      // matrix * column-vector
    Matrix transposeM()               { return QuantLib::transpose(*$self); }
    Matrix inverseM()                 { return QuantLib::inverse(*$self); }
    Matrix outerWith(const Array& a, const Array& b) { return QuantLib::outerProduct(a, b); }
}

// Monte-Carlo engine %template instantiations (MCEuropeanEngine<PseudoRandom>, ...).
// 2b-2: RE-ENABLED.  Their %extend builder ctors emit Null<Size>()/Null<Real>() default
// args; the Scilab-OO backend now qualifies those to QuantLib::Null<> (Fix 2) and the
// Size/Natural ctor args now classify (Fix 1), so the %template ctor gateways compile.
//   %ignore MCEuropeanEngine;
//   %ignore MCAmericanEngine;
//   %ignore MCEuropeanHestonEngine;
//   %ignore MCDigitalEngine;
//   %ignore MCForwardEuropeanBSEngine;
//   %ignore MCForwardEuropeanHestonEngine;
//   %ignore MCEuropeanGJRGARCHEngine;
// AnalyticHestonEngine::OptimalAlpha is guarded out under SWIGSCILAB directly in
// options.i (nested %extend ctor; %ignore of a flatnested-renamed class is not
// honored by the OO backend).

// --- Task 11 (curve slice) non-spine classes dragged in by ratehelpers.i ->
// swap.i and the inflation volatility templates.  Each is a %extend-ctor class whose
// hand-written %extend ctor body constructs the object via a signature the OO backend
// cannot reproduce as make_shared<X>(args) (it emits the %extend arg list, not the
// real ctor), so make_shared fails to compile.  None are part of the deposit-only
// PiecewiseFlatForward curve spine; ignore the class templates/classes so no ctor
// gateway is emitted.
// VanillaSwap + DiscountingSwapEngine UN-ignored in Task 6 (swap surface).
// KInterpolatedYoYOptionletVolatilitySurface: 2b-2 re-check -- the OO %extend-ctor path
// now materialises the hand-written body in a helper carrying the full signature +
// default-arg values (no make_shared<X>(extend-args) mismatch), and the reduced
// default-arg overloads bind the dropped args to their defaults; UN-ignored.

// --- Phase-2b-1: API-mismatch static members surfaced now that the OO backend
// emits static-member gateways.  Each of these statics is declared in the SWIG .i
// interface files but does not exist (or has a non-instantiable signature) in the
// Homebrew QuantLib 1.42.1 headers, so its emitted sci_<Class>_<method> gateway
// fails to compile.  None are part of the European-option / curve / swap pricing
// spine; %ignore them so no static gateway is emitted.
// The .i files declare these classes with `using QuantLib::X;` + bare `class X`,
// so SWIG registers the unqualified spelling; member %ignore must use it too.
%ignore DateParser::parse;                     // present+static; emitted gateway failed to build (revisit 2b-2)
%ignore LazyObject::forwardFirstNotificationOnly;   // non-static in HB 1.42.1
%ignore LazyObject::alwaysForwardNotifications;     // non-static in HB 1.42.1
%ignore LazyObject::forwardsAllNotifications;       // non-static in HB 1.42.1
%ignore IndexManager::instance;                // singleton: returns IndexManager& (copy ctor deleted)
%ignore IborCoupon::createAtParCoupons;        // non-static in HB 1.42.1
%ignore IborCoupon::createIndexedCoupons;      // non-static in HB 1.42.1
%ignore IborCoupon::usingAtParCoupons;         // non-static in HB 1.42.1
%ignore FdBlackScholesVanillaEngine::make;     // builder ::make not present in HB 1.42.1
%ignore FdHestonVanillaEngine::make;           // builder ::make not present in HB 1.42.1
%ignore ZeroCouponInflationSwapHelper::forDates;  // not present in HB 1.42.1
%ignore YearOnYearInflationSwapHelper::forDates;  // not present in HB 1.42.1
%ignore FraRateHelper::forDates;               // not present in HB 1.42.1
%ignore SwapRateHelper::forDates;              // not present in HB 1.42.1
%ignore OISRateHelper::forDates;               // not present in HB 1.42.1
%ignore FxSwapRateHelper::forDates;            // not present in HB 1.42.1

// --- Phase-2b-2 (container method args): CalibratedModel::calibrate / value -------
// CalibratedModel::calibrate(const std::vector<ext::shared_ptr<CalibrationHelper>>&,
// OptimizationMethod&, const EndCriteria&, ...) and value(const Array&, const
// std::vector<ext::shared_ptr<CalibrationHelper>>&) take a vector-of-shared_ptr (vecobj)
// as a METHOD arg, which the framework table-driven invoke path cannot deliver (a Scilab
// list(...) of _EObj loses its element ids there).  The OO backend now emits a SELF-FUL
// gateway for such methods -- <DeclaringClass>_calibrate(self, list(helpers), method,
// endCriteria) -- reading the receiver at Scilab arg 1 (recovered to the declaring class
// via dynamic-cast-through-root) and the list directly off the stack.  The
// OptimizationMethod& arg is a valobj reference (recovered by-ref through its stored
// root), and the calibration objective is internal to C++ (no Scilab callback), so the
// optimizer-driven fit is now reachable from Scilab.  value(const Array&, helpers) is the
// same shape (a const Array& + a vecobj METHOD arg) and emits the same way ->
// <Class>_value(self, array, list(helpers)).  Neither calibrate nor value needs a %ignore
// now; both compile and register as top-level gateways across the model hierarchy
// (HullWhite/Vasicek/G2/Gsr/MarkovFunctional/...).
// Gsr::calibrateVolatilitiesIterative(const vector<shared_ptr<BlackCalibrationHelper>>&,
// OptimizationMethod&, const EndCriteria&, const Constraint& = {}, const vector<Real>& = {})
// takes a vecobj method arg (helpers) plus obj/valobj/vec args -- all now handled by the
// self-ful gateway -- so it binds as Gsr_calibrateVolatilitiesIterative(self, list(helpers),
// method, endCriteria[, constraint[, weights]]).  (No longer ignored; an earlier note about a
// std::vector<bool>& in-out param does not match this QL 1.42.1 overload.)

// --- Phase-2b-2 (container method/static args): CashFlows analytics --------------
// With vecobj-as-static-arg marshalling, the CashFlows::* statics that take a `const
// Leg&` (= vector<shared_ptr<CashFlow>>) now READ a Scilab list(...) of CashFlow _EObj
// directly off the stack and rebuild the Leg, so the Leg-arg analytics with only simple
// trailing args bind+run (startDate/maturityDate/previous|nextCashFlowDate/...Amount/
// accrual*/accrued*/atmRate/yield/duration/convexity/basisPointValue/zSpread).  These
// npv / bps remain ignored for a reason ORTHOGONAL to the Leg arg, and MUST be ignored here
// (before swap.i below pulls in cashflows.i transitively -- the class is parsed there):
//   * npv / bps: have overloads taking InterestRate& / const YieldTermStructure& /
//     Handle<YieldTermStructure>& / Spread whose by-value/handle marshalling does not
//     bind (one gateway is shared across all overloads of a name).
// PREVIOUSLY-ignored, now UN-ignored (backend gained the capability):
//   * previousCashFlow / nextCashFlow: %extend STATIC wrappers (body returns *iterator ->
//     shared_ptr<CashFlow>).  The OO static path now MATERIALIZES the %extend-static body as
//     a free helper and calls it (instead of the nonexistent CashFlows::previousCashFlow
//     member), so these bind: the const Leg& arrives as a list(...) of CashFlow _EObj and the
//     return is a single CashFlow _EObj (or empty).
//   * npvbps: returns std::pair<Real,Real>.  The OO self-less-gateway return path now emits a
//     std::pair<A,B> as a 2-item Scilab list (lst(1)=NPV, lst(2)=BPS).  Both npvbps overloads
//     (the real static taking const YieldTermStructure&, and the %extend static taking
//     Handle<YieldTermStructure>&) return the pair; whichever binds is exercised in t_tails.
//   * npv / bps: NOW UN-IGNORED.  The self-less-gateway overload discriminator gained
//     CLASS-AWARE discrimination (isInstanceOf), so the same-arity overloads differing only
//     by the second arg's CLASS -- npv(leg, const YieldTermStructure&) vs npv(leg, const
//     InterestRate&) -- route to the RIGHT overload instead of the first always winning.
//     (The (leg, Rate, DayCounter, Compounding, Frequency, ...) overload is a higher arity
//     and was always arity-distinguishable.)  Exercised in test/t_residuals.sce vs native.

%include "../SWIG/common.i"
%include "../SWIG/vectors.i"
// --- infra/utility modules (foundational scalar typedefs + Null<T> machinery) ------
// types.i: the QuantLib scalar typedefs (Integer/BigInteger/Natural/BigNatural/Real/
// Decimal/Time/Rate/Spread/DiscountFactor/Volatility/Probability/Size).  No class
// surface -- it only teaches SWIG the QuantLib type *names* so that members declared in
// terms of them marshal as plain double/int.  Pulled in transitively by almost every
// downstream module (the #ifndef guard makes those no-ops); included here as the
// canonical entry point.  Infra: no user-callable Scilab surface.
%include "../SWIG/types.i"
// null.i: QuantLib::Null<T> sentinel machinery.  Under SWIGSCILAB it emits the
// intOrNull/doubleOrNull typedefs (C-only %{ %} block) plus two %inline free functions
// nullInt()/nullDouble() that return the QuantLib Null sentinels (the Python/Java/C#/R
// typemaps are all #ifdef'd out).  nullInt()/nullDouble() ARE Scilab-callable free
// functions; smoke-tested in t_infra.sce against native QuantLib.
%include "../SWIG/null.i"
// linearalgebra: Array / Matrix value types + SVD / SymmetricSchurDecomposition +
// SalvagingAlgorithm.  Array<->Scilab row vector and Matrix<->Scilab matrix marshalling
// is provided by the OO backend (qlarray/qlmatrix categories); the operations are the
// %extend methods added above (the upstream operators are Python/R-only).  Included
// explicitly here as the canonical entry point (it is also pulled in transitively via
// interpolation.i -> the curve modules; the #ifndef guard makes the later pulls no-ops).
%include "../SWIG/linearalgebra.i"
// --- Phase-2b-2 (math batch): finite-difference operators -------------------
// operators.i: TridiagonalOperator (ctor (Array,Array,Array); named methods
// solveFor(Array)/applyTo(Array)/size()/setFirstRow/.../static identity(Size)) plus
// the derivative operators DPlus/DMinus/DZero/DPlusDMinus and the boundary conditions
// NeumannBC/DirichletBC (DefaultBoundaryCondition::Side enum).  Array is a first-class
// marshalled type (row vector) as a ctor arg, method arg AND method return, so the whole
// class binds clean and is genuinely exercisable (no operator()/callback surface here --
// the Python-only operator-overload %extend block is guarded out under SWIGSCILAB).
%include "../SWIG/operators.i"
// statistics.i: Statistics / IncrementalStatistics accumulators (named modifiers
// add(Real,Real=1)/reset and named accessors samples/mean/variance/standardDeviation/
// skewness/kurtosis/min/max/errorEstimate) + RiskStatistics (adds semiVariance/VaR/
// expectedShortfall/... named methods).  Samples are added one-at-a-time through the
// scalar add(Real value, Real weight=1.0) path (the %extend add(vector<Real>) overloads
// are vec-as-METHOD-arg, which the OO framework-invoke path can't marshal -> erroring
// stubs; not used).  The GenericSequenceStatistics<> %templates (MultipleStatistics/
// SequenceStatistics/MultipleIncrementalStatistics) return std::vector<Real> from their
// accessor methods and take vector<Real>/Array as add() METHOD args -- both are
// method-vector round-trip gaps -> they register but aren't drivable; not part of the
// scalar-accumulator surface bound+tested here.
%include "../SWIG/statistics.i"
// grid.i: TimeGrid -- regularly spaced (TimeGrid(Time end, Size steps)) or built from a
// std::vector<Time> of mandatory points (%extend ctor; vector<double> ctor arg ->
// supported via list/[..]).  size() is a named accessor and binds.  CAVEAT: element
// access ([i]) and dt(i) are declared ONLY under SWIGPYTHON/SWIGJAVA (operator[]/%rename),
// so no NAMED per-point accessor is emitted for Scilab -- the grid constructs and reports
// its size but individual time points/dt are not reachable (operator[]->named-method gap).
%include "../SWIG/grid.i"
// distributions.i: NormalDistribution / CumulativeNormalDistribution / InverseCumulative*
// / Bivariate* / Binomial / ChiSquare / Gamma / Poisson / Student distributions.  ALL of
// these expose their primary evaluation (PDF / CDF / inverse-CDF) ONLY through
// operator()(x) -- the %rename(call) is SWIGCSHARP-only, so under the OO backend NO named
// gateway is emitted for the operator() and the CDF/PDF VALUE is not callable from Scilab
// (operator()->named-method backend gap; the dominant gap in this module).  The classes
// DO construct, and the few NAMED methods bind+work:
//   NormalDistribution::derivative(x)            (the Gaussian PDF's x-derivative)
//   CumulativeNormalDistribution::derivative(x)  (== the standard-normal PDF value)
//   GammaFunction::logValue(x)                   (log Gamma)
// These three named methods are what the smoke test exercises (cross-checked vs native).
%include "../SWIG/distributions.i"
// randomnumbers.i: pseudo-random + low-discrepancy generators.
//   * The scalar uniform/gaussian RNGs (MersenneTwisterUniformRng / LecuyerUniformRng /
//     KnuthUniformRng / Xoshiro256StarStarUniformRng + the typedef'd
//     UniformRandomGenerator / GaussianRandomGenerator) take a BigInteger seed and expose
//     next() -> Sample<Real> (a by-value %template return); Sample<Real> carries the
//     NAMED %extend accessors value()/weight(), so a deterministic draw is
//     rng.next().value().  UniformRandomGenerator/GaussianRandomGenerator additionally
//     expose a NAMED %extend Real nextValue() that returns the draw directly (no Sample
//     round-trip) -- the cleanest scalar-draw path, smoke-tested here (deterministic seed,
//     cross-checked vs native).
//   * The Gaussian wrappers (BoxMuller*/CL*/InverseCumulative*/Ziggurat*) and the SEQUENCE
//     generators (SobolRsg / HaltonRsg / RandomSequenceGenerator / *Rsg / GaussianRandom-
//     SequenceGenerator / Brownian generators) return Sample<std::vector<Real>> from
//     nextSequence(); Sample<vector<Real>>::value() is a vector-of-doubles METHOD RETURN
//     (method vector round-trip gap) -> those draw paths construct but the sequence is not
//     deliverable to Scilab.  SobolRsg etc. still construct (DirectionIntegers enum bound).
//   * BrownianGenerator::nextStep(std::vector<Real>&) returns Real (a weight) and FILLS a
//     NON-CONST std::vector<Real>& step (an output/in-out parameter).  The OO backend now
//     PROMOTES the in-out vector to an output: with a real Real return too, the self-ful
//     gateway BrownianGenerator_nextStep(self [, step]) returns a Scilab list(weight, step).
//     2b-2: re-enabled by the non-const-container& (in-out) gateway support.  (nextStep is
//     pure-virtual on the abstract base; the concrete LMM Brownian generators construct via
//     their factories, so the method registers/compiles though it needs a concrete self.)
%include "../SWIG/randomnumbers.i"
// integrals.i: numerical integrators.
//   * Every "integrate a function" entry point is operator()(f,a,b) / integrate(f) where
//     f is a USER FUNCTION OBJECT (UnaryFunction); the %extend that exposes it is
//     SWIGPYTHON/SWIGJAVA/SWIGCSHARP-only.  SegmentIntegral / TrapezoidIntegral /
//     SimpsonIntegral / GaussKronrod* / GaussLobattoIntegral / TanhSinhIntegral /
//     ExpSinhIntegral CONSTRUCT (plain Size/Real ctors) and numberOfEvaluations() binds.
//   * CALLBACK (NEW): a Scilab function CAN now be passed to C++ by NAME via the
//     scilaboo::ScilabRealFunction adapter (OO runtime header).  The %inline free
//     functions below ("the Scilab-function callback surface", after optimizers.i)
//     let SimpsonIntegral / GaussKronrodAdaptive integrate a Scilab function from Scilab.
//   * EXCEPTION -- the Gaussian-quadrature family (GaussianQuadrature base +
//     GaussLegendreIntegration / GaussHermiteIntegration / GaussLaguerreIntegration /
//     GaussChebyshev*/GaussJacobi/GaussGegenbauer/GaussHyperbolic) exposes NAMED %extend
//     methods Array weights() and Array x() (the quadrature nodes/weights, no callback)
//     plus order().  These bind and return genuine Arrays -- smoke-tested + cross-checked
//     vs native (the quadrature nodes/weights are the usable, verifiable surface here).
%include "../SWIG/integrals.i"
// optimizers.i: 1-D solvers + constraints + end-criteria + optimization methods.
//   * 1-D solvers (Brent/Bisection/FalsePosition/Ridder/Secant; Newton/NewtonSafe are
//     SWIGPYTHON-only): solve(f,...) takes a USER FUNCTION objective (callback).  The
//     class-member solve is SWIGPYTHON/JAVA/CSHARP-only, BUT a Scilab function can now be
//     passed by NAME via the %inline <Solver>_solve free functions below (CALLBACK now
//     supported via scilaboo::ScilabRealFunction).  The solvers also CONSTRUCT and the
//     named setters setMaxEvaluations/setLowerBound/setUpperBound bind.
//   * Optimizer.solve(...) is a multidimensional CostFunction (Array->Real) callback.  A
//     Scilab cost function CAN now be passed BY NAME and minimized via the %inline
//     minimize / minimizeLeastSquares free functions below ("the Scilab-function callback
//     surface (Array->Real)", after this %include) -- scilaboo::ScilabArrayFunction /
//     ScilabArrayToArrayFunction adapt it to QuantLib::CostFunction so a Problem can be
//     driven by Simplex/ConjugateGradient/BFGS (scalar cost) or LevenbergMarquardt (least
//     squares).  CALLBACK gap for the multidim surface now CLOSED + cross-checked vs native.
//   * BINDABLE + VERIFIABLE: EndCriteria (ctor + static succeeded(EndCriteria::Type), enum
//     EndCriteria_MaxIterations/...) and Simplex::lambda() (named getter).  The constraints
//     (NoConstraint/PositiveConstraint/BoundaryConstraint/CompositeConstraint/
//     NonhomogeneousBoundaryConstraint[Array,Array]) and methods (ConjugateGradient/Simplex/
//     SteepestDescent/BFGS/LevenbergMarquardt/DifferentialEvolution + the simulated-
//     annealing stack with its Sampler/Temperature/Probability/Reannealing value args) all
//     CONSTRUCT.  Smoke test pins EndCriteria::succeeded and Simplex::lambda (vs native).
%include "../SWIG/optimizers.i"

// ===================================================================
// Scilab-function callback surface (Real(Real)): pass a Scilab function BY NAME
// to QuantLib's 1-D solvers and integrators.  scilaboo::ScilabRealFunction (OO
// runtime header) turns a function name into a std::function<Real(Real)> that
// calls back into the live Scilab interpreter.  Errors raised inside the Scilab
// function (or a missing name) surface as std::runtime_error -> the slice
// %exception maps that to a Scilab error.
//
// Usage from Scilab:
//   function y=f(x), y=x*x-2, endfunction
//   r = Brent_solve("f", 1e-12, 1.0, 0.0, 2.0)      // -> sqrt(2)
//   q = SimpsonIntegral_integrate("f", 1e-10, 1000, 0.0, 1.0)
// ===================================================================
%inline %{
namespace {
    typedef scilaboo::ScilabRealFunction SciFn;

    // --- 1-D root solvers: bounded form solve(f, accuracy, guess, xMin, xMax) ---
    template <class Solver>
    double sci_solve(const std::string& fname, double accuracy,
                     double guess, double xMin, double xMax) {
        Solver s;
        return s.solve(SciFn(fname), accuracy, guess, xMin, xMax);
    }
}

// Brent / Bisection / FalsePosition / Ridder / Secant root-find of a Scilab function.
double Brent_solve(const std::string& f, double accuracy, double guess, double xMin, double xMax)
{ return sci_solve<QuantLib::Brent>(f, accuracy, guess, xMin, xMax); }
double Bisection_solve(const std::string& f, double accuracy, double guess, double xMin, double xMax)
{ return sci_solve<QuantLib::Bisection>(f, accuracy, guess, xMin, xMax); }
double FalsePosition_solve(const std::string& f, double accuracy, double guess, double xMin, double xMax)
{ return sci_solve<QuantLib::FalsePosition>(f, accuracy, guess, xMin, xMax); }
double Ridder_solve(const std::string& f, double accuracy, double guess, double xMin, double xMax)
{ return sci_solve<QuantLib::Ridder>(f, accuracy, guess, xMin, xMax); }
double Secant_solve(const std::string& f, double accuracy, double guess, double xMin, double xMax)
{ return sci_solve<QuantLib::Secant>(f, accuracy, guess, xMin, xMax); }

// Numerical integral of a Scilab function on [a,b].
double SimpsonIntegral_integrate(const std::string& f, double accuracy, int maxIterations,
                                 double a, double b) {
    QuantLib::SimpsonIntegral I(accuracy, (QuantLib::Size)maxIterations);
    return I(SciFn(f), a, b);
}
double GaussKronrodAdaptive_integrate(const std::string& f, double tolerance, int maxEvaluations,
                                      double a, double b) {
    QuantLib::GaussKronrodAdaptive I(tolerance, (QuantLib::Size)maxEvaluations);
    return I(SciFn(f), a, b);
}
%}

// ===================================================================
// Scilab-function callback surface (Array -> Real): pass a Scilab COST FUNCTION
// BY NAME to QuantLib's multidimensional optimizers.  scilaboo::ScilabArrayFunction
// (OO runtime header, QuantLib-free) turns a function name into a callback that
// takes a row vector and returns a scalar; ScilabCostFunction (below) adapts it to
// QuantLib::CostFunction so a Problem can be minimized by any OptimizationMethod.
//
// Usage from Scilab:
//   function y=quad(v), y=(v(1)-3)^2+(v(2)-5)^2, endfunction
//   xopt = minimize("quad", [0 0], new_Simplex(0.1), ...
//                   new_EndCriteria(1000,100,1e-8,1e-8,1e-8), new_NoConstraint())
//   // xopt -> [3 5]
//
// minimize() returns the optimal point as an Array -> a Scilab row vector (qlarray).
// The OptimizationMethod&/EndCriteria&/Constraint& args are valobj references,
// recovered by-ref through their stored hierarchy-root (same path as
// CalibratedModel_calibrate's method/endCriteria args).  A Scilab error raised
// inside the cost function surfaces as std::runtime_error -> the slice %exception.
// ===================================================================
%{
namespace {
    // CostFunction wrapping a Scilab SCALAR cost callback `y = cost(v)` (by name).
    // Drives value() directly; suitable for the general-purpose minimizers that
    // descend on the scalar objective (Simplex / ConjugateGradient / SteepestDescent
    // / BFGS / simulated annealing).  values() returns the length-1 [cost] so the
    // base CostFunction contract is satisfied (NB: this single-residual form does NOT
    // satisfy LevenbergMarquardt's "residuals >= variables" requirement -- use the
    // residual-vector form below with LevenbergMarquardt).
    class ScilabCostFunction : public QuantLib::CostFunction {
        scilaboo::ScilabArrayFunction f_;
      public:
        explicit ScilabCostFunction(const std::string& name) : f_(name) {}
        QuantLib::Real value(const QuantLib::Array& x) const override {
            return f_(std::vector<double>(x.begin(), x.end()));
        }
        QuantLib::Array values(const QuantLib::Array& x) const override {
            return QuantLib::Array(1, value(x));
        }
    };

    // CostFunction wrapping a Scilab RESIDUAL-VECTOR callback `r = res(v)` (by name):
    // values(x) = r (the residual vector) and value(x) = QuantLib's default
    // sqrt(mean(r.^2)).  This is the least-squares idiom required by
    // LevenbergMarquardt (it needs the Jacobian of the residual vector, and
    // length(r) >= length(x)).  Minimizing sum(r.^2) -> 0 reaches r = 0.
    class ScilabResidualCostFunction : public QuantLib::CostFunction {
        scilaboo::ScilabArrayToArrayFunction f_;
      public:
        explicit ScilabResidualCostFunction(const std::string& name) : f_(name) {}
        QuantLib::Array values(const QuantLib::Array& x) const override {
            std::vector<double> r = f_(std::vector<double>(x.begin(), x.end()));
            return QuantLib::Array(r.begin(), r.end());
        }
    };
}
%}
%inline %{
// Minimize a Scilab SCALAR cost function `y=cost(v)` over R^n with any QuantLib
// OptimizationMethod that descends on the objective (Simplex / ConjugateGradient /
// SteepestDescent / BFGS / GaussianSimulatedAnnealing ...).  Returns the optimal
// point (Array -> Scilab row vector).
QuantLib::Array minimize(const std::string& costName, const QuantLib::Array& initial,
                         QuantLib::OptimizationMethod& method, QuantLib::EndCriteria& endCriteria,
                         QuantLib::Constraint& constraint) {
    ScilabCostFunction cost(costName);
    QuantLib::Problem p(cost, constraint, initial);
    method.minimize(p, endCriteria);
    return p.currentValue();
}

// Least-squares minimize: the Scilab function `r=res(v)` returns a RESIDUAL VECTOR
// (length >= length(v)); the optimizer drives sum(r.^2) -> 0.  Use with
// LevenbergMarquardt (the canonical QuantLib least-squares optimizer) -- it needs
// the residual Jacobian, which the scalar form above cannot provide.  Returns the
// optimal point (Array -> Scilab row vector).
QuantLib::Array minimizeLeastSquares(const std::string& residualName, const QuantLib::Array& initial,
                                     QuantLib::OptimizationMethod& method,
                                     QuantLib::EndCriteria& endCriteria,
                                     QuantLib::Constraint& constraint) {
    ScilabResidualCostFunction cost(residualName);
    QuantLib::Problem p(cost, constraint, initial);
    method.minimize(p, endCriteria);
    return p.currentValue();
}

// Solve a vector ODE y'(x) = F(x, y) from x1 to x2 with AdaptiveRungeKutta.
// The Scilab right-hand side `dy = rhs(x, y)` takes a scalar x and a row vector y
// and returns the row vector dy (same length as y).  initial = y(x1).  Returns
// y(x2) as an Array -> a Scilab row vector.  The rhs is driven via the Array->Array
// callback (scilaboo::ScilabArrayToArrayFunction): x is passed as a 1-element row
// vector, which Scilab treats identically to a scalar inside rhs.
QuantLib::Array odeSolve(const std::string& rhsName, const QuantLib::Array& initial,
                         double x1, double x2,
                         double eps = 1.0e-8, double h1 = 1.0e-4, double hmin = 0.0) {
    scilaboo::ScilabArrayToArrayFunction rhs(rhsName);
    QuantLib::AdaptiveRungeKutta<QuantLib::Real>::OdeFct fct =
        [rhs](const QuantLib::Real x, const std::vector<QuantLib::Real>& y) -> std::vector<QuantLib::Real> {
            return rhs.call2(std::vector<double>(1, x), y);
        };
    QuantLib::AdaptiveRungeKutta<QuantLib::Real> rk(eps, h1, hmin);
    std::vector<QuantLib::Real> y0(initial.begin(), initial.end());
    std::vector<QuantLib::Real> yEnd = rk(fct, y0, x1, x2);
    return QuantLib::Array(yEnd.begin(), yEnd.end());
}
%}

// interpolation.i: 1-D interpolations (LinearInterpolation / CubicNaturalSpline /
// LogLinearInterpolation / BackwardFlat / Kruger / FritschButland / Parabolic / Lagrange
// ...), 2-D (BilinearInterpolation / BicubicSpline), ChebyshevInterpolation, the
// interpolation trait tags (Linear/Cubic/LogCubic/...), and RichardsonExtrapolation.
//   * The 1-D Safe interpolations CONSTRUCT from (const Array& x, const Array& y) (Array
//     ctor args -> supported) and expose NAMED methods derivative(x)/secondDerivative(x)/
//     primitive(x) -- these BIND and are smoke-tested + cross-checked vs native.
//   * BUT the primary interpolated VALUE interp(x) is operator()(x) ONLY (the %rename(call)
//     is SWIGCSHARP-only) -> NO named gateway for the value itself (operator()->named-method
//     backend gap; the headline gap here -- you can get a spline's slope/curvature but not
//     its level through the OO backend).  Same for the 2-D interpolations (value is
//     operator()(x,y) only, no named method at all -> construct only).
//   * ChebyshevInterpolation: the functional ctor (Size n, fct) is a callback (Python/Java
//     only); the (const Array& f) ctor binds, value is operator()-only, but the STATIC
//     Array nodes(Size, PointsType) is named -> bound + verifiable.
//   * RichardsonExtrapolation: only the function-callback ctor is non-private under
//     Python/Java; under SWIGSCILAB the ctor is private -> not constructible (CALLBACK gap).
%include "../SWIG/interpolation.i"
// ode.i: AdaptiveRungeKutta (%template RungeKutta).  The ODE solve is operator()(rhs,...)
// where rhs is a USER FUNCTION / OdeFctDelegate (a Scilab function as the ODE right-hand
// side); the %extend is SWIGPYTHON/JAVA/CSHARP-only AND the class's operator() is guarded
// out under SWIGSCILAB, so the AdaptiveRungeKutta object itself exposes no usable method.
// HOWEVER, a vector ODE rhs `dy = rhs(x, y)` CAN now be integrated from Scilab via the
// %inline odeSolve free function (above, with minimize): scilaboo::ScilabArrayToArrayFunction
// adapts the Scilab rhs to an AdaptiveRungeKutta<Real>::OdeFct (x passed as a 1-element row
// vector).  CALLBACK gap CLOSED for the actual ODE solve + cross-checked vs native
// (golden_optimize.cpp: y'=y -> e; harmonic system -> sin/cos).  The class is still %include'd
// for its constructible stub (RungeKutta(eps,h1,hmin)).
%include "../SWIG/ode.i"
%include "../SWIG/date.i"
%include "../SWIG/calendars.i"
%include "../SWIG/daycounters.i"
%include "../SWIG/currencies.i"
%include "../SWIG/interestrate.i"
%include "../SWIG/observer.i"
%include "../SWIG/lazyobject.i"
%include "../SWIG/settings.i"
%include "../SWIG/marketelements.i"
%include "../SWIG/termstructures.i"
%include "../SWIG/exercise.i"
%include "../SWIG/stochasticprocess.i"
%include "../SWIG/instruments.i"
%include "../SWIG/options.i"
%include "../SWIG/payoffs.i"

// --- Phase-2 (free functions): blackformula.i is a whole module of GLOBAL free
// functions (blackFormula / blackFormulaImpliedStdDev / bachelierBlackFormula /
// blackFormula{Cash,Asset}ItmProbability / ...).  Under the OO backend these are now
// emitted as self-less Scilab gateways callable as funcName(args).  Their args are
// Option::Type (enum -> supported), Real/Natural (double -> supported) and, for some
// overloads, const ext::shared_ptr<PlainVanillaPayoff>& (obj -> supported); payoffs.i
// (just included) provides PlainVanillaPayoff.  EXCEPTION: the BlackDeltaCalculator
// class ctor/atmStrike take DeltaVolQuote::DeltaType / ::AtmType enums, and this slice
// does NOT include volatilities.i (no DeltaVolQuote), so that class would reference an
// undefined type -- %ignore it; the free-function surface is what we bind here.
%ignore BlackDeltaCalculator;
%ignore QuantLib::BlackDeltaCalculator;
%include "../SWIG/blackformula.i"

// --- Phase-2b-2: option modules (barrier/dividends/forward/lookback/asian/cliquet/basket)
// DividendVector is a free function (dropped in OO mode) AND takes vector<Date>
// (no typemap). Ignore it so SWIG doesn't try to emit a gateway for it.
// 2b-2: free function + vector<Date> arg, no backend support.
%ignore DividendVector;
%ignore QuantLib::DividendVector;
%include "../SWIG/dividends.i"

// lookbackoptions: continuous floating/fixed/partial lookbacks + their analytic
// engines. All ctors take shared_ptr args + Real/Date by value -> clean.
%include "../SWIG/lookbackoptions.i"

// asianoptions: continuous-averaging option + analytic geometric engines bind clean.
// DiscreteAveragingAsianOption's two ctors both take a std::vector<Date> fixingDates arg.
// 2b-2 (batch 2): RE-ENABLED -- vector<Date> is now a supported CTOR arg (vecvalobj: a
// Scilab list of Date _EObj rebuilt by value in the ctor gateway, same path as the
// InterpolatedZeroCurve(dates,...) ctor in t_curve2).  Both overloads
// ((averageType, runningAccumulator, pastFixings, fixingDates, payoff, exercise) and
// (averageType, fixingDates, payoff, exercise, allPastFixings=[])) now emit + construct;
// priced with AnalyticDiscreteGeometricAveragePriceAsianEngine(process) -- smoke-tested
// + cross-checked vs native (golden_inflation_mc.cpp).  Its %extend timeGrid() returns a
// TimeGrid result -> bound (valobj return).
//   %ignore DiscreteAveragingAsianOption;       // 2b-2 batch 2: un-ignored
// MC Asian engine templates: %extend builder ctors with Null<Size>()/Null<Real>()
// default args.  2b-2: RE-ENABLED via Fix 1 (Size args) + Fix 2 (backend qualifies
// Null<> in the %extend-ctor helper).
//   %ignore MCDiscreteArithmeticAPEngine;
//   %ignore MCDiscreteArithmeticAPHestonEngine;
//   %ignore MCDiscreteArithmeticASEngine;
//   %ignore MCDiscreteGeometricAPEngine;
//   %ignore MCDiscreteGeometricAPHestonEngine;
%include "../SWIG/asianoptions.i"

// cliquetoptions: AnalyticCliquetEngine + AnalyticPerformanceEngine bind clean.
// CliquetOption's only ctor takes (PercentageStrikePayoff, EuropeanExercise,
// std::vector<Date> resetDates).
// 2b-2 (batch 2): RE-ENABLED -- vector<Date> is now a supported CTOR arg (vecvalobj).
// The ctor emits + constructs; priced with AnalyticCliquetEngine(process) -- smoke-tested
// + cross-checked vs native (golden_inflation_mc.cpp).  PercentageStrikePayoff (a
// StrikedTypePayoff) is bound via payoffs.i.
// MCPerformanceEngine: 2b-2: RE-ENABLED (MC %extend ctor, Null<> now qualified).
//   %ignore CliquetOption;       // 2b-2 batch 2: un-ignored
//   %ignore MCPerformanceEngine;
%include "../SWIG/cliquetoptions.i"

// basketoptions: BasketOption + Min/Max/Spread payoffs + 2-asset spread engines
// (Stulz/Kirk/BjerksundStensland/OperatorSplitting) + EverestOption +
// Fd2dBlackScholesVanillaEngine bind clean.  Ignored signatures:
//   AverageBasketPayoff   - ctors take Array (no typemap) or required Size.   2b-2: Array typemap / required Size.
//   ChoiBasketEngine      - ctor takes Matrix rho.                            2b-2: Matrix typemap.
//   DengLiZhouBasketEngine- ctor takes Matrix rho.                            2b-2: Matrix typemap.
//   FdndimBlackScholesVanillaEngine - ctor takes Matrix rho.                  2b-2: Matrix typemap.
//   HimalayaOption        - ctor takes std::vector<Date> fixingDates.         2b-2: vector<Date> typemap.
//   MC*BasketEngine/MCEverestEngine - 2b-2: RE-ENABLED (MC %extend ctor, Null<> now qualified).
//   MCHimalayaEngine      - 2b-2: still needs HimalayaOption (vector<Date>); kept ignored.
%ignore AverageBasketPayoff;
%ignore QuantLib::AverageBasketPayoff;
%ignore ChoiBasketEngine;
%ignore QuantLib::ChoiBasketEngine;
%ignore DengLiZhouBasketEngine;
%ignore QuantLib::DengLiZhouBasketEngine;
%ignore FdndimBlackScholesVanillaEngine;
%ignore QuantLib::FdndimBlackScholesVanillaEngine;
%ignore HimalayaOption;
%ignore QuantLib::HimalayaOption;
//   %ignore MCEuropeanBasketEngine;
//   %ignore MCAmericanBasketEngine;
//   %ignore MCEverestEngine;
%ignore MCHimalayaEngine;   // 2b-2: priced instrument HimalayaOption needs vector<Date>
%include "../SWIG/basketoptions.i"

// barrieroptions: BarrierOption family + analytic engines + binomial + FD engines.
// MCBarrierEngine: 2b-2: RE-ENABLED (MC %extend ctor, Null<> now qualified).
// Binomial*BarrierEngine (Size steps) and FdBlackScholes{Barrier,Rebate}Engine
// (Size tGrid/xGrid) are plain ctors now unblocked by Fix 1 (Size classifies).
//   %ignore MCBarrierEngine;
%include "../SWIG/barrieroptions.i"

// forward: Forward (private ctor -> abstract base; methods + casts registered) and
// BondForward.  2b-2: BondForward's ctor takes a required `Natural settlementDays`
// (= unsigned int) arg -- now classifies via Fix 1.  Its ctor also takes a
// `Position::Type` enum arg.  `Position` (the enum-struct) is declared by fra.i, which
// is included just below; fra.i transitively %includes forward.i (guarded), so the
// BondForward ctor gateway sees the resolved Position::Type.
//
// --- Phase-2b-2 (rate/swap batch): FRA + Forward/BondForward --------------------
// fra.i declares `struct Position { enum Type { Long, Short }; };` and (via
// %include forward.i) the Forward/BondForward classes, plus ForwardRateAgreement
// itself.  Include it ONCE here so Position is defined exactly once for the whole
// slice (forward.i's BondForward ctor + ForwardRateAgreement both need Position::Type).
%include "../SWIG/fra.i"

// --- Yield-curve bootstrap spine (Task 11) ----------------------------------
%include "../SWIG/indexes.i"
%include "../SWIG/scheduler.i"
%include "../SWIG/ratehelpers.i"
%include "../SWIG/piecewiseyieldcurve.i"

// --- Interpolated yield curves (Phase-2b-2) ---------------------------------
// InterpolatedZeroCurve / InterpolatedDiscountCurve / InterpolatedForwardCurve are
// %template'd (ZeroCurve = InterpolatedZeroCurve<Linear>, DiscountCurve =
// InterpolatedDiscountCurve<LogLinear>, ForwardCurve = InterpolatedForwardCurve<
// BackwardFlat>, plus cubic/loglinear/parabolic variants).  Their ctors take
//     (const std::vector<Date>&, const std::vector<Rate|DiscountFactor>&,
//      const DayCounter&, const Calendar& = Calendar(),
//      const Interpolator& = Interpolator(), ...)
// The std::vector<Date> FIRST arg is the new "vecvalobj" capability (a Scilab list of
// Date _EObj, rebuilt by value in the ctor gateway); the std::vector<Rate> second arg
// is "vec" (a Scilab row vector); DayCounter/Calendar are "valobj".  The reduced
// 3-arg ctor overload (dates, values, dayCounter) is what emits and is smoke-tested
// (t_curve2), cross-checked vs native QuantLib (golden_curve2.cpp).
//
// These three curve .i files all %include interpolation.i, which transitively pulls in
// Array/Matrix (linearalgebra.i) and the optimizers; Array ctors are already %ignore'd
// slice-wide and the interpolation Safe* classes take Array (not constructible from
// Scilab) -- they register as types but their (Array,Array) ctors stay unbuilt, which
// is fine (the curves use the DEFAULT interpolator).
%include "../SWIG/zerocurve.i"
%include "../SWIG/discountcurve.i"
%include "../SWIG/forwardcurve.i"

// --- Vanilla-swap surface (Task 6) ------------------------------------------
%include "../SWIG/swap.i"

// --- Phase-2b-2: rate/swap instrument batch ---------------------------------
// futures.i: OvernightIndexFuture + PerpetualFutures + DiscountingPerpetualFuturesEngine.
// These types were already dragged in transitively via ratehelpers.i (the
// OvernightIndexFutureRateHelper %include pulls futures.i); the explicit %include
// below is the canonical entry point and is a no-op under the #ifndef guard.  All
// three ctors take ext::shared_ptr/Handle/by-value (Period/Calendar/DayCounter) +
// vector<Time>/vector<Rate>/vector<Spread> args -> all supported -> clean.
%include "../SWIG/futures.i"

// fxforward.i: FxForward (both ctors: explicit nominals OR forwardRate) +
// DiscountingFxForwardEngine.  NOTE: fxforward.i's first %include is `ql.i` (the
// QuantLib master include) which drags in the ENTIRE library surface (bonds /
// BondFunctions::yieldBrent / interpolations / fittedbondcurve) -- much of which does
// not compile under the OO backend.  We therefore do NOT %include fxforward.i; instead
// the FxForward + DiscountingFxForwardEngine class declarations are inlined below
// (verbatim from fxforward.i, minus the ql.i pull-in).  All ctor args are supported.
%{
using QuantLib::FxForward;
using QuantLib::DiscountingFxForwardEngine;
%}
%shared_ptr(FxForward)
class FxForward : public Instrument {
  public:
    FxForward(Real sourceNominal,
              const Currency& sourceCurrency,
              Real targetNominal,
              const Currency& targetCurrency,
              const Date& maturityDate,
              bool paySourceCurrency,
              Natural settlementDays = 2,
              const Calendar& paymentCalendar = Calendar());
    FxForward(Real sourceNominal,
              const Currency& sourceCurrency,
              const Currency& targetCurrency,
              Real forwardRate,
              const Date& maturityDate,
              bool paySourceCurrency,
              Natural settlementDays = 2,
              const Calendar& paymentCalendar = Calendar());
    Real sourceNominal() const;
    const Currency& sourceCurrency() const;
    Real targetNominal() const;
    const Currency& targetCurrency() const;
    const Date& maturityDate() const;
    bool paySourceCurrency() const;
    Real forwardRate() const;
    Natural settlementDays() const;
    const Calendar& settlementCalendar() const;
    Date settlementDate() const;
    Real fairForwardRate() const;
    Real npvSourceCurrency() const;
    Real npvTargetCurrency() const;
};
%shared_ptr(DiscountingFxForwardEngine)
class DiscountingFxForwardEngine : public PricingEngine {
  public:
    DiscountingFxForwardEngine(
        const Handle<YieldTermStructure>& sourceCurrencyDiscountCurve,
        const Handle<YieldTermStructure>& targetCurrencyDiscountCurve,
        const Handle<Quote>& spotFx);
};

// capfloor.i: CapFloor (abstract base) + Cap/Floor/Collar + BlackCapFloorEngine /
// BachelierCapFloorEngine + MakeCapFloor builder.
//   * The Cap/Floor/Collar DIRECT ctors take a Leg (= std::vector<ext::shared_ptr<
//     CashFlow>>) const& PLUS one or two std::vector<Rate> const& strike vectors, e.g.
//     Cap(const std::vector<ext::shared_ptr<CashFlow>>&, const std::vector<Rate>&).
//     The vector<shared_ptr> const-ref arg already classified as vecobj; the real
//     blocker was the std::vector<Rate> const& (= vector<double> const&) strike arg,
//     which the ctor param-type gate did not accept -- so the WHOLE ctor was dropped.
//     The OO backend now reads vector<double> ctor args off the Scilab stack
//     (swigOOrdVecD), so the Cap/Floor/Collar direct ctors now emit (new_Cap takes a
//     list of CashFlow _EObj + a strike row-vector).
//   * Caps may also be constructed via the MakeCapFloor builder (index + tenor +
//     strike), whose makeCapFloor() returns ext::shared_ptr<CapFloor>.  This builds +
//     prices cleanly with BlackCapFloorEngine(termStructure, Handle<Quote> vol, dc,
//     displacement)  (smoke-tested in t_rates, cross-checked vs native).
//   * The ConstantOptionletVolatility path (BlackCapFloorEngine(termStructure,
//     Handle<OptionletVolatilityStructure>)) now BUILDS and PRICES (t_volengine, cross-
//     checked vs native).  It previously crashed: the engine ctor's same-arity
//     Handle<Quote> overload was selected instead (both Handles arrive as Object slots,
//     so the kind-only ctor-overload discriminator could not tell them apart), reinterpret-
//     casting the vol-structure Handle as a Handle<Quote> -> SIGSEGV when the engine
//     dispatched a pointee virtual.  The backend now discriminates object ctor args BY
//     CLASS (env.isInstanceOf), routing the vol-structure Handle to the right overload.
%include "../SWIG/capfloor.i"

// swaption.i: Swaption (on a FixedVsFloatingSwap underlying) + BlackSwaptionEngine /
// BachelierSwaptionEngine + MakeSwaption.
// The Swaption ctor takes ext::shared_ptr<FixedVsFloatingSwap> (a VanillaSwap, built
// as in t_swap) + ext::shared_ptr<Exercise>.  Settlement::Type / ::Method enum-structs
// come from swaption.i.  Priced via BlackSwaptionEngine(discountCurve, Handle<Quote> vol,
// ...) AND via the Handle<SwaptionVolatilityStructure> overload (t_volengine, cross-checked
// vs native) -- the latter now routes correctly thanks to the class-aware ctor-overload
// discriminator (see the optionlet-vol note above; both share the same prior crash cause).
//
// 2b-2: NonstandardSwaption + FloatFloatSwaption are NOT bound.  Their %extend
// calibrationBasket() bodies reference `BlackCalibrationHelper` unqualified (not
// declared/`using`'d in this slice -> "unknown type name") and require
// NonstandardSwap / FloatFloatSwap underlyings + SwapIndex (SwapIndex is already
// %ignored slice-wide; the float-float / nonstandard swaps are not in the spine).
// Ignore both classes so their gateways are not emitted; the plain Swaption + engines
// + MakeSwaption remain bound.  Needs: BlackCalibrationHelper + NonstandardSwap/
// FloatFloatSwap + SwapIndex (the value-object/calibration surface).
%ignore NonstandardSwaption;
%ignore QuantLib::NonstandardSwaption;
%ignore FloatFloatSwaption;
%ignore QuantLib::FloatFloatSwaption;
%include "../SWIG/swaption.i"

// --- Phase-2b-2 (model batch): calibration helpers --------------------------
// calibrationhelpers.i: BlackCalibrationHelper (abstract base) + SwaptionHelper /
// CapHelper / HestonModelHelper + CalibrationHelperVector / BlackCalibrationHelperVector
// %templates.  calibratedmodel.i (CalibrationHelper base + CalibratedModel) was already
// pulled in transitively via bonds.i->shortratemodels.i; this is the canonical entry
// point for the helper instruments themselves (the #ifndef guard makes the transitive
// calibratedmodel.i re-pull a no-op).
//   * SwaptionHelper ctors take Period/Date + Handle<Quote> vol + ext::shared_ptr<IborIndex>
//     + DayCounter/Handle<YieldTermStructure> by value + a CalibrationErrorType enum and
//     several Null<Real>()/Null<Size>() defaulted Real/Natural trailing args -> all
//     supported (the Null<> defaults are qualified by the backend in the ctor gateway).
//     Its %extend times() returns std::vector<Time> (method vec return -> erroring stub),
//     but the named %extend scalars swaptionExpiryDate()/swaptionStrike()/swaptionNominal()/
//     swaptionMaturityDate() and underlying()/swaption() bind+work.
//   * CapHelper / HestonModelHelper ctors are likewise shared_ptr/Handle/by-value -> clean.
//   * BlackCalibrationHelper named methods (marketValue/modelValue/calibrationError/
//     blackPrice/impliedVolatility/volatility/volatilityType/setPricingEngine) bind.
//   * The as_black_helper/as_swaption_helper %inline casts are GLOBAL free functions ->
//     dropped in OO mode (functionWrapper returns early); not needed (the concrete
//     SwaptionHelper object already carries the BlackCalibrationHelper methods).
%include "../SWIG/calibrationhelpers.i"

// --- Phase-2b-2 (model batch): Gaussian 1-D models --------------------------
// gaussian1dmodel.i: Gaussian1dModel (abstract base, TermStructureConsistentModel) +
// Gsr + MarkovFunctional + the Gaussian1dCapFloorEngine / Gaussian1dSwaptionEngine /
// Gaussian1dJamshidianSwaptionEngine engines.
//   * Gsr's primary ctor takes Handle<YieldTermStructure> + std::vector<Date>
//     (vecvalobj ctor arg -> supported via list of Date _EObj) + two
//     std::vector<Handle<Quote>> (volatilities/reversions) + Real T -> all supported.
//     reversion()/volatility()/params() return Array (qlarray return -> supported);
//     the Gaussian1dModel base numeraire(t,...)/zerobond(T,...) take Time/Real/Handle ->
//     bound + drivable.
//   * MarkovFunctional binds as a type; its swaption-smile ctor needs
//     shared_ptr<SwapIndex> (SwapIndex is %ignored slice-wide) and its caplet-smile ctor
//     needs Handle<OptionletVolatilityStructure> + vector<Date>; constructed objects are
//     the calibration target, not the smoke-test focus.
//   * Gaussian1dModel::swapRate / swapAnnuity take a trailing shared_ptr<SwapIndex>
//     (defaulted ext::shared_ptr<SwapIndex>()) + Date/Period/Real args.  These were
//     %ignore'd only because SwapIndex was %ignore'd slice-wide.  2b-2: SwapIndex is now
//     bound (dynamic_cast-through-root ctor-arg recovery), and these are NATIVE methods
//     whose default args expand into supported arities -> UN-ignored and bind.
//   * calibrate(...) / calibrateVolatilitiesIterative(...) take a
//     std::vector<shared_ptr<(Black)CalibrationHelper>> as a METHOD arg (vecobj-as-
//     method-arg -> erroring stub; ctor-only capability) + an OptimizationMethod& -> the
//     in-model calibration driver is not callable from Scilab (same vecobj-method-arg gap
//     as CalibratedModel::calibrate).  2b-2: needs vecobj-as-method-arg marshalling.
%include "../SWIG/gaussian1dmodel.i"

// --- Phase-2b-2 (model batch): market-model / LMM machinery -----------------
// lmm.i (HB QuantLib 1.42.1): this is the MARKET-MODEL library, NOT the older
// LiborForwardModel / LfmCovarianceParameterization / LmLinearExponentialVolatility-
// Model surface (those classes are not in HB QL 1.42.1's lmm.i -> API mismatch, reported).
// Bound classes: EvolutionDescription, MarketModel (abstract) / MarketModelFactory,
// PiecewiseConstantCorrelation (abstract) / ExponentialForwardCorrelation, CurveState
// (abstract) / LMMCurveState, LMMDriftCalculator, MarketModelEvolver (abstract) /
// LogNormalFwdRateIpc, AbcdVol, AbcdMathFunction / AbcdFunction.
//   * EvolutionDescription %extend ctor takes std::vector<Time> (vec) + a
//     std::vector<std::pair<unsigned,unsigned>> relevanceRates (defaulted {}); the
//     vector<pair> arg has no Scilab marshalling, but the defaulted overload (rateTimes
//     only) emits and constructs.  numberOfRates()/numberOfSteps() bind.
//   * LMMCurveState(vector<Time>) + forwardRate(i)/discountRatio(i,j)/swapRate(begin,end)/
//     coterminalSwapRate(i) (all scalar Size args, Real return) BIND + are drivable.
//     setOnForwardRates(vector<Rate>,Size) takes a vector METHOD arg -> erroring stub.
//   * ExponentialForwardCorrelation(vector<Time>,Real,Real,Real,vector<Time>) +
//     correlation(i) (Matrix return -> qlmatrix) + numberOfRates() bind.
//   * AbcdMathFunction / AbcdFunction: scalar ctors (Real a,b,c,d) + the NAMED scalar
//     methods (maximumLocation/maximumValue/longTermValue/derivative/primitive/
//     definiteIntegral/a/b/c/d ; AbcdFunction adds maximumVolatility/covariance/
//     volatility/variance/instantaneous*) BIND + are smoke-tested vs native.  The
//     primary evaluation operator()(t) has NO %rename for Scilab -> not callable as a
//     named method (operator()->named-method backend gap; same as distributions/
//     interpolation).  The vector<Real>-returning getters (coefficients()/
//     definiteIntegralCoefficients()/...) are method vec returns -> erroring stubs.
//   * MarketModel/CurveState getters returning const vector<...>& or Matrix& (initialRates/
//     displacements/timeDependentVolatility/forwardRates/...) are method vec/vecobj
//     returns -> erroring stubs (Matrix& returns DO marshal via qlmatrix).
//   * LMMDriftCalculator::compute*(...) all take a NON-CONST std::vector<Real>& drifts
//     out-param (void return).  The OO backend now PROMOTES that in-out vector to the
//     gateway's single output: LMMDriftCalculator_compute(self, curveState) -> drifts (a row
//     vector).  LMMDriftCalculator is directly constructible (Matrix + vectors + Size args)
//     and LMMCurveState(vector<Time>) too, so compute(curveState, drifts) is drivable.  The
//     overloads taking `const std::vector<Rate>& fwds` first (also with a vec& out) bind
//     likewise.  2b-2: re-enabled by the non-const-container& (in-out) gateway support.
//   * The free functions checkCompatibility/isInTerminalMeasure/terminalMeasure/... are
//     %inline GLOBAL -> dropped in OO mode (functionWrapper returns early).  2b-2: free fns.
// EvolutionDescription's sole (%extend) ctor's 3-arg arity takes a
// std::vector<std::pair<unsigned int,unsigned int>> relevanceRates (defaulted {}).  This is
// now UN-IGNORED: the OO backend gained a "vecpair" category that reads a Scilab list of
// 2-element numeric items ([a b]) into a std::vector<std::pair<A,B>>, and its element-type
// extraction now PRESERVES the interior space in the multi-token `unsigned int` (the prior
// mangling to `unsignedint` was the sole blocker).  The %extend ctor's 1-/2-/3-arg arities
// all emit; the 3-arg passes a list(...) of [a b] pairs for relevanceRates.  This unblocks
// the end-to-end driving of the classes that take an EvolutionDescription& arg.
// EvolutionDescription::relevanceRates() returns a vecpair
// (std::vector<std::pair<unsigned int,unsigned int>>) AND is a %extend member (its body
// wraps the native vector<pair<Size,Size>> via to_vector).  A vecpair RETURN must be a
// Scilab list-of-2-item-lists, which only the SELF-FUL method gateway can build.  That
// gateway used to DEFER %extend members (calling self->relevanceRates(), which does not
// exist for a %extend), so the getter fell to the table-driven path and emitted an erroring
// stub -- the prior RESIDUAL %ignore.  NOW UN-IGNORED: the self-ful method gateway gained
// the %extend-body trampoline (it materializes the %extend body as a free helper
// swigOOextend_<Class>_<method> -- the same helper the %extend-METHOD path uses -- and calls
// THAT).  So relevanceRates() binds and returns a Scilab list of [first last] pairs.
// Exercised + cross-checked vs native in test/t_residuals.sce (evo_rr_*); the trampoline
// itself is TDD'd on the swig-oo example (Circle.cornerPairs, gen_vecpair).
%include "../SWIG/lmm.i"

// --- Phase-2b-2: cashflow / bond batch --------------------------------------
// cashflows.i: CashFlow base + concrete cashflows (SimpleCashFlow / Redemption /
// AmortizingPayment / IndexedCashFlow), coupon hierarchy (Coupon / FixedRateCoupon /
// FloatingRateCoupon / IborCoupon / OvernightIndexedCoupon / CappedFlooredCoupon ...),
// coupon pricers (BlackIborCouponPricer ...) and the CashFlows analytics class.
//
// Backend-gap handling (all SELF-HEAL under the OO backend -- no build break):
//   * Free-function leg builders FixedRateLeg / IborLeg / OvernightLeg / CmsLeg /
//     CmsZeroLeg / CmsSpreadLeg / MultipleResetsLeg / RangeAccrualLeg are GLOBAL free
//     functions.  2b-2 batch 2 re-check: global free-function emission DOES now emit a
//     self-less Scilab gateway for each (they appear in loader.sce as FixedRateLeg /
//     IborLeg / OvernightLeg and read their args off the Scilab stack).  Every leg
//     builder RETURNS a Leg (= std::vector<ext::shared_ptr<CashFlow>>) -- a free-function
//     vecobj RETURN.  NOW WORKING: the gateway return path hand-builds a Scilab list(...)
//     of CashFlow _EObj, so the leg builders construct AND hand the Leg back (e.g.
//     FixedRateLeg(schedule, dayCount, [notionals], [rates])).  Exercised + cross-checked
//     in test/t_introspect.sce vs golden_introspect.cpp (nlegb / legb0_amt).  The
//     setCouponPricer(Leg,...) overloads and as_*_coupon() %inline casts are likewise
//     GLOBAL; the casts emit and work (scalar shared_ptr return).
//   * CashFlows::* statics take a `const Leg&` (= vector<shared_ptr<CashFlow>>) arg.
//     2b-2 (container method/static args): the static self-less gateway now READS the
//     Scilab list(...) of CashFlow _EObj directly off the stack (swigOOrdVecObj) and
//     rebuilds the Leg, so the Leg-arg analytics that take ONLY simple trailing args
//     (Date/bool/double) bind and run: startDate / maturityDate / previousCashFlowDate /
//     nextCashFlowDate / previousCashFlowAmount / nextCashFlowAmount / accrualPeriod /
//     accrualDays / accruedPeriod / accruedDays / accruedAmount, plus the yield-based
//     analytics atmRate / yield / duration / convexity / basisPointValue / zSpread.
//     The remaining overloads are ignored below for reasons ORTHOGONAL to the Leg arg.
//   * OvernightIndexedCoupon / MultipleResetsCoupon getters returning
//     vector<Date>/vector<Time>/vector<Rate> by const-ref -> vecvalobj/vecobj method
//     return (erroring stub).  2b-2: needs object-vector method-return round-trip.
// The CMS coupon classes (CmsCoupon / CmsSpreadCoupon / CappedFlooredCmsCoupon /
// CappedFlooredCmsSpreadCoupon) and the CMS pricers take shared_ptr<SwapIndex> /
// shared_ptr<SwapSpreadIndex> ctor args; SwapIndex/SwapSpreadIndex are %ignored
// slice-wide (see top of file), so those ctor gateways reference an unbound pointee.
// They still register as types; ctor construction from Scilab is not available.
//
// CashFlows analytics still %ignored (each for a reason ORTHOGONAL to the now-working
// Leg/list arg):
//   * previousCashFlow / nextCashFlow are %extend STATIC wrappers (their body returns
//     *iterator); the OO static path calls the REAL QuantLib::CashFlows::* which returns
//     a Leg::const_(reverse_)iterator, not a shared_ptr<CashFlow> -- the %extend-static
//     body is not materialised on the static gateway path (a separate backend gap).
//   * npv / bps have overloads taking InterestRate&, const YieldTermStructure&,
//     Handle<YieldTermStructure>& and Spread; the by-value/handle marshalling for those
//     overloads does not bind, and one gateway is shared across all overloads of a name.
//   * npvbps returns std::pair<Real,Real> (unsupported return type).
// (CashFlows::previousCashFlow / nextCashFlow / npv / bps / npvbps are %ignored near the
// top of this file -- they must precede the FIRST transitive %include of cashflows.i,
// which happens via swap.i below; see the CashFlows ignore block up there.)
%include "../SWIG/cashflows.i"

// bonds.i: Bond base + ZeroCouponBond / FixedRateBond / FloatingRateBond /
// AmortizingFixedRateBond / AmortizingFloatingRateBond + DiscountingBondEngine +
// BondPrice + the callable-bond surface.  Pulls inflation.i + shortratemodels.i
// (re-includes of already-bound termstructures/cashflows/swap/options are no-ops;
// the new transitive surface is interpolation/calibratedmodel/grid + the inflation
// + short-rate model classes).
//
// Backend-gap handling (SELF-HEAL -- no build break):
//   * Bond::cashflows() / Bond::redemptions() return a Leg (vector<shared_ptr>) BY
//     VALUE -> method vecobj return.  NOW WORKING: a method returning a vector-of-objects
//     is routed to a SELF-FUL gateway (Bond_cashflows(bond) / Bond_redemptions(bond)) that
//     hand-builds a Scilab list(...) of CashFlow _EObj.  Exercised + cross-checked in
//     test/t_introspect.sce vs golden_introspect.cpp (ncf/cf_*/nred/red0_*).
//   * Free functions simplifyNotificationGraph(Bond&,bool), sinkingSchedule(...),
//     sinkingNotionals(...) (namespace QuantLib { }) and cleanPriceFromZSpread(...)
//     (%inline) are GLOBAL -> dropped in OO mode.  2b-2: free functions.
//   * Bond::notionals() returns vector<Real> by value (instance-method vec return,
//     emitted via putVec) -- registers but the framework method-invoke path cannot
//     deliver a row vector, so it is an erroring stub.  2b-2: method vec return.
%include "../SWIG/bonds.i"

// bondfunctions.i: BondFunctions -- a class of STATIC methods.  EVERY BondFunctions
// static takes the bond as a `const Bond&` (= a `valobj` argument) FIRST parameter.
// Every bond (FixedRateBond/ZeroCouponBond/...) is stored in the OO object store
// ROOTED AT `Observable` (Bond : Instrument : LazyObject : public *virtual*
// Observable, public Observer).  The OO backend now recovers the `const Bond&`
// (valobj) arg with
//     *dynamic_cast<Bond*>(static_cast<Observable*>(env.store().objectPtr(_oid)))
// i.e. it static_casts the stored void* back to the KNOWN Observable root, then
// dynamic_casts DOWN to Bond -- RTTI traverses the multiple-inheritance / virtual-base
// layout, so the recovered Bond& is valid.  (A bare static_cast<Bond*> on the
// Observable-rooted void* missed the base-subobject offset and SIGSEGV'd; that backend
// gap is now fixed, mirroring the instance-self and method `obj`-arg paths.)  This is
// what unblocks every `const Bond&` BondFunctions static, exercised from Scilab in
// test/t_bonds.sce and cross-checked against golden_bonds.cpp.
//
// UNRELATED skip: bondfunctions.i declares `class BondFunctions` at GLOBAL scope (after
// `using QuantLib::BondFunctions;`) and %extends it via the DefineYieldFunctionSolver
// macro with `yield<Solver>` overloads named yieldBrent/yieldBisection/
// yieldFalsePosition/yieldRidder/yieldSecant.  Their FIRST arg is a 1-D solver VALUE
// (Brent/Ridder/...) from optimizers.i, which this slice does NOT %include, so it is not
// a bound class; and the %extend body forwards to a non-existent
// `BondFunctions::yield<Solver>`-named member.  The OO static path therefore emits a
// call to a non-member (yieldBrent etc.) on an unbound arg type and fails to COMPILE.
// This is orthogonal to the valobj/obj root-recovery fix (the regular
// `BondFunctions::yield(const Bond&, Bond::Price, ...)` overload binds and is tested).
// %ignore just these five solver-templated overloads -- by their SWIG-visible (global,
// unqualified) class scope, BEFORE the %include so the gateways are never emitted.
%ignore BondFunctions::yieldBrent;
%ignore BondFunctions::yieldBisection;
%ignore BondFunctions::yieldFalsePosition;
%ignore BondFunctions::yieldRidder;
%ignore BondFunctions::yieldSecant;
%include "../SWIG/bondfunctions.i"

// --- Phase-2b-2: value-type + credit batch ----------------------------------
// rounding.i: Rounding base + Up/Down/Closest rounding + Ceiling/FloorTruncation.
// All ctors take plain Integer args -> new_ClosestRounding(prec) etc. all REGISTER
// and build clean.  CAVEAT: the rounding "apply" entry point is operator()(Decimal)
// -- under SWIGSCILAB it is NOT %rename'd (the %rename(apply) is SWIGCSHARP-only),
// so the OO backend emits no NAMED method gateway for it (operator() needs a name
// to be callable from Scilab).  The Rounding classes are thus constructible but the
// numeric round cannot be invoked directly.  Money::rounded() (currency-internal
// rounding) gives a separate, callable rounding path that IS smoke-tested.
// 2b-2: needs operator() -> named-method binding to call user Rounding objects.
%include "../SWIG/rounding.i"

// money.i: Money value type.  Both ctors (Currency,Decimal) / (Decimal,Currency),
// currency(), value(), rounded(), and the static setConversionType/setBaseCurrency
// bind clean.  CAVEAT: the arithmetic operators (+ - * / and comparisons) are
// declared ONLY under #if SWIGPYTHON||SWIGJAVA via %extend, so they are NOT visible
// to SWIGSCILAB -> no operator gateways.  Money arithmetic is therefore exercised in
// the smoke test by reading .value() and combining in Scilab; the value type itself
// (construction + accessors + base-currency conversion) is what is bound + tested.
// 2b-2: needs SWIGSCILAB operator-overload %extend (currently Python/Java-only) for
// in-Scilab Money + Money / Money * scalar.
//
// Money::setConversionType / setBaseCurrency are %extend STATICS whose bodies forward
// to Money::Settings::instance().conversionType()=... .  The OO static gateway emits a
// call to the DECLARED name as a real member (Money::setConversionType(...)) -- which
// does not exist in HB QuantLib 1.42.1 (the setting lives on Money::Settings) -> the
// gateway fails to compile.  %ignore both; the smoke test uses NoConversion (the
// default), so no base-currency conversion is needed.
// 2b-2: %extend-static body not executed by OO backend (calls declared name as a
// real member); needs %extend-static-body support OR a real Money:: static in HB QL.
%ignore Money::setConversionType;
%ignore Money::setBaseCurrency;
%include "../SWIG/money.i"

// exchangerates.i: ExchangeRate value type (source/target/rate, type(), exchange(),
// static chain()) + ExchangeRateManager singleton.  ExchangeRate binds clean.
%include "../SWIG/exchangerates.i"

// --- credit batch -----------------------------------------------------------
// creditdefaultswap.i is the top-level credit module: it %includes credit.i ->
// defaultprobability.i (Protection enum, DefaultProbabilityTermStructure +
// FlatHazardRate + the interpolated/piecewise curves + CDS rate helpers), then
// defines CreditDefaultSwap + MidPointCdsEngine / IntegralCdsEngine / IsdaCdsEngine
// + Claim / FaceValueClaim + MakeCreditDefaultSwap + CdsOption / BlackCdsOptionEngine.
//
// %ignore plan (filled in below as the build surfaces blockers):
//   * Interpolated*Curve / PiecewiseFlatHazardRate: ctors take std::vector<Date>
//     (no vector<Date> typemap).  -> bind FlatHazardRate only.
//   * SpreadCdsHelper / UpfrontCdsHelper: curve-bootstrap helpers (used only to build
//     piecewise default curves); not needed for the FLAT-hazard smoke test.
//
// CreditDefaultSwap::upfront() is a %extend method whose BODY uses bare Null<double>()
// (returns the optional upfront as doubleOrNull).  The OO backend qualifies bare Null<>
// only in %extend-CTOR helper signatures, not inside arbitrary %extend method bodies,
// and the slice deliberately does NOT `using QuantLib::Null;` (it clashes with Scilab's
// global `Null` enumerator from <ExternalObjects.h>).  So this one %extend body fails to
// compile.  %ignore it -- fairUpfront()/runningSpread()/upfrontNPV() cover the upfront
// surface for the smoke test; the optional-upfront getter is the only casualty.
// 2b-2: needs bare-Null<> qualification inside %extend METHOD bodies (backend), OR a
// non-Null %extend body upstream.
%ignore CreditDefaultSwap::upfront;
%include "../SWIG/creditdefaultswap.i"

// convertiblebonds.i: ConvertibleZeroCouponBond / ConvertibleFixedCouponBond /
// ConvertibleFloatingRateBond + BinomialConvertibleEngine<Tree> (%template'd to
// CRR/JR/EQP/Trigeorgis/Tian/LR/J4).  All bond ctors take ext::shared_ptr<Exercise>,
// vector<ext::shared_ptr<Callability>> (vecobj ctor arg -> supported), Date/Integer
// by value, vector<Rate>/vector<Spread> (supported), Schedule/DayCounter; the engine
// ctor takes shared_ptr<GeneralizedBlackScholesProcess> + Size steps + Handle<Quote>
// creditSpread + an optional vector<shared_ptr<Dividend>>.  Callability/SoftCallability,
// GeneralizedBlackScholesProcess and the binomial Tree tags are already bound.
%include "../SWIG/convertiblebonds.i"

// --- Phase-2b-2: volatility batch -------------------------------------------
// volatilities.i: the volatility term-structure surface -- VolatilityTermStructure /
// BlackVolTermStructure / LocalVolTermStructure / OptionletVolatilityStructure /
// SwaptionVolatilityStructure / YoYOptionletVolatilitySurface abstract bases (their
// blackVol/blackVariance/localVol/volatility are NAMED methods), the SmileSection
// hierarchy, the SABR/SVI/ZABR/NoArbSABR smile sections, the free SABR vol functions
// (sabrVolatility/shiftedSabrVolatility/sabrFlochKennedyVolatility), and the concrete
// vol structures BlackConstantVol / ConstantOptionletVolatility / ConstantSwaptionVolatility
// / HestonBlackVolSurface / AndreasenHugeVolatilityInterpl(+adapters).
//
// Slice-wide %ignore'd already (top of file): BlackVarianceCurve, BlackVarianceSurface,
// SwaptionVolatilityMatrix, SabrSwaptionVolatilityCube, ZabrSwaptionVolatilityCube
// (all %extend smileSection/setInterpolation default-arg overloads that mis-emit).
%include "../SWIG/volatilities.i"

// localvolatilities.i: LocalConstantVol / LocalVolSurface / NoExceptLocalVolSurface /
// FixedLocalVolSurface / GridModelLocalVolSurface.  LocalConstantVol's (Date, vol, dc)
// ctor + LocalVolSurface's (Handle<BlackVolTermStructure>, Handle<YTS>, Handle<YTS>,
// Real underlying) ctor take by-value/Handle/shared_ptr args -> supported; localVol()
// is a NAMED method on the LocalVolTermStructure base.  FixedLocalVolSurface /
// GridModelLocalVolSurface %extend ctors take vector<Date>/vector<Time>/Matrix +
// nested Extrapolation enums.
//
// FixedLocalVolSurface::setInterpolation is a %extend with a default-arg
// (const std::string& interpolator = "") whose zero-arg overload the OO backend used to
// emit WITHOUT the `interpolator` parameter, yet the (shared) body still referenced it ->
// "use of undeclared identifier 'interpolator'".  2b-2: the OO backend now binds dropped
// defaulted %extend args to their default values inside the reduced helper, so this
// member is UN-ignored and binds.
%include "../SWIG/localvolatilities.i"

// volatilitymodels.i: historical-vol estimators (ConstantEstimator / ParkinsonSigma /
// GarmanKlassSigma1/3/4/5/6).  Each ctor takes Real args (clean) and a calculate()
// method taking/returning TimeSeries<Volatility|IntervalPrice>.  TimeSeries is NOT a
// bound type in this slice, so calculate() will register but is not exercised; the
// ctors are what bind.
%include "../SWIG/volatilitymodels.i"

// old_volatility.i: cap/floor + optionlet vol structures -- CapFloorTermVolatilityStructure
// (abstract) / CapFloorTermVolCurve / CapFloorTermVolSurface, StrippedOptionletBase
// (abstract) / StrippedOptionlet / OptionletStripper1 / StrippedOptionletAdapter.
// CapFloorTermVolCurve takes vector<Period> + vector<Volatility> (vecvalobj + vec ctor
// args) + by-value; its volatility() is a NAMED method.  StrippedOptionletAdapter wraps
// a shared_ptr<StrippedOptionletBase> into an OptionletVolatilityStructure.
%include "../SWIG/old_volatility.i"

// --- Phase-2b-2 (FDM operator framework): fdm.i -----------------------------
// fdm.i is the finite-difference operator/mesher layer (FdmLinearOpLayout /
// FdmLinearOpIterator / FdmMesher / the Fdm*Op operators / FdmSchemeDesc / the FDM
// boundary conditions).  It was whole-module-blocked in 2b-2 by two backend gaps that are
// now implemented in the scilab-oo backend:
//   * std::vector<unsigned int> method args/returns -- the layout/iterator expose
//     dim()/spacing()/coordinates() over std::vector<unsigned int> (== std::vector<Size>/
//     <Natural>).  Now marshalled as Scilab double row vectors (category "vecu").
//   * non-const Array& (in-out) -- some FDM ops take/return a non-const Array&.  Now
//     promoted to an extra Scilab output by the self-ful gateway (category in-out ref).
// fdm.i's prerequisites (common/vectors/options/basketoptions/dividends/settings/
// shortratemodels) are all already %include'd above, so the new transitive surface is just
// the FDM operator/mesher/boundary-condition layer.  The Python/Java/C#-only director proxy
// classes inside fdm.i (FdmLinearOpCompositeProxy / *Delegate, FdmStepConditionProxy, ...)
// are guarded by `#if defined(SWIGPYTHON)`/`SWIGJAVA`/`SWIGCSHARP` and are simply absent for
// Scilab (we do not subclass FDM operators from Scilab); the concrete operators, meshers,
// layout/iterator and scheme descriptors bind through the ordinary value/object marshalling.
//
// One residual %ignore: FdmStepConditionComposite::conditions() returns
// `const std::vector<ext::shared_ptr<StepCondition<Array> > >&` (a vecobj return).  The OO
// vecobj-return path stores each element via swigOOstoreVecObjIds<Root>, but the element's
// hierarchy ROOT here is the TEMPLATE-ID `StepCondition<Array>`, for which the helper's
// template-argument deduction fails to compile.  The composite is still fully constructible
// and its other members bind; only this getter is dropped.  (Backend gap: vecobj return
// whose element hierarchy-root is itself a template instance.)
%ignore QuantLib::FdmStepConditionComposite::conditions;
%ignore FdmStepConditionComposite::conditions;
%include "../SWIG/fdm.i"

// --- Phase-2c (coverage): swing options (swingoption.i) ---------------------
// swingoption.i declares VanillaSwingOption (a OneAssetOption: payoff +
// SwingExercise + min/max exercise rights), the FD Black-Scholes engine
// FdSimpleBSSwingEngine (takes a GeneralizedBlackScholesProcess), and
// FdSimpleExtOUJumpSwingEngine (an ExtOUWithJumps FD engine).  Included AFTER fdm.i
// so FdmSchemeDesc (the engine ctors' defaulted Douglas()/Hundsdorfer() scheme) is
// already defined.  SwingExercise (a BermudanExercise with a vector<Date> ctor) comes
// from exercise.i (already included); VanillaForwardPayoff / PlainVanillaPayoff from
// payoffs.i.  All of VanillaSwingOption / SwingExercise / FdSimpleBSSwingEngine bind +
// are smoke-tested + cross-checked vs native in test/t_swing.sce (golden_swing.cpp).
//
// FdSimpleExtOUJumpSwingEngine: BINDS (its symbols are in the linked QuantLib), but is
// NOT smoke-testable from Scilab -- its ctor needs an ExtOUWithJumpsProcess, built from
// an ExtendedOrnsteinUhlenbeckProcess whose ONLY ctor takes a std::function<Real(Real)>
// speed-level curve (the swingoption.i / stochasticprocess.i %extend ctors for it are
// #if SWIGPYTHON/JAVA/CSHARP only -- there is no Scilab-constructible ExtendedOU ctor).
// So the EXT-OU swing PATH cannot be driven from Scilab; the BS swing path is the
// bound + priced surface.  The engine class itself is left bound (compiles, registered).
%include "../SWIG/swingoption.i"

// --- Phase-2b-2 (model batch): Heston stochastic-local-vol (SLV) ------------
// slv.i: HestonSLVProcess + HestonSLVMCModel + HestonSLVFDMModel +
// HestonSLVFokkerPlanckFdmParams + FdmHestonGreensFct (enum struct).  Pulls fdm.i
// (the finite-difference framework -- FdmSchemeDesc / FdmSquareRootFwdOp transformation
// enum etc.); fdm.i's other %includes (options/basketoptions/dividends/settings/
// shortratemodels) are all already in the slice, so the new transitive surface is the
// FDM operator/mesher layer.  HestonProcess/HestonModel (options.i), LocalVolTermStructure
// + LocalConstantVol (localvolatilities.i) and the BrownianGenerator factories
// (randomnumbers.i) are already bound.
//   * HestonSLVProcess(shared_ptr<HestonProcess>, shared_ptr<LocalVolTermStructure>,
//     Real mixingFactor) -> all shared_ptr/Real -> clean ctor; it is a StochasticProcess.
//   * HestonSLVMCModel / HestonSLVFDMModel %extend ctors take shared_ptr<LocalVolTermStructure>
//     + shared_ptr<HestonModel> (+ params struct / brownian factory) + Date + Size/Real +
//     a std::vector<Date> mandatoryDates (defaulted std::vector<Date>()); the vector<Date>
//     arg has no Scilab marshalling but is DEFAULTED, so the reduced-arity ctor emits.
//     Their leverageFunction()/localVol()/hestonProcess() return shared_ptr -> bound.
//   * HestonSLVFokkerPlanckFdmParams %extend ctor is ~20 Size/Real scalars + three nested
//     enums (FdmHestonGreensFct::Algorithm, FdmSquareRootFwdOp::TransformationType) +
//     FdmSchemeDesc by value -> all scalar/enum/valobj -> constructs.
//
// IMPORTANT: slv.i's first %include is fdm.i (the full finite-difference framework:
// FdmLinearOp / FdmLinearOpComposite / FdmLinearOpLayout / FdmLinearOpIterator / FdmMesher
// + every Fdm*Op operator).  That framework hits SEVERAL backend gaps at once -- the
// layout/iterator classes expose std::vector<unsigned int> spacing()/dim()/coordinates()
// METHOD args+returns and the operator classes take/return non-const Array& (in-out) -- so
// pulling fdm.i breaks the build (errors in the FdmLinearOpLayout/Iterator dispatch tables).
// Mirroring the fxforward.i precedent above (which inlines its classes to avoid ql.i's
// whole-library pull-in), we do NOT %include slv.i.  Instead the SLV class declarations are
// inlined below VERBATIM from slv.i (minus the fdm.i pull-in).  Everything the SLV ctors
// need is already bound: FdmSchemeDesc + HestonModel/HestonProcess (options.i),
// LocalVolTermStructure (volatilities.i), BrownianGeneratorFactory (randomnumbers.i).  The
// one fdm.i type the params struct references -- FdmSquareRootFwdOp::TransformationType
// (enum { Plain, Power, Log }) -- is provided minimally here (the full FdmSquareRootFwdOp
// operator class is part of the fdm.i framework we deliberately skip).
// 2b-2: fdm.i (FDM operator framework) is now %include'd ABOVE (the two backend gaps it
// needed -- vector<unsigned int> + non-const-Array& in-out -- are implemented), so the full
// FdmSquareRootFwdOp (and its TransformationType enum, used by the params ctor below) comes
// from there.  The former minimal FdmSquareRootFwdOp stub + its `using` are removed to avoid
// a redefinition against fdm.i's real class.
%{
using QuantLib::HestonSLVProcess;
using QuantLib::HestonSLVMCModel;
using QuantLib::FdmHestonGreensFct;
using QuantLib::HestonSLVFDMModel;
using QuantLib::HestonSLVFokkerPlanckFdmParams;
%}

%shared_ptr(HestonSLVProcess);
class HestonSLVProcess : public StochasticProcess {
  public:
    HestonSLVProcess(const ext::shared_ptr<HestonProcess>& hestonProcess,
                     const ext::shared_ptr<LocalVolTermStructure>& leverageFct,
                     const Real mixingFactor = 1.0);
};

class HestonSLVMCModel {
  public:
    %extend {
        HestonSLVMCModel(
           const ext::shared_ptr<LocalVolTermStructure>& localVol,
           const ext::shared_ptr<HestonModel>& model,
           const ext::shared_ptr<BrownianGeneratorFactory>& brownianGeneratorFactory,
           const Date& endDate,
           Size timeStepsPerYear = 365,
           Size nBins = 201,
           Size calibrationPaths = (1 << 15),
           const std::vector<Date>& mandatoryDates = std::vector<Date>(),
           Real mixingFactor = 1.0) {
            return new HestonSLVMCModel(
                Handle<LocalVolTermStructure>(localVol), Handle<HestonModel>(model),
                brownianGeneratorFactory, endDate, timeStepsPerYear,
                nBins, calibrationPaths, mandatoryDates, mixingFactor);
        }
    }
    ext::shared_ptr<HestonProcess> hestonProcess() const;
    ext::shared_ptr<LocalVolTermStructure> localVol() const;
    ext::shared_ptr<LocalVolTermStructure> leverageFunction() const;
};

struct FdmHestonGreensFct {
    enum Algorithm { ZeroCorrelation, Gaussian, SemiAnalytical };
  private:
    FdmHestonGreensFct();
};

class HestonSLVFokkerPlanckFdmParams {
  public:
    %extend {
        HestonSLVFokkerPlanckFdmParams(
            Size xGrid, Size vGrid,
            Size tMaxStepsPerYear, Size tMinStepsPerYear,
            Real tStepNumberDecay,
            Size nRannacherTimeSteps,
            Size predictionCorretionSteps,
            Real x0Density, Real localVolEpsProb,
            Size maxIntegrationIterations,
            Real vLowerEps, Real vUpperEps, Real vMin,
            Real v0Density, Real vLowerBoundDensity, Real vUpperBoundDensity,
            Real leverageFctPropEps,
            FdmHestonGreensFct::Algorithm greensAlgorithm,
            FdmSquareRootFwdOp::TransformationType trafoType,
            FdmSchemeDesc schemeDesc) {

                const HestonSLVFokkerPlanckFdmParams params = {
                    xGrid, vGrid,
                    tMaxStepsPerYear, tMinStepsPerYear,
                    tStepNumberDecay,
                    nRannacherTimeSteps,
                    predictionCorretionSteps,
                    x0Density,
                    localVolEpsProb,
                    maxIntegrationIterations,
                    vLowerEps, vUpperEps, vMin,
                    v0Density, vLowerBoundDensity, vUpperBoundDensity,
                    leverageFctPropEps,
                    greensAlgorithm,
                    trafoType,
                    schemeDesc };

                return new HestonSLVFokkerPlanckFdmParams(params);
        }
    }
};

class HestonSLVFDMModel {
  public:
    %extend {
        HestonSLVFDMModel(
            const ext::shared_ptr<LocalVolTermStructure>& localVol,
            const ext::shared_ptr<HestonModel>& model,
            const Date& endDate,
            const HestonSLVFokkerPlanckFdmParams& params,
            const bool logging = false,
            const std::vector<Date>& mandatoryDates = std::vector<Date>(),
            Real mixingFactor = 1.0) {
            return new HestonSLVFDMModel(
                Handle<LocalVolTermStructure>(localVol), Handle<HestonModel>(model),
                endDate, params, logging, mandatoryDates, mixingFactor);
        }
    }
    ext::shared_ptr<HestonProcess> hestonProcess() const;
    ext::shared_ptr<LocalVolTermStructure> localVol() const;
    ext::shared_ptr<LocalVolTermStructure> leverageFunction() const;
};

// --- Phase-2b-2 (batch 2): spread-over-base discount curve ------------------
// spreaddiscountcurve.i: InterpolatedSpreadDiscountCurve<Interp> -- a YieldTermStructure
// that multiplies a base curve's discount factors by an interpolated spread term
// structure (the spread expressed as DiscountFactors at the given dates).  termstructures.i
// + interpolation.i are already in the slice.
//   * %template'd to SpreadDiscountCurve (=LogLinear), MonotonicLogCubicSpreadDiscountCurve,
//     NaturalLogCubicSpreadDiscountCurve, LogMixedLinearCubicSpreadDiscountCurve.
//   * ctor (Handle<YieldTermStructure> baseCurve, vector<Date> dates, vector<DiscountFactor>
//     dfs, Interpolator=default): Handle<YTS> is valobj, vector<Date> is vecvalobj (list of
//     Date _EObj), vector<DiscountFactor> is vec (row vector) -- all supported -> the 3-arg
//     ctor emits + constructs.  As a YieldTermStructure it carries the NAMED discount()/
//     zeroRate()/... methods -> the spread-discount VALUE is drivable + smoke-tested vs
//     native (golden_inflation_mc.cpp).
//   * baseCurve() returns a Handle (valobj) -> bound.  times()/dates()/data() return
//     std::vector by const-ref and nodes() returns vector<pair<Date,DiscountFactor>>
//     -- method vector RETURNs -> erroring stubs (method vector-return gap; the discount
//     value itself is the bound/verified surface).
%include "../SWIG/spreaddiscountcurve.i"

// --- Phase-2b-2 (batch 2): fitted-bond discount curve -----------------------
// fittedbondcurve.i: FittedBondDiscountCurve + the FittingMethod hierarchy
// (ExponentialSplinesFitting / NelsonSiegelFitting / SvenssonFitting / CubicBSplinesFitting
// / SimplePolynomialFitting / SpreadFittingMethod).  termstructures.i + interpolation.i +
// ratehelpers.i + optimizers.i are all already in the slice (the BondHelper hierarchy comes
// from ratehelpers.i; Constraint/OptimizationMethod from optimizers.i).
//   * FittingMethod is an abstract base (pure-virtual dtor) -- no ctor gateway; its NAMED
//     accessors size()/numberOfIterations()/minimumCostValue()/constrainAtZero() bind and
//     solution()/weights() return Array (qlarray return -> supported) -> drivable post-fit.
//   * FittedBondDiscountCurve ctors: the bond-helper ctor takes a
//     std::vector<shared_ptr<BondHelper>> (vecobj CTOR arg -> supported via list(...)) +
//     a FittingMethod (shared_ptr) + DayCounter/Calendar + Real/Size + an Array guess
//     (defaulted Array() -> the qlarray default arg is read from the gateway).  Both the
//     (Natural settlementDays, Calendar, helpers, ...) and (Date referenceDate, helpers,
//     ...) overloads emit; the parameters-ctor (Array parameters) also emits.  As a
//     YieldTermStructure its discount()/zeroRate() are NAMED -> the FITTED curve constructs
//     AND runs an internal least-squares fit at first query (no Scilab callback -- the
//     objective is internal to QuantLib) -> smoke-tested vs native.
//   * The fitting-method ctors take Array weights/l2 (qlarray, defaulted Array()) +
//     Constraint (valobj) + optional shared_ptr<OptimizationMethod>; ExponentialSplines/
//     NelsonSiegel/Svensson/SimplePolynomial all construct from defaults; CubicBSplines
//     takes a vector<Time> knotVector (vec ctor arg).  basisFunction(i,t) on CubicBSplines
//     is a NAMED scalar method.
%include "../SWIG/fittedbondcurve.i"

// --- Phase-2b-2 (batch 2): inflation (explicit canonical entry point) --------
// inflation.i was ALREADY pulled in transitively via bonds.i (bonds.i %includes
// inflation.i); the whole inflation surface (the abstract InflationTermStructure /
// ZeroInflationTermStructure / YoYInflationTermStructure bases, the index hierarchy
// InflationIndex -> ZeroInflationIndex / YoYInflationIndex + the concrete EUHICP / EUHICPXT
// / FRHICP / UKRPI / UKHICP / USCPI / ZACPI / AUCPI zero indexes and the YY* year-on-year
// indexes, the CPI utility enum + statics, the inflation coupons/cashflows/pricers, the
// PiecewiseZeroInflation / PiecewiseYoYInflation / ZeroInflationCurve / YoYInflationCurve
// curves, the ZeroCouponInflationSwap / YearOnYearInflationSwap / CPISwap instruments +
// their helpers + YoY cap/floor engines + price surfaces) is therefore ALREADY bound and
// compiling in the slice.  This explicit %include is the canonical entry point and is a
// no-op under the #ifndef quantlib_inflation_i guard.
//
// Bound + smoke-tested surface (cross-checked vs native in golden_inflation_mc.cpp):
//   * a ZeroInflationIndex (EUHICP / USCPI) constructs; addFixing(date,value) (from the
//     Index base) + fixing(date) give the index level (no curve needed for a past fixing).
//   * an InterpolatedZeroInflationCurve<Linear> (ZeroInflationCurve) constructs from
//     (referenceDate, vector<Date> dates, vector<Rate> rates, frequency, dayCounter) ->
//     vecvalobj + vec ctor args -> supported; its zeroRate(date)/zeroRate(time) are NAMED
//     ZeroInflationTermStructure methods -> the inflation zero rate is drivable + verified.
// Capability gaps within inflation (all SELF-HEAL -- no build break):
//   * CPILeg / yoyInflationLeg are GLOBAL free functions -> now EMITTED as self-less Scilab
//     gateways (funcName(args)); but their Leg (vector<shared_ptr<CashFlow>>) RETURN is a
//     method/free-function vecobj return -> erroring stub (cannot deliver a list out).
//   * the curve dates()/times()/data()/rates() const-ref vector returns + nodes()
//     vector<pair> returns are method vector RETURNs -> erroring stubs.
//   * inflationPeriod returns std::pair<Date,Date> (DatePair %template) BY VALUE: the OO
//     self-less-gateway return path now emits a std::pair<A,B> as a 2-item Scilab list whose
//     value-class elements (here Date) are each a stored _EObj -> inflationPeriod(date,freq)
//     now returns list(startDate, endDate), each a Date object (exercised in t_tails).
//   * the CPISwap / YoY swap fixedLeg()/inflationLeg()/cpiLeg() Leg returns -> stubs;
//     fairRate()/NPV() scalar methods bind (need a coupon pricer + curve set up).
//   * setSeasonality/seasonality() take/return shared_ptr<Seasonality> -> bound.
%include "../SWIG/inflation.i"

// --- Phase-2b-2 (batch 2): functions.i --------------------------------------
// functions.i: the UnaryFunction / BinaryFunction / ArrayFunction / CostFunction adapter
// classes.  EVERY class in this module is wrapped in `#if defined(SWIGPYTHON) ... #elif
// SWIGJAVA ... #elif SWIGCSHARP ... #endif` and is a DIRECTOR/CALLBACK adapter that wraps a
// host-language function object (PyObject* / a Java/C# delegate) so C++ can call back into
// it.  Under SWIGSCILAB none of those branches is active, so the module is EMPTY -- there is
// NO Scilab-visible class or function to bind.  Even if a branch were added, a Scilab
// function cannot be passed to C++ as a callback (the documented director/callback gap), so
// these adapters are fundamentally unbindable from Scilab.  Included here for completeness;
// it contributes nothing to the Scilab surface (WHOLE-MODULE callback-blocked).
%include "../SWIG/functions.i"

// --- Phase-2b-2 (batch 2): Monte-Carlo tools --------------------------------
// montecarlo.i: Path / Sample<Path> (SamplePath) / PathGenerator<GSG> / MultiPath /
// MultiPathGenerator<GSG> / BrownianBridge.  stochasticprocess.i + randomnumbers.i +
// linearalgebra.i are all already in the slice.
//   * Path: private default ctor (built only by a generator), NAMED scalar accessors
//     length()/value(i)/front()/back()/time(i) -> all bind + drivable.  The Python
//     __getitem__ %extend is SWIGPYTHON-only (no Scilab surface).
//   * Sample<Path> / Sample<MultiPath> (%template SamplePath/SampleMultiPath): the
//     %extend value()/weight() accessors come from randomnumbers.i's Sample<T> %extend;
//     Sample<Path>::value() returns a Path BY VALUE (valobj return -> bound), so a drawn
//     path is gen.next().value() then path.value(i).
//   * PathGenerator<GSG> (GaussianPathGenerator / GaussianSobolPathGenerator /
//     InvCumulativeMersenneTwisterPathGenerator): ctor takes shared_ptr<StochasticProcess>
//     + Time/Size + a GSG generator (by value -> the RNG-sequence valobj) + bool ->
//     all supported; next()/antithetic() return const Sample<Path>& (valobj return),
//     size()/timeGrid() bind.  Smoke-tested: a 1-D BS process path draw vs native.
//   * BrownianBridge: ctors (Size) / (vector<Time>) / (TimeGrid) -> supported; size()
//     is a NAMED scalar accessor (bound + smoke-tested).  Its times()/leftWeight()/
//     rightWeight()/stdDeviation() return std::vector<Real> BY VALUE and the %extend
//     transform()/bridgeIndex()/leftIndex()/rightIndex() return std::vector<Real|unsigned>
//     -- method vector RETURNs -> erroring stubs (method vector-return round-trip gap);
//     the size() accessor + construction is the bound/verifiable surface.
//   * getCovariance(...) is a %inline GLOBAL free function -> emitted as a self-less
//     Scilab gateway (funcName(args)); its args are Array + Matrix (both first-class
//     marshalled) and it returns a Matrix -> bound + smoke-tested vs native.
%include "../SWIG/montecarlo.i"

// --- Evaluation-date accessor (Task 10) -------------------------------------
// QuantLib's global evaluation date is reached via the Settings singleton.
// The Scilab-OO backend now emits the static accessor Settings::instance()
// (returning Settings&, stored as a borrowed/non-owning handle) plus the
// %extend setEvaluationDate/getEvaluationDate methods from settings.i, so the
// pricing scenarios pin the evaluation date through the real singleton via
// Settings_instance().setEvaluationDate(date) -- no helper class needed.

// --- infra/utility modules (containers + tracing toggles + std::tuple) -------------
// tuple.i: bare forward-declarations of the std::tuple<> partial specializations with
// %extend first()/second()/third() accessors.  No %template instantiation is requested
// here (and QuantLib's Scilab SWIG layer never instantiates a concrete tuple), so SWIG
// emits NO concrete class -- the templates are pure declarations.  Infra: no
// user-callable Scilab surface (would need a %template to materialize a usable type).
%include "../SWIG/tuple.i"
// tracing.i: two %inline free functions enableTracing()/disableTracing() that flip the
// QL_TRACE debug switch.  They ARE Scilab-callable global gateways; when QuantLib was
// built without QL_ENABLE_TRACING (Homebrew default) they are no-op-but-safe, so they
// bind and run.  Smoke-tested (call both) in t_infra.sce.
%include "../SWIG/tracing.i"
// timeseries.i: TimeSeries<Real> (%template RealTimeSeries, also VolatilityTimeSeries
// typedef) + IntervalPrice + TimeSeries<IntervalPrice> (%template IntervalPriceTimeSeries)
// + std::vector<IntervalPrice>.  RealTimeSeries is a genuinely usable date->Real
// container: the %extend ctor (vector<Date>, vector<Real>) builds it from two Scilab
// lists, and NAMED scalar/vector accessors size()/firstDate()/lastDate()/empty() (and the
// dates()/values() vector returns) bind.  The __getitem__/__setitem__ subscript helpers
// are SWIGPYTHON/SWIGR-only (no Scilab subscript surface).  IntervalPrice binds with its
// scalar open()/close()/high()/low()/value(Type) accessors + the static maker/extractors.
// Smoke-tested: build a RealTimeSeries from dates+values, check size()/firstDate()/
// lastDate(), and an IntervalPrice's OHLC accessors, vs native QuantLib.
%include "../SWIG/timeseries.i"
// timebasket.i: TimeBasket -- a date->amount (Real) map container.  Ctors TimeBasket()
// and TimeBasket(vector<Date>, vector<Real>) build it from two Scilab lists; size() is a
// NAMED scalar accessor and rebin(vector<Date>) returns a TimeBasket BY VALUE (valobj
// return) -- both bind.  The entire subscript/iterator %extend block (__getitem__/
// __setitem__/items/__iter__/__contains__) is SWIGPYTHON-only, so under Scilab the class
// is clean.  Smoke-tested: build a TimeBasket from dates+amounts, check size(), vs native.
%include "../SWIG/timebasket.i"
