// Phase-2b-2 (cashflow/leg/schedule INTROSPECTION): exercise the vector-of-objects
// RETURN surfaces from Scilab 2026 against the loaded QuantLib slice.  These return a
// Leg (= std::vector<ext::shared_ptr<CashFlow>>) or a std::vector<Date>, which the OO
// backend now hands back as a Scilab list(...) of external objects (_EObj) -- the
// gateway hand-builds the list (the framework table-driven invoke path cannot).
// Reference: test/golden_introspect.cpp, linked against the SAME Homebrew QuantLib that
// build.sh links the backend against.  EVERY count/value below is cross-checked there.
//
// Golden (golden_introspect.cpp):
//   ncf=6  cf_last_amt=100.000000  cf_last_date=46188  cf0_amt=5.000000
//   nred=1 red0_amt=100.000000
//   nsched=6 sched0=44362 schedN=46188
//   nfix=10 nflt=20
//   ncurve=3 curve0=44362
//   nlegb=5 legb0_amt=5.000000
//
// Surfaces exercised (all formerly erroring stubs -- "unsupported return type" / a
// single _EObj instead of a list):
//   * Bond::cashflows() / Bond::redemptions()  (instance method, Leg return)
//   * Schedule::dates()                          (instance method, vector<Date> return)
//   * VanillaSwap::fixedLeg()/floatingLeg()      (inherited from FixedVsFloatingSwap)
//   * ZeroCurve::dates()                         (curve, vector<Date> return)
//   * FixedRateLeg(...)                          (GLOBAL free-function leg builder, Leg return)

exec(get_absolute_file_path("t_introspect.sce") + "../out/loader.sce", -1);
mprintf("RESULT-BEGIN\n");

Following  = BusinessDayConvention_Following;
ModifiedFollowing = BusinessDayConvention_ModifiedFollowing;
Annual     = Frequency_Annual;
Years = TimeUnit_Years; Months = TimeUnit_Months;

dc365 = new_Actual365Fixed();
cal   = new_TARGET();
fixDC = new_Thirty360(Thirty360_BondBasis);

// pin the global evaluation date (TARGET-adjusted 2021-06-01)
Settings_instance().setEvaluationDate(cal.adjust(new_Date(1, 6, 2021)));

issue    = new_Date(15, 6, 2021);
maturity = new_Date(15, 6, 2026);

// --- FixedRateBond cashflows() / redemptions() ------------------------------
sched = new_Schedule(issue, maturity, new_Period(Annual), cal, ...
                     Following, Following, DateGeneration_Backward, 0);
fixedBond = new_FixedRateBond(3, 100.0, sched, [0.05], fixDC, Following, 100.0, issue);

// cashflows() returns a Leg -> Scilab list of CashFlow _EObj.  Index the last element
// by its numeric position (a list `$`/end resolves through _EObj extract, which the OO
// runtime does not implement); ncf is known + cross-checked, so use it directly.
cfs = Bond_cashflows(fixedBond);
ncf = size(cfs);
printf("ncf=%d\n", ncf);                             // 6
last = cfs(ncf);
printf("cf_last_amt=%.6f\n", last.amount());         // 100.000000 (redemption)
printf("cf_last_date=%d\n",  last.date().serialNumber());  // 46188
printf("cf0_amt=%.6f\n", cfs(1).amount());           // 5.000000 (first coupon)

reds = Bond_redemptions(fixedBond);
printf("nred=%d\n", size(reds));                     // 1
printf("red0_amt=%.6f\n", reds(1).amount());         // 100.000000

// --- Schedule::dates() -> Scilab list of Date _EObj -------------------------
sd = Schedule_dates(sched);
nsched = size(sd);
printf("nsched=%d\n", nsched);                       // 6
printf("sched0=%d\n", sd(1).serialNumber());         // 44362
printf("schedN=%d\n", sd(nsched).serialNumber());    // 46188

// --- VanillaSwap fixedLeg()/floatingLeg() (inherited from FixedVsFloatingSwap) ---
ffs = new_FlatForward(2, cal, 0.007, dc365);
hs  = new_YieldTermStructureHandle(ffs);
idx = new_Euribor6M(hs);
sstart = new_Date(3, 6, 2021);
send   = new_Date(3, 6, 2031);
fix = new_Schedule(sstart, send, new_Period(1, Years), cal, ...
                   ModifiedFollowing, ModifiedFollowing, DateGeneration_Backward, 0);
flt = new_Schedule(sstart, send, new_Period(6, Months), cal, ...
                   ModifiedFollowing, ModifiedFollowing, DateGeneration_Backward, 0);
sw = new_VanillaSwap(Swap_Payer, 1.0e6, fix, 0.01, fixDC, flt, idx, 0.0, new_Actual360());
printf("nfix=%d\n", size(FixedVsFloatingSwap_fixedLeg(sw)));     // 10
printf("nflt=%d\n", size(FixedVsFloatingSwap_floatingLeg(sw)));  // 20

// --- curve dates(): build a ZeroCurve FROM a list(dates) and read dates() BACK ---
cdates = list(new_Date(15,6,2021), new_Date(15,6,2023), new_Date(15,6,2026));
zc = new_ZeroCurve(cdates, [0.02 0.025 0.03], dc365);
zd = ZeroCurve_dates(zc);
printf("ncurve=%d\n", size(zd));                     // 3
printf("curve0=%d\n", zd(1).serialNumber());         // 44362

// --- free-function leg builder FixedRateLeg(schedule, dayCount, nominals, rates) ---
legb = FixedRateLeg(sched, fixDC, [100.0], [0.05]);
printf("nlegb=%d\n", size(legb));                    // 5
printf("legb0_amt=%.6f\n", legb(1).amount());        // 5.000000

mprintf("RESULT-END\n");
