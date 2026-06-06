// Task 11: bootstrap a PiecewiseFlatForward yield curve from deposit rate helpers
// from Scilab 2026, against the loaded QuantLib slice.  Mirrors the deposit leg of
// Python/test/test_termstructures.py setUp() (deposits only; swaps omitted because the
// swap spine needs MakeSchedule / SwapRateHelper which are out of the 2a scope), with a
// FIXED evaluation date for reproducibility.
//
// Scenario:
//   eval date     = 2023-06-15 ; settlementDays = 2 -> settlement = TARGET.advance(today,2,Days)
//   dayCounter    = Actual360 ; calendar = TARGET ; convention = ModifiedFollowing ; eom = false
//   deposits      = [(1M,4.581%),(2M,4.573%),(3M,4.557%),(6M,4.496%),(9M,4.490%)]
//   curve         = PiecewiseFlatForward(settlement, deposits, dayCounter)
//
// Golden (Homebrew QuantLib 1.42.0, deposit-only bootstrap; queried at settlement+90
// and settlement+180 days, continuous/annual zero rates):
//   disc3m = 0.988734   disc6m = 0.978011
//   zero3m = 0.045318   zero6m = 0.044468

exec(get_absolute_file_path("t_curve.sce") + "../out/loader.sce", -1);
mprintf("RESULT-BEGIN\n");

// Enum values now come from the generated loader constants (no hard-coded ints):
// TimeUnit Days=0, Months=2 ; BusinessDayConvention ModifiedFollowing=1 ;
// Compounding Continuous=2 ; Frequency Annual=1.
Days = TimeUnit_Days; Months = TimeUnit_Months;
ModifiedFollowing = BusinessDayConvention_ModifiedFollowing;
Continuous = Compounding_Continuous; Annual = Frequency_Annual;
settlementDays = 2;

today = new_Date(15, 6, 2023);
Settings_instance().setEvaluationDate(today);     // pin the global evaluation date

dc  = new_Actual360();
cal = new_TARGET();
settlement = cal.advance(today, settlementDays, Days);

// deposit rate helpers: DepositRateHelper(QuoteHandle(rate), Period(n,unit),
//   fixingDays, calendar, convention, endOfMonth, dayCounter)
function h = dep(rate, n)
    h = new_DepositRateHelper(new_QuoteHandle(new_SimpleQuote(rate/100)), ...
                              new_Period(n, Months), settlementDays, cal, ...
                              ModifiedFollowing, 0, dc);
endfunction

h1 = dep(4.581, 1);
h2 = dep(4.573, 2);
h3 = dep(4.557, 3);
h4 = dep(4.496, 6);
h5 = dep(4.490, 9);
helpers = list(h1, h2, h3, h4, h5);

curve = new_PiecewiseFlatForward(settlement, helpers, dc);   // ctor vector-of-objects

// query dates as raw serial offsets (Date operator+ is not exposed by the OO backend);
// use the Date-arg discount/zeroRate overloads.
s0  = settlement.serialNumber();
d3m = new_Date(s0 + 90);
d6m = new_Date(s0 + 180);

mprintf("disc3m=%.6f\n", curve.discount(d3m));
mprintf("disc6m=%.6f\n", curve.discount(d6m));
mprintf("zero3m=%.6f\n", curve.zeroRate(d3m, dc, Continuous, Annual).rate());
mprintf("zero6m=%.6f\n", curve.zeroRate(d6m, dc, Continuous, Annual).rate());
mprintf("RESULT-END\n");
