// Phase-2b-2 (cashflow/bond batch): construct + price a FixedRateBond and a
// ZeroCouponBond on a flat discount curve from Scilab 2026, against the loaded
// QuantLib slice.  Reference: test/golden_bonds.cpp, linked against the SAME Homebrew
// QuantLib that build.sh links the backend against.
//
// Golden values (golden_bonds.cpp):
//   fixed_npv=108.824088  fixed_clean=108.931474  fixed_dirty=108.931474
//   fixed_accrued=0.000000
//   zero_npv=85.978881    zero_clean=86.063724     zero_dirty=86.063724
//
// Scenario (identical to the golden):
//   eval date     = 2021-06-01 (TARGET-adjusted, pinned via Settings_instance())
//   discount TS   = flat FlatForward(2, TARGET, 0.03, Actual365Fixed) -> handle
//   FixedRateBond : settlementDays=3, face=100,
//                   Schedule(2021-06-15 -> 2026-06-15, Period(Annual), TARGET,
//                            Following/Following, Backward, eom=0),
//                   coupons [0.05], Thirty360(BondBasis), redemption 100
//   ZeroCouponBond: settlementDays=3, face=100, TARGET, maturity 2026-06-15,
//                   Following, redemption 100
//   engine        = DiscountingBondEngine(handle) (both)
//
// NOTE on BondFunctions and BondForward: both are present in the slice as TYPES but are
// NOT exercised here because they SIGSEGV under the current backend (a `const Bond&`
// valobj static arg, and a `shared_ptr<Bond>` ctor arg, are recovered with a plain
// static_cast on an Observable-rooted store pointer -- the base-subobject offset is not
// applied, so the recovered Bond is invalid; see quantlib_slice.i).  BondFunctions is
// %ignored so no crashing gateways exist; the bond's OWN instance methods below deliver
// the priced values, and yield/duration are covered by the C++ golden.

exec(get_absolute_file_path("t_bonds.sce") + "../out/loader.sce", -1);
mprintf("RESULT-BEGIN\n");

// enum/const aliases pulled from the generated loader constants (no hard-coded ints)
Following  = BusinessDayConvention_Following;
Annual     = Frequency_Annual;

settlementDays = 3;
face = 100.0;

dc365 = new_Actual365Fixed();
cal   = new_TARGET();
fixDC = new_Thirty360(Thirty360_BondBasis);

// pin the global evaluation date (TARGET-adjusted 2021-06-01)
Settings_instance().setEvaluationDate(cal.adjust(new_Date(1, 6, 2021)));

// flat 3% discount curve
ff = new_FlatForward(2, cal, 0.03, dc365);
h  = new_YieldTermStructureHandle(ff);

issue    = new_Date(15, 6, 2021);
maturity = new_Date(15, 6, 2026);

// FixedRateBond.  coupons passed as a Scilab row-vector (vector<Rate> ctor arg).
sched = new_Schedule(issue, maturity, new_Period(Annual), cal, ...
                     Following, Following, DateGeneration_Backward, 0);
fixedBond = new_FixedRateBond(settlementDays, face, sched, [0.05], fixDC, ...
                              Following, 100.0, issue);
fixedBond.setPricingEngine(new_DiscountingBondEngine(h));

mprintf("fixed_npv=%.6f\n",     fixedBond.NPV());
mprintf("fixed_clean=%.6f\n",   fixedBond.cleanPrice());
mprintf("fixed_dirty=%.6f\n",   fixedBond.dirtyPrice());
mprintf("fixed_accrued=%.6f\n", fixedBond.accruedAmount());

// ZeroCouponBond
zero = new_ZeroCouponBond(settlementDays, cal, face, maturity, Following, 100.0, issue);
zero.setPricingEngine(new_DiscountingBondEngine(h));
mprintf("zero_npv=%.6f\n",   zero.NPV());
mprintf("zero_clean=%.6f\n", zero.cleanPrice());
mprintf("zero_dirty=%.6f\n", zero.dirtyPrice());

mprintf("RESULT-END\n");
