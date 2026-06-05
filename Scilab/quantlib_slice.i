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
// Their constructors take shared_ptr<Derived> args (e.g. shared_ptr<Index>) whose
// stored hierarchy-root cast (to Observable) does not match the ctor signature.
// They are not part of the European-option spine; ignore them so the slice links.
// (A backend cast-to-declared-param-type would generalise this; deferred.)
%ignore SwapIndex;
%ignore SwapSpreadIndex;
%ignore LastFixingQuote;
%ignore FuturesConvAdjustmentQuote;
%ignore QuantLib::SwapIndex;
%ignore QuantLib::SwapSpreadIndex;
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
%ignore FdHestonHullWhiteVanillaEngine;  // unqualified HullWhite typedef
%ignore BlackVarianceCurve;              // %extend setInterpolation default-arg overload mis-emits parameter ref
%ignore BlackVarianceSurface;            // idem
%ignore SwaptionVolatilityMatrix;        // %extend smileSection default-arg overload mis-emits `extr` ref
%ignore SabrSwaptionVolatilityCube;      // %extend smileSection<> default-arg overload
%ignore ZabrSwaptionVolatilityCube;      // %extend smileSection default-arg overload mis-emits `extr` ref
%ignore AnalyticHestonHullWhiteEngine;   // unqualified HullWhite typedef
%ignore AnalyticH1HWEngine;              // unqualified HullWhite typedef
// Monte-Carlo engine %template instantiations (MCEuropeanEngine<PseudoRandom>, ...).
// Now that the OO backend emits ctors for domain %template classes (needed for the
// Handle<T> spine), these MC engine templates also try to emit ctors -- but their
// builder-style ctor signatures (Size/bool/BigNatural mixes with defaulted args)
// do not round-trip through the OO ctor path and fail to compile.  They are NOT part
// of the analytic European-option spine; ignore the underlying class templates so no
// ctor gateway is emitted for any of their %template instantiations.
%ignore MCEuropeanEngine;
%ignore MCAmericanEngine;
%ignore MCEuropeanHestonEngine;
%ignore MCDigitalEngine;
%ignore MCForwardEuropeanBSEngine;
%ignore MCForwardEuropeanHestonEngine;
%ignore MCEuropeanGJRGARCHEngine;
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
%ignore KInterpolatedYoYOptionletVolatilitySurface;
%ignore QuantLib::KInterpolatedYoYOptionletVolatilitySurface;

// --- Phase-2b-1: API-mismatch static members surfaced now that the OO backend
// emits static-member gateways.  Each of these statics is declared in the SWIG .i
// interface files but does not exist (or has a non-instantiable signature) in the
// Homebrew QuantLib 1.42.1 headers, so its emitted sci_<Class>_<method> gateway
// fails to compile.  None are part of the European-option / curve / swap pricing
// spine; %ignore them so no static gateway is emitted.
// The .i files declare these classes with `using QuantLib::X;` + bare `class X`,
// so SWIG registers the unqualified spelling; member %ignore must use it too.
%ignore DateParser::parse;                     // not present in HB 1.42.1 headers
%ignore LazyObject::forwardFirstNotificationOnly;   // non-static in HB 1.42.1
%ignore LazyObject::alwaysForwardNotifications;     // non-static in HB 1.42.1
%ignore LazyObject::forwardsAllNotifications;       // not present in HB 1.42.1
%ignore Settings::instance;                    // singleton: returns Settings& (copy ctor deleted)
%ignore IndexManager::instance;                // singleton: returns IndexManager& (copy ctor deleted)
%ignore IborCoupon::createAtParCoupons;        // not present in HB 1.42.1
%ignore IborCoupon::createIndexedCoupons;      // not present in HB 1.42.1
%ignore IborCoupon::usingAtParCoupons;         // not present in HB 1.42.1
%ignore FdBlackScholesVanillaEngine::make;     // builder ::make not present in HB 1.42.1
%ignore FdHestonVanillaEngine::make;           // builder ::make not present in HB 1.42.1
%ignore ZeroCouponInflationSwapHelper::forDates;  // not present in HB 1.42.1
%ignore YearOnYearInflationSwapHelper::forDates;  // not present in HB 1.42.1
%ignore FraRateHelper::forDates;               // not present in HB 1.42.1
%ignore SwapRateHelper::forDates;              // not present in HB 1.42.1
%ignore OISRateHelper::forDates;               // not present in HB 1.42.1
%ignore FxSwapRateHelper::forDates;            // not present in HB 1.42.1

%include "../SWIG/common.i"
%include "../SWIG/vectors.i"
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

// --- Yield-curve bootstrap spine (Task 11) ----------------------------------
%include "../SWIG/indexes.i"
%include "../SWIG/scheduler.i"
%include "../SWIG/ratehelpers.i"
%include "../SWIG/piecewiseyieldcurve.i"

// --- Vanilla-swap surface (Task 6) ------------------------------------------
%include "../SWIG/swap.i"

// --- Evaluation-date accessor (Task 10) -------------------------------------
// QuantLib's global evaluation date is reached via the Settings singleton
// (Settings::instance().evaluationDate()).  The Scilab-OO backend does not yet
// emit static methods (Settings::instance()) or global free functions, so the
// singleton is unreachable from Scilab through the normal path.  Expose a tiny
// helper CLASS instead: ordinary ctor + member methods ARE emitted by the OO
// backend, and they proxy to the Settings singleton.  This lets the pricing
// scenario pin a fixed, reproducible evaluation date.
%inline %{
namespace QuantLib {
class EvalDate {
public:
    EvalDate() {}
    void set(const Date& d) { Settings::instance().evaluationDate() = d; }
    Date get() const { return Settings::instance().evaluationDate(); }
};
}
%}
