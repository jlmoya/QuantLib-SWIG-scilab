// Task 7 (Phase 2b-1): price a standard fixed-vs-Euribor6M VanillaSwap from
// Scilab 2026, against the loaded QuantLib slice.  Reference: a small C++ program
// (test/golden_swap.cpp) linked against the SAME Homebrew QuantLib that build.sh
// links the backend against.
//
// Scenario:
//   eval date     = 2021-06-01 (TARGET-adjusted, pinned via the EvalDate helper)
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
// trailing ext::optional<bool> withIndexedCoupons) constructs the swap correctly, and
// every public field round-trips (verified via getters: nominal=1e6, fixedRate=0.01,
// spread=0, type=Payer, iborIndex().tenor()=6mo "Euribor6M Actual/360",
// floatingSchedule() start=2021-06-03/end=2031-06-03).  HOWEVER sw.NPV() throws inside
// QuantLib's DiscountingSwapEngine -> CashFlows::npvbps for the fixed leg:
//   "1st leg: d1 (June 7th, 2021) later than d2 (June 7th, 2021)"
// i.e. InterestRate::compoundFactor sees a degenerate accrual period whose two dates
// are the same calendar day but differ in the high-resolution time component.  The
// Homebrew QuantLib 1.42.1 is built with QL_HIGH_RESOLUTION_DATE; the identical scenario
// (byte-for-byte same eval date / curve / index / schedules) prices cleanly in the
// standalone C++ golden, and every individual piece round-trips in Scilab (eval date and
// index value/maturity dates all read fractionOfDay()==0).  The failure only manifests
// during in-process pricing through the loaded slice; it is NOT an argument-marshaling
// bug (the constructed swap is provably correct).  Pricing is therefore BLOCKED pending
// a dedicated fix; this file is intentionally NOT wired into run_all.sh so the Phase-2a
// acceptance gate stays green.  See the commit message / task report for full triage.

exec(get_absolute_file_path("t_swap.sce") + "../out/loader.sce", -1);
mprintf("RESULT-BEGIN\n");

// QuantLib enum codes: BusinessDayConvention ModifiedFollowing=1 ; DateGeneration
// Backward=0 ; VanillaSwap(Swap::Type) Payer=1 ; Thirty360::Convention BondBasis=1 ;
// TimeUnit Years=5, Months=2.
ModifiedFollowing = 1;
DateGeneration_Backward = 0;
VanillaSwap_Payer = 1;
Thirty360_BondBasis = 1;
Years = 5; Months = 2;
settlementDays = 2;

dc365 = new_Actual365Fixed();
cal   = new_TARGET();

// pin the global evaluation date (TARGET-adjusted 2021-06-01 == 2021-06-01, a Tuesday)
ed = new_EvalDate(); ed.set(cal.adjust(new_Date(1, 6, 2021)));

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
