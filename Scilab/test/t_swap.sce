// Task 7 (Phase 2b-1): price a standard fixed-vs-Euribor6M VanillaSwap from
// Scilab 2026, against the loaded QuantLib slice.  Reference: a small C++ program
// (test/golden_swap.cpp) linked against the SAME Homebrew QuantLib that build.sh
// links the backend against.
//
// Scenario:
//   eval date     = 2021-06-01 (TARGET-adjusted, pinned via Settings_instance().setEvaluationDate)
//   term struct   = flat FlatForward(2, TARGET, 0.007, Actual365Fixed), wrapped as
//                   a YieldTermStructureHandle, used for BOTH forwarding + discounting
//   index         = Euribor6M(handle)
//   fixed leg     = Schedule(2021-06-03 -> 2031-06-03, Period(1,Years), TARGET,
//                   ModifiedFollowing/ModifiedFollowing, Backward, eom=0),
//                   Thirty360(BondBasis), fixed rate 0.01
//   float leg     = Schedule(2021-06-03 -> 2031-06-03, Period(6,Months), TARGET,
//                   ModifiedFollowing/ModifiedFollowing, Backward, eom=0),
//                   Actual360, spread 0
//   nominal       = 1e6 ; type = Payer ; engine = DiscountingSwapEngine(handle)
//
// Golden (Homebrew QuantLib, golden_swap.cpp):
//   npv = -28598.496300   fair = 0.007028   parnpv = 0.0000
//
// The flat 0.007 forward curve makes the float leg PV ~ paying 0.7%; the swap pays
// 1% fixed, so the payer NPV is negative and the fair rate sits at ~0.7028%.
//
// STATUS (Task 7): the VanillaSwap %extend ctor works -- the 9-arg form (omitting the
// trailing ext::optional<bool> withIndexedCoupons) constructs the swap correctly, every
// public field round-trips, and the swap PRICES, matching the golden.  The earlier
// "1st leg: d1==d2 (June 7th, 2021)" NPV failure was a SCENARIO bug: the TimeUnit enum
// codes were wrong (Years=5 is actually TimeUnit::Minutes; the real value is Years=3).
// Period(1, Minutes) made the annual fixed schedule advance one minute per step, yielding
// millions of degenerate intraday "dates" all on June 3rd whose accrual period start==end
// (same calendar day, differing high-resolution time) -- which is exactly what tripped
// InterestRate::compoundFactor.  With Years=3 the schedule is the intended 1Y/6M grid and
// NPV/fairRate match golden_swap.cpp (npv=-28598.50, fair=0.007028, parnpv~0).

exec(get_absolute_file_path("t_swap.sce") + "../out/loader.sce", -1);
mprintf("RESULT-BEGIN\n");

// Enum values now come from the generated loader constants (no hard-coded ints).
// Backward=0 ; VanillaSwap(Swap::Type) Payer=1 ; Thirty360::Convention BondBasis=1 ;
// TimeUnit { Days=0, Weeks=1, Months=2, Years=3, Hours=4, Minutes=5, ... } so
// Years=3, Months=2 (the earlier Years=5 was Minutes -> degenerate intraday schedule).
// Nested enums are emitted under their innermost enum name: Swap::Type -> Type_Payer,
// DateGeneration::Rule -> Rule_Backward, Thirty360::Convention -> Convention_BondBasis.
ModifiedFollowing = BusinessDayConvention_ModifiedFollowing;
DateGeneration_Backward = Rule_Backward;
VanillaSwap_Payer = Type_Payer;
Thirty360_BondBasis = Convention_BondBasis;
Years = TimeUnit_Years; Months = TimeUnit_Months;
settlementDays = 2;

dc365 = new_Actual365Fixed();
cal   = new_TARGET();

// pin the global evaluation date (TARGET-adjusted 2021-06-01 == 2021-06-01, a Tuesday)
// via the real Settings singleton: Settings_instance() returns Settings& stored as a
// borrowed (non-owning) handle, so setEvaluationDate mutates the ONE real singleton.
Settings_instance().setEvaluationDate(cal.adjust(new_Date(1, 6, 2021)));

// flat 0.7% forwarding + discounting curve (the generated FlatForward gateway takes
// a plain double rate, not a QuoteHandle; a flat 0.007 curve is identical either way)
ff = new_FlatForward(settlementDays, cal, 0.007, dc365);
h  = new_YieldTermStructureHandle(ff);

idx = new_Euribor6M(h);

start = new_Date(3, 6, 2021);
ed_   = new_Date(3, 6, 2031);

// eom passed as 0 (the OO gateway reads it as a double scalar, not a Scilab boolean)
fix = new_Schedule(start, ed_, new_Period(1, Years), cal, ...
                   ModifiedFollowing, ModifiedFollowing, DateGeneration_Backward, 0);
flt = new_Schedule(start, ed_, new_Period(6, Months), cal, ...
                   ModifiedFollowing, ModifiedFollowing, DateGeneration_Backward, 0);

fixDC = new_Thirty360(Thirty360_BondBasis);
fltDC = new_Actual360();

sw = new_VanillaSwap(VanillaSwap_Payer, 1.0e6, fix, 0.01, fixDC, flt, idx, 0.0, fltDC);
sw.setPricingEngine(new_DiscountingSwapEngine(h));

mprintf("npv=%.6f\n",  sw.NPV());
fair = sw.fairRate();
mprintf("fair=%.6f\n", fair);

// par-swap self-check: a swap struck at the fair rate has NPV ~ 0
swp = new_VanillaSwap(VanillaSwap_Payer, 1.0e6, fix, fair, fixDC, flt, idx, 0.0, fltDC);
swp.setPricingEngine(new_DiscountingSwapEngine(h));
mprintf("parnpv=%.4f\n", swp.NPV());

mprintf("RESULT-END\n");
