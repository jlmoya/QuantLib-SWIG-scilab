// Phase-2b-2: price caps/swaptions on VOLATILITY SURFACES via the vol-structure Handle
// engine overloads -- BlackCapFloorEngine(discountHandle, Handle<OptionletVolatilityStructure>)
// and BlackSwaptionEngine(discountHandle, Handle<SwaptionVolatilityStructure>).
//
// These overloads previously CRASHED at pricing time: the engine ctor has a same-arity
// Handle<Quote> overload, and the OO backend's kind-only ctor-overload discriminator
// (both Handles arrive as Object slots) unconditionally picked the Quote overload --
// reinterpret-casting the vol-structure Handle as a Handle<Quote>, so the engine later
// dispatched a pointee virtual (volatilityImpl) through a garbage pointer -> SIGSEGV.
// The backend now discriminates object ctor args BY CLASS (isInstanceOf), routing the
// vol-structure Handle to the correct overload.  Every value is cross-checked against a
// native QuantLib C++ run (test/golden_volengine.cpp); see expected/t_volengine.out.
//
// Common market: eval date 2021-06-01 (TARGET-adjusted), Act/365 Fixed, disc = flat 2%.

exec(get_absolute_file_path("t_volengine.sce") + "../out/loader.sce", -1);
mprintf("RESULT-BEGIN\n");

cal   = new_TARGET();
dc365 = new_Actual365Fixed();
MF    = BusinessDayConvention_ModifiedFollowing;
FOLL  = BusinessDayConvention_Following;
today = cal.adjust(new_Date(1, 6, 2021));
Settings_instance().setEvaluationDate(today);

ff  = new_FlatForward(2, cal, 0.02, dc365);
h   = new_YieldTermStructureHandle(ff);
idx = new_Euribor6M(h);

// --- Cap: 5Y @ 1%, BlackCapFloorEngine on a ConstantOptionletVolatility SURFACE -----
//     (flat 20% caplet vol) wrapped in Handle<OptionletVolatilityStructure>.
cov   = new_ConstantOptionletVolatility(today, cal, FOLL, 0.20, dc365);
hcov  = new_OptionletVolatilityStructureHandle(cov);
cfeng = new_BlackCapFloorEngine(h, hcov);
mkc   = new_MakeCapFloor(CapFloor_Cap, new_Period(5, TimeUnit_Years), idx, 0.01, new_Period(0, TimeUnit_Days));
mkc.withPricingEngine(cfeng);
cap   = mkc.makeCapFloor();
mprintf("cap_npv_volsurface=%.6f\n", cap.NPV());

// --- Swaption: 1Y into 5Y payer swap @ 2.5%, BlackSwaptionEngine on a
//     ConstantSwaptionVolatility SURFACE (flat 20% vol) wrapped in
//     Handle<SwaptionVolatilityStructure>. ---
start = new_Date(3, 6, 2022);
ed_   = new_Date(3, 6, 2027);
fixS  = new_Schedule(start, ed_, new_Period(1, TimeUnit_Years), cal, MF, MF, DateGeneration_Backward, 0);
fltS  = new_Schedule(start, ed_, new_Period(6, TimeUnit_Months), cal, MF, MF, DateGeneration_Backward, 0);
sw    = new_VanillaSwap(Swap_Payer, 1.0e6, fixS, 0.025, new_Thirty360(Thirty360_BondBasis), ...
                        fltS, idx, 0.0, new_Actual360());
exer  = new_EuropeanExercise(cal.adjust(new_Date(1, 6, 2022)));
swo   = new_Swaption(sw, exer, Settlement_Physical, Settlement_PhysicalOTC);
csv   = new_ConstantSwaptionVolatility(today, cal, FOLL, 0.20, dc365);
hcsv  = new_SwaptionVolatilityStructureHandle(csv);
swo.setPricingEngine(new_BlackSwaptionEngine(h, hcsv));
mprintf("swaption_npv_volsurface=%.6f\n", swo.NPV());

mprintf("RESULT-END\n");
