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
// Golden bf_* / fwd_* values (golden_bonds.cpp):
//   bf_accrued=0.000000  bf_yield=0.030471  bf_clean=108.931474  bf_bps=0.045735
//   bf_duration=4.432494
//   fwd_price=103.845242 fwd_clean=103.845242
//
// BondFunctions statics (each takes the bond as a `const Bond&` valobj arg) and the
// BondForward ctor (`shared_ptr<Bond>` obj arg) are now exercised from Scilab: the OO
// backend recovers the declared param type by dynamic_cast/dynamic_pointer_cast through
// the stored Observable hierarchy root (Bond : Instrument : LazyObject : public *virtual*
// Observable ...), so they no longer SIGSEGV.  Every value below is cross-checked against
// golden_bonds.cpp.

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

// --- BondFunctions statics: each takes the FixedRateBond as a `const Bond&` (valobj)
//     arg, recovered via dynamic_cast through the stored Observable root (the fix). ---
Compounded = Compounding_Compounded;
ModifiedDur = Duration_Modified;
Clean      = BondPrice_Clean;

cp  = fixedBond.cleanPrice();
// yield(const Bond&, Bond::Price, DayCounter, Compounding, Frequency)
price = new_BondPrice(cp, Clean);
yld = BondFunctions_yield(fixedBond, price, fixDC, Compounded, Annual);
mprintf("bf_accrued=%.6f\n",  BondFunctions_accruedAmount(fixedBond));       // arity-1 valobj
mprintf("bf_yield=%.6f\n",    yld);
mprintf("bf_clean=%.6f\n",    BondFunctions_cleanPrice(fixedBond, yld, fixDC, Compounded, Annual));
mprintf("bf_bps=%.6f\n",      BondFunctions_bps(fixedBond, yld, fixDC, Compounded, Annual));
ir = new_InterestRate(yld, fixDC, Compounded, Annual);
mprintf("bf_duration=%.6f\n", BondFunctions_duration(fixedBond, ir, ModifiedDur));

// --- BondForward over the FixedRateBond: ctor takes a `shared_ptr<Bond>` (obj) arg,
//     recovered via dynamic_pointer_cast through the stored Observable root. ---
Long = Position_Long;
fwdMaturity = cal.adjust(new_Date(17, 6, 2024));
bf = new_BondForward(fixedBond.settlementDate(), fwdMaturity, Long, 100.0, ...
                     settlementDays, fixDC, cal, Following, fixedBond, h, h);
mprintf("fwd_price=%.6f\n", bf.forwardPrice());
mprintf("fwd_clean=%.6f\n", bf.cleanForwardPrice());

mprintf("RESULT-END\n");
