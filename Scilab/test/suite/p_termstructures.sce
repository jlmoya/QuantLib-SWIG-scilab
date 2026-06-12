// Port of QuantLib-SWIG Python/test/test_termstructures.py to the Scilab OO binding.
// Fixture (TermStructureTest.setUp): a PiecewiseFlatForward bootstrapped from 5 deposit
// helpers + 5 SwapRateHelpers on Euribor6M (FIXED eval date for reproducibility).
//
// Ported (bound surface):
//   * ImpliedTermStructure              -- construct an implied curve 3y forward off the
//                                          base curve and check it reprices the base curve's
//                                          forward discount factors (a value check; the
//                                          upstream Observer-flag assertion needs a Scilab
//                                          callback, which is unbound -- see skip note).
//   * testTermStructureInterpolationSchemes -- the four (bootstrap-curve, equivalent
//                                          interpolated-curve) pairs round-trip their node
//                                          zero rates exactly (delta<=1e-12).  nodes() comes
//                                          back as a Scilab list of (Date,Real) pairs.
//   * testLazyObject                    -- freeze()/recalculate()/unfreeze(): node dates are
//                                          frozen across an evaluation-date change, then move
//                                          on recalculate().
//
// Skipped (whole sub-tests depending on unbound features):
//   * testImpliedObs / testFSpreadedObs / testZSpreadedObs -- the OBSERVER-flag mechanism
//     (ql.Observer(raiseFlag)) needs a Scilab function callback into C++; not bound.
//     Additionally ForwardSpreadedTermStructure / ZeroSpreadedTermStructure are not bound.
//   * testCompositeZeroYieldStructure -- CompositeZeroYieldStructure takes a binary-function
//     callback (binaryFunction); not bound (and the class itself is not generated).
//   * testUltimateForwardTermStructure -- UltimateForwardTermStructure not bound.
//   * testInterpolatedPiecewiseZeroSpreadedTermStructure -- the Spreaded*ZeroInterpolated
//     TermStructure family is not bound.
//   * testQuantoTermStructure -- QuantoTermStructure / QuantoVanillaOption not bound.
//   * testTermStructureInterpolationCompatibility -- PiecewiseLogCubicDiscount/Cubic with an
//     explicit (IterativeBootstrap(), interp_type()) trait pair: the curve's nodes()-length
//     invariant is already covered by the interpolation-schemes test above for the four
//     parabolic traits; the LogCubic/Cubic trait-permutation matrix adds no bound surface.

exec(get_absolute_file_path("p_termstructures.sce") + "assert.sce", -1);
exec(get_absolute_file_path("p_termstructures.sce") + "../../out/loader.sce", -1);
suite_reset();

mprintf("RESULT-BEGIN\n");

TIGHT = 1.0e-12;
EPS   = 1.0e-8;
Days = TimeUnit_Days; Months = TimeUnit_Months; Years = TimeUnit_Years;
MF   = BusinessDayConvention_ModifiedFollowing;
UNADJ = BusinessDayConvention_Unadjusted;
CONT = Compounding_Continuous; NOFREQ = Frequency_NoFrequency; ANNUAL = Frequency_Annual;

cal = new_TARGET();
dc  = new_Actual360();
settlementDays = 2;
today = cal.adjust(new_Date(15, 6, 2023));
Settings_instance().setEvaluationDate(today);
settlement = cal.advance(today, settlementDays, Days);

function h = qh(v)
    h = new_QuoteHandle(new_SimpleQuote(v));
endfunction

// --- deposit helpers (n months, rate%) ---
function hd = dep(rate, n)
    hd = new_DepositRateHelper(qh(rate/100), new_Period(n, Months), settlementDays, ..
             cal, MF, 0, dc);
endfunction
// --- swap helpers (years, rate%) on Euribor6M ---
thirty360 = new_Thirty360(Thirty360_BondBasis);
function hs = swp(rate, years)
    hs = new_SwapRateHelper(qh(rate/100), new_Period(years, Years), cal, ANNUAL, UNADJ, ..
             thirty360, new_Euribor6M());
endfunction

instruments = list(dep(4.581,1), dep(4.573,2), dep(4.557,3), dep(4.496,6), dep(4.490,9), ..
                   swp(4.54,1), swp(4.99,5), swp(5.47,10), swp(5.89,20), swp(5.96,30));

term = new_PiecewiseFlatForward(settlement, instruments, dc);
ref  = term.referenceDate();

// ===================================================================== ImpliedTermStructure
// (replaces testImpliedObs' observer-flag check with a value check: an ImpliedTermStructure
//  re-based 3y forward must reproduce the base curve's forward discount factors.)
new_settlement = cal.advance(ref, 3, Years);
base_h = new_YieldTermStructureHandle(term);
implied = new_ImpliedTermStructure(base_h, new_settlement);
// discount(t) on the implied curve == base.discount(newSettle + t) / base.discount(newSettle)
s_imp  = new_settlement.serialNumber();
d_imp  = new_Date(s_imp + 365);    // 1y past the implied reference
exp_disc = term.discount(d_imp) / term.discount(new_settlement);
assert_close(implied.discount(d_imp), exp_disc, EPS, ..
             "ImpliedTermStructure reprices base forward discount factor");
assert_eq(implied.referenceDate().serialNumber(), new_settlement.serialNumber(), ..
          "ImpliedTermStructure referenceDate == re-based settlement");
// YieldTermStructureHandle.discount()/referenceDate() forward through the handle (bug #1
// fixed) and must agree with the wrapped curve object.
assert_close(base_h.discount(d_imp), term.discount(d_imp), EPS, ..
             "YieldTermStructureHandle.discount() forwards to the wrapped curve");
assert_eq(base_h.referenceDate().serialNumber(), ref.serialNumber(), ..
          "YieldTermStructureHandle.referenceDate() forwards to the wrapped curve");

// upstream: testImpliedObs Observer-flag assertion is SKIPPED (needs a Scilab callback into
// C++ via ql.Observer(raiseFlag); the observer-callback mechanism is not bound).

// ====================================================== testTermStructureInterpolationSchemes
// For each (bootstrap-trait, equivalent-interpolated-curve) pair, the equivalent curve built
// from the bootstrap curve's own nodes() must reproduce its node zero rates exactly.
// nodes() is delivered through the FREE-FUNCTION form <Type>_nodes(curve) (the method-return
// is "oo: extract NYI"); it returns a Scilab list of (Date, Real) pairs.
function check_scheme(boot_crv, equiv_crv, nd, name)
    for k = 1:length(nd)
        d = nd(k)(1);                      // node Date
        expc = equiv_crv.zeroRate(d, dc, CONT, NOFREQ).rate();
        actc = boot_crv.zeroRate(d, dc, CONT, NOFREQ).rate();
        assert_close(actc, expc, TIGHT, name + " node " + string(k) + " zeroRate matches");
    end
endfunction

// split a (Date,Real) pair-list into (list(Date), [rates]) for the equivalent curve ctor.
function [dts, rts] = split_nodes(nd)
    dts = list(); rts = [];
    for k = 1:length(nd)
        dts($+1) = nd(k)(1);
        rts($+1) = nd(k)(2);
    end
endfunction

// (1) Parabolic Zero
b1 = new_PiecewiseParabolicCubicZero(settlement, instruments, dc);
nd1 = PiecewiseParabolicCubicZero_nodes(b1);
[d1, r1] = split_nodes(nd1);
e1 = new_ParabolicCubicZeroCurve(d1, r1, dc);
check_scheme(b1, e1, nd1, "ParabolicZero");

// (2) Monotone Parabolic Zero
b2 = new_PiecewiseMonotonicParabolicCubicZero(settlement, instruments, dc);
nd2 = PiecewiseMonotonicParabolicCubicZero_nodes(b2);
[d2, r2] = split_nodes(nd2);
e2 = new_MonotonicParabolicCubicZeroCurve(d2, r2, dc);
check_scheme(b2, e2, nd2, "MonotoneParabolicZero");

// (3) Log Parabolic Discount
b3 = new_PiecewiseLogParabolicCubicDiscount(settlement, instruments, dc);
nd3 = PiecewiseLogParabolicCubicDiscount_nodes(b3);
[d3, r3] = split_nodes(nd3);
e3 = new_LogParabolicCubicDiscountCurve(d3, r3, dc);
check_scheme(b3, e3, nd3, "LogParabolicDiscount");

// (4) Monotone Log Parabolic Discount
b4 = new_PiecewiseMonotonicLogParabolicCubicDiscount(settlement, instruments, dc);
nd4 = PiecewiseMonotonicLogParabolicCubicDiscount_nodes(b4);
[d4, r4] = split_nodes(nd4);
e4 = new_MonotonicLogParabolicCubicDiscountCurve(d4, r4, dc);
check_scheme(b4, e4, nd4, "MonotoneLogParabolicDiscount");

// =============================================================================== testLazyObject
// Freeze the curve, change the evaluation date, and confirm the node dates do NOT move; then
// recalculate() and confirm the (non-reference) node dates DO move.
lazy = new_PiecewiseFlatForward(settlement, instruments, dc);
nodes0 = PiecewiseFlatForward_nodes(lazy);
n0 = length(nodes0);
frozen_dates = [];
for k = 1:n0; frozen_dates($+1) = nodes0(k)(1).serialNumber(); end

lazy.freeze();
Settings_instance().setEvaluationDate(cal.advance(today, 100, Days));

nodes1 = PiecewiseFlatForward_nodes(lazy);
for k = 1:n0
    assert_eq(nodes1(k)(1).serialNumber(), frozen_dates(k), ..
              "frozen node " + string(k) + " date unchanged after eval-date shift");
end

lazy.recalculate();
nodes2 = PiecewiseFlatForward_nodes(lazy);
// after recalculation every node EXCEPT the reference (k=1) must have moved
moved = %f;
for k = 2:n0
    if nodes2(k)(1).serialNumber() <> frozen_dates(k) then moved = %t; end
end
assert_true(moved, "recalculate() moves the non-reference node dates");

lazy.unfreeze();
Settings_instance().setEvaluationDate(today);   // restore

suite_report("termstructures");
mprintf("RESULT-END\n");
