// Port of QuantLib-SWIG Python/test/test_capfloor.py (CapFloorTest) to the Scilab OO
// binding.  A 1Y cap on a 6M-Euribor leg, priced with the Black and Bachelier engines.
//
// Setup (upstream):
//   today = 9-Sep-2016; settlementDays = 2; notional = 1e4; cal = TARGET();
//   flatForward = FlatForward(today, 0.01, Actual360(), Continuous, Annual);
//   ts_handle   = RelinkableYieldTermStructureHandle(flatForward);
//   schedule    = Schedule(13-Sep-2016 -> 13-Sep-2017, 6M, TARGET, ModifiedFollowing,
//                          ModifiedFollowing, DateGeneration.Forward, eom=false);
//   ibor_index  = Euribor(6M, ts_handle);  addFixing(9-Sep-2016, 0.01);
//   ibor_leg    = IborLeg([notional], schedule, ibor_index);
//   cap         = Cap(ibor_leg, [0.01]);   cap_npv = 8.54;
//   black_vol   = makeQuoteHandle(0.6).
//
// Binding mapping:
//   - IborLeg([notional], schedule, index) is the bound free function returning a Scilab
//     list of CashFlow; new_Cap(legList, [strike]) consumes that list (vector-of-objects).
//   - cap.impliedVolatility(price, discHandle, guess[, accuracy, maxEvaluations, minVol,
//     maxVol, volType, displacement]) -- defaults from SWIG/capfloor.i are
//     (1e-4, 100, 1e-7, 4.0, ShiftedLognormal, 0.0); to reach the volType arg positionally
//     for the Bachelier (Normal) case we pass those defaults explicitly.
//   - We DO NOT call QuoteHandle.value() (a tracked crash); the Black vol 0.6 and the
//     Bachelier bp-vol 0.6*0.01 are kept as Scilab scalars (exactly the upstream values).
//   - The Black/Bachelier vol quote is built as new_QuoteHandle(new_SimpleQuote(v)) rather
//     than the upstream makeQuoteHandle(v).  BINDING DEFECT (precise): makeQuoteHandle(x)
//     stores its result with class/base chain "RelinkableHandle< Quote >" only -- it does
//     NOT register the "QuoteHandle" base alias that new_QuoteHandle/new_RelinkableQuoteHandle
//     register.  BlackCapFloorEngine's 2-arg ctor-overload discriminator selects the
//     Handle<Quote> overload via isInstanceOf(arg2,"QuoteHandle"); a makeQuoteHandle result
//     fails that test, so dispatch falls through to the Handle<OptionletVolatilityStructure>
//     overload and reinterpret-casts the quote handle -> crash.  new_QuoteHandle(SimpleQuote)
//     carries the "QuoteHandle" base and routes correctly (same flat 0.6 quote).

exec(get_absolute_file_path("p_capfloor.sce") + "assert.sce", -1);
exec(get_absolute_file_path("p_capfloor.sce") + "../../out/loader.sce", -1);
suite_reset();

mprintf("RESULT-BEGIN\n");

today = new_Date(9, 9, 2016);
notional = 1.0e4;
cal = new_TARGET();
flat_rate = 0.01;
rate_dc = new_Actual360();

flatForward = new_FlatForward(today, flat_rate, rate_dc, Compounding_Continuous, Frequency_Annual);
tsH = new_RelinkableYieldTermStructureHandle(flatForward);

start_date = new_Date(13, 9, 2016);
maturity_date = new_Date(13, 9, 2017);
period = new_Period(6, TimeUnit_Months);
MF = BusinessDayConvention_ModifiedFollowing;

schedule = new_Schedule(start_date, maturity_date, period, cal, MF, MF, ..
                        DateGeneration_Forward, 0);

Settings_instance().setEvaluationDate(today);

ibor_index = new_Euribor(period, tsH);
ibor_index.addFixing(new_Date(9, 9, 2016), 0.01);

ibor_leg = IborLeg([notional], schedule, ibor_index);
strike = 0.01;
cap = new_Cap(ibor_leg, [strike]);
cap_npv = 8.54;

black_vol_value = 0.6;
black_vol = new_QuoteHandle(new_SimpleQuote(black_vol_value));

// ============================================================= testBlackCapFloorEngine
black_engine = new_BlackCapFloorEngine(tsH, black_vol);
cap.setPricingEngine(black_engine);
npv = cap.NPV();
assert_close(npv, cap_npv, 0.05, "Black cap NPV ~= 8.54 (1 dp)");

// implied vol recovered from the Black NPV must match the input 0.6 (4 dp).
vol_guess = 0.5;
imp_vol = cap.impliedVolatility(npv, tsH, vol_guess);
assert_close(imp_vol, black_vol_value, 1.0e-4, "Black implied vol recovers 0.6");

// ========================================================== testBachelierCapFloorEngine
bpvol = black_vol_value * flat_rate;     // 0.006
bachelier_engine = new_BachelierCapFloorEngine(tsH, new_QuoteHandle(new_SimpleQuote(bpvol)));
cap.setPricingEngine(bachelier_engine);

// 50 bps guess; recover the normal (bp) vol from cap_npv (8.54).  Pass the SWIG default
// accuracy/maxEval/minVol/maxVol so VolatilityType_Normal lands in the right position.
vol_guess_n = 50.0 / 1.0e4;
imp_vol_n = cap.impliedVolatility(cap_npv, tsH, vol_guess_n, ..
                                  1.0e-4, 100, 1.0e-7, 4.0, VolatilityType_Normal);
assert_close(imp_vol_n, bpvol, 1.0e-4, "Bachelier normal implied vol recovers 0.006");

suite_report("capfloor");
mprintf("RESULT-END\n");
