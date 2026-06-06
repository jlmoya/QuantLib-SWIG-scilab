// Phase-2b-2 (remaining %ignore-tail batch): exercise the newly-bound surface from Scilab
// 2026 against the loaded QuantLib slice.  Reference: test/golden_tails.cpp, linked against
// the SAME Homebrew QuantLib 1.42.1 the backend links against.  Every pin below is
// cross-checked vs that C++ golden -- NO unverified pins.
//
// What this covers (the backend capabilities added in this batch):
//   * std::pair<A,B> return as a 2-item Scilab list (lst(1), lst(2)):
//       - CashFlows_npvbps(leg, ycurve, false, refDate, refDate) -> list(NPV, BPS)   [STATIC]
//       - inflationPeriod(date, Monthly)                          -> list(start,end) [FREE FN]
//   * %extend-STATIC body materialization:
//       - CashFlows_previousCashFlow / CashFlows_nextCashFlow(leg, false, refDate) -> CashFlow
//         (each is a %extend static whose body returns *iterator; the OO static path now
//         materialises that body in a free helper instead of calling a nonexistent member).
//   * The Heston-HullWhite FD engine (un-ignored): FdHestonHullWhiteVanillaEngine builds +
//     prices a European call (HullWhiteProcess is bound, so the engine is fully drivable).
//
// Golden values (golden_tails.cpp):
//   npvbps_npv=109.026497 npvbps_bps=0.037744
//   prev_amt=5.000000 prev_date=44727  next_amt=5.000000 next_date=45092
//   infl_start=44348 infl_end=44377
//   hhw_npv=10.370149
//
// Scenario (identical to the golden):
//   eval date   = 2021-06-01 (TARGET-adjusted, pinned via Settings_instance())
//   discount TS = flat FlatForward(2, TARGET, 0.03, Actual365Fixed) -> handle h, curve ff
//   FixedRateBond : settlementDays=3, face=100, Schedule(2021-06-15 -> 2026-06-15,
//                   Period(Annual), TARGET, Following/Following, Backward, eom=0),
//                   coupons [0.05], Thirty360(BondBasis), redemption 100
//   leg = Bond_cashflows(fixedBond)   (Leg -> Scilab list of CashFlow _EObj)
//   refDate = 2023-01-01 (settlement/npv date AFTER the first coupon; includeSettle=false)

exec(get_absolute_file_path("t_tails.sce") + "../out/loader.sce", -1);
mprintf("RESULT-BEGIN\n");

Following = BusinessDayConvention_Following;
Annual    = Frequency_Annual;
Monthly   = Frequency_Monthly;

dc365 = new_Actual365Fixed();
cal   = new_TARGET();
fixDC = new_Thirty360(Thirty360_BondBasis);

// pin the global evaluation date (TARGET-adjusted 2021-06-01)
Settings_instance().setEvaluationDate(cal.adjust(new_Date(1, 6, 2021)));

// flat 3% discount curve: ff is the YieldTermStructure object; h its handle
ff = new_FlatForward(2, cal, 0.03, dc365);
h  = new_YieldTermStructureHandle(ff);

issue    = new_Date(15, 6, 2021);
maturity = new_Date(15, 6, 2026);
sched = new_Schedule(issue, maturity, new_Period(Annual), cal, ...
                     Following, Following, DateGeneration_Backward, 0);
fixedBond = new_FixedRateBond(3, 100.0, sched, [0.05], fixDC, Following, 100.0, issue);
fixedBond.setPricingEngine(new_DiscountingBondEngine(h));

// Leg -> Scilab list of CashFlow _EObj (vecobj return via the self-ful gateway).
leg = Bond_cashflows(fixedBond);

// settlement/npv date AFTER the first coupon (2022-06-15) so prev & next are non-empty.
refDate = new_Date(1, 1, 2023);

// --- std::pair<Real,Real> return: CashFlows_npvbps -> list(NPV, BPS) ----------
// The real static overload takes (const Leg&, const YieldTermStructure&, bool, Date, Date);
// pass the curve object ff (a YieldTermStructure) -- NOT the handle.
nb = CashFlows_npvbps(leg, ff, 0, refDate, refDate);
mprintf("npvbps_npv=%.6f\n", nb(1));
mprintf("npvbps_bps=%.6f\n", nb(2));

// --- %extend-static iterators: previous/next CashFlow -> a CashFlow _EObj ------
pcf = CashFlows_previousCashFlow(leg, 0, refDate);
mprintf("prev_amt=%.6f\n", pcf.amount());
mprintf("prev_date=%d\n",  pcf.date().serialNumber());
ncf = CashFlows_nextCashFlow(leg, 0, refDate);
mprintf("next_amt=%.6f\n", ncf.amount());
mprintf("next_date=%d\n",  ncf.date().serialNumber());

// --- std::pair<Date,Date> return: inflationPeriod -> list(startDate, endDate) --
ip = inflationPeriod(new_Date(15, 6, 2021), Monthly);
mprintf("infl_start=%d\n", ip(1).serialNumber());
mprintf("infl_end=%d\n",   ip(2).serialNumber());

// --- FdHestonHullWhiteVanillaEngine (un-ignored): build + price a European call -
optExpiry = new_Date(1, 6, 2022);
spot = new_SimpleQuote(100.0);
rTS  = new_FlatForward(cal.adjust(new_Date(1, 6, 2021)), 0.05, dc365);
qTS  = new_FlatForward(cal.adjust(new_Date(1, 6, 2021)), 0.00, dc365);
hSpot = new_QuoteHandle(spot);
hRTS  = new_YieldTermStructureHandle(rTS);
hQTS  = new_YieldTermStructureHandle(qTS);
hestonProc  = new_HestonProcess(hRTS, hQTS, hSpot, 0.04, 1.0, 0.04, 0.2, -0.3);
hestonModel = new_HestonModel(hestonProc);
hwProc      = new_HullWhiteProcess(hRTS, 0.05, 0.01);
opt = new_VanillaOption(new_PlainVanillaPayoff(Option_Call, 100.0), ...
                        new_EuropeanExercise(optExpiry));
opt.setPricingEngine(new_FdHestonHullWhiteVanillaEngine(hestonModel, hwProc, 0.0, ...
                                                        50, 100, 20, 10));
mprintf("hhw_npv=%.6f\n", opt.NPV());

mprintf("RESULT-END\n");
