// Acceptance test for the LAST residual %ignore-tail batch (scilab-oo backend Items A+B):
//   * Item A-arg : EvolutionDescription(vector<Time>, vector<Time>, vector<pair<Size,Size>>)
//                  -- the std::vector<std::pair<unsigned int,unsigned int>> relevanceRates
//                  ctor arg (multi-token "unsigned int" mangling fix), passed as a Scilab
//                  list of [a b] numeric pairs.  numberOfRates/numberOfSteps/firstAliveRate
//                  prove the object constructed; relevanceRates() (a vecpair-returning
//                  %extend MEMBER) is NOW read back too -- it binds via the self-ful method
//                  gateway's %extend-body trampoline (a Scilab list of [first last] pairs).
//   * Item A-ret : DiscountCurve.nodes() -> vector<pair<Date,DiscountFactor>>, a MIXED
//                  vecpair RETURN delivered as a Scilab list of list(dateObj, df).
//   * Item B     : CashFlows_npv(leg, InterestRate, ...) -- the InterestRate overload (same
//                  arity as the YieldTermStructure overload, distinguished only by the arg's
//                  CLASS via the class-aware static-overload dispatch); and
//                  CapFloorTermVolCurve.volatility(Period, strike) -- the Period overload
//                  (same arity + slot kind as the Date overload, routed by the class-aware
//                  METHOD-overload dispatch).
//
// EVERY printed key is cross-checked vs native QuantLib in test/golden_residuals.cpp.
exec(get_absolute_file_path("t_residuals.sce") + "../out/loader.sce", -1);
mprintf("RESULT-BEGIN\n");

Following  = BusinessDayConvention_Following;
Annual     = Frequency_Annual;
Compounded = Compounding_Compounded;
Years      = TimeUnit_Years;

dc365 = new_Actual365Fixed();
cal   = new_TARGET();

// ---------------------------------------------------------------------------
// Item A-arg: EvolutionDescription(rateTimes, evolutionTimes, relevanceRates)
//   relevanceRates is a vector<pair<Size,Size>> -> a Scilab list of [a b] pairs.
// ---------------------------------------------------------------------------
rateTimes = [0.5 1.0 1.5 2.0];
evolTimes = [0.5 1.0 1.5];
rel       = list([0 1], [1 2], [2 3]);
evo = new_EvolutionDescription(rateTimes, evolTimes, rel);
mprintf("evo_nrates=%d\n", evo.numberOfRates());   // 3
mprintf("evo_nsteps=%d\n", evo.numberOfSteps());   // 3
fa = evo.firstAliveRate();                          // %extend vecu return (row vector)
mprintf("evo_fa_n=%d\n", size(fa, "*"));            // 3
mprintf("evo_fa=%d,%d,%d\n", fa(1), fa(2), fa(3));  // 0,1,2
// relevanceRates(): a vecpair-returning %extend MEMBER -> a Scilab list of [first last]
// pairs.  Routed to the self-ful method gateway, which now materializes the %extend body
// (swigOOextend_EvolutionDescription_relevanceRates) and calls it.  rr(2) is the 2nd pair.
rr = EvolutionDescription_relevanceRates(evo);
mprintf("evo_rr_n=%d\n", size(rr));                 // 3
mprintf("evo_rr2=%d,%d\n", rr(2)(1), rr(2)(2));     // 1,2

// ---------------------------------------------------------------------------
// Item A-ret: DiscountCurve.nodes() -> list of list(dateObj, discountFactor)
//   built directly from dates + discount factors -> nodes() returns exactly those pairs.
// ---------------------------------------------------------------------------
d0 = new_Date(15, 6, 2023);
Settings_instance().setEvaluationDate(d0);
dates = list(new_Date(15,6,2023), new_Date(15,6,2024), new_Date(15,6,2025), new_Date(15,6,2026));
dfs   = [1.0 0.96 0.915 0.86];
dcurve = new_DiscountCurve(dates, dfs, dc365);
nd = DiscountCurve_nodes(dcurve);                   // self-ful gateway (vecpair return)
mprintf("nodes_n=%d\n", size(nd));                  // 4
// each node is list(Date _EObj, df). lst(i)(1) is a Date object; lst(i)(2) is the df.
mprintf("node1_serial=%d\n", nd(1)(1).serialNumber());   // 45092
mprintf("node1_df=%.6f\n",   nd(1)(2));                   // 1.000000
mprintf("node4_serial=%d\n", nd(4)(1).serialNumber());   // 46188
mprintf("node4_df=%.6f\n",   nd(4)(2));                   // 0.860000

// ---------------------------------------------------------------------------
// Item B (static, class-aware): CashFlows_npv(leg, InterestRate, incl, settle, npv)
//   the InterestRate overload (vs the YieldTermStructure overload -- same arity).
// ---------------------------------------------------------------------------
fixDC = new_Thirty360(Thirty360_BondBasis);
issue    = new_Date(15, 6, 2023);
maturity = new_Date(15, 6, 2026);
sched = new_Schedule(issue, maturity, new_Period(Annual), cal, ...
                     Following, Following, DateGeneration_Backward, 0);
fixedBond = new_FixedRateBond(3, 100.0, sched, [0.05], fixDC, Following, 100.0, issue);
leg = Bond_cashflows(fixedBond);                    // Leg -> list of CashFlow _EObj
refDate = new_Date(1, 1, 2024);
ir = new_InterestRate(0.04, new_Actual365Fixed(), Compounded, Annual);
// InterestRate overload: CashFlows::npv(leg, const InterestRate&, includeFlows, settle, npv)
npvIR = CashFlows_npv(leg, ir, 0, refDate, refDate);
mprintf("npv_ir=%.6f\n", npvIR);                    // 104.996418

// ---------------------------------------------------------------------------
// Item B (method, class-aware): CapFloorTermVolCurve.volatility(Period, strike)
//   the Period overload (vs the Date overload -- both by-value, same arity).
// ---------------------------------------------------------------------------
lengths = list(new_Period(1,Years), new_Period(2,Years), new_Period(3,Years), new_Period(5,Years));
vols    = [0.20 0.22 0.25 0.30];
cftv = new_CapFloorTermVolCurve(0, cal, Following, lengths, vols, dc365);
// Period overload: volatility(Period length, Rate strike, bool extrapolate)
volP = cftv.volatility(new_Period(2,Years), 0.05, %t);
mprintf("vol_period=%.6f\n", volP);                 // 0.220000
// Date overload (the OTHER overload still routes correctly):
d2y = cal.advance(cftv.referenceDate(), new_Period(2,Years));
volD = cftv.volatility(d2y, 0.05, %t);
mprintf("vol_date=%.6f\n", volD);                   // 0.220000

mprintf("RESULT-END\n");
