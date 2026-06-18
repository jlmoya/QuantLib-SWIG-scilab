// Port of QuantLib-SWIG Python/test/test_equityindex.py (EquityIndexTest) to the
// Scilab OO binding.
//
// Setup (upstream):
//   CAL = TARGET(); DCT = Actual365Fixed(); VALUATION_DATE = CAL.adjust(Date(31,Jan,2023))
//   flat_rate(rate) = FlatForward(2, CAL, makeQuoteHandle(rate), DCT)
//   interest = YieldTermStructureHandle(flat_rate(0.03)); dividend = flat_rate(0.01)
//   spot = makeQuoteHandle(8690.0)
//   equity_idx = EquityIndex("eq_idx", CAL, Currency(), interest, dividend, spot)
//
// Upstream tests:
//   test_equity_index_inspectors:  name() == "eq_idx";  fixingCalendar() == CAL.
//   test_equity_index_projections: fixing(VALUATION_DATE) ~= 8690.0  (delta 1e-2);
//                                  fixing(Date(20,May,2030)) ~= 10055.76 (delta 1e-2).
//
// Binding notes:
//   - The 2 INSPECTOR assertions (name(), fixingCalendar()) port directly. fixingCalendar()
//     returns a Calendar object and the OO backend has no value-equality on external objects,
//     so (as in p_calendars) we compare Calendar.name() ("TARGET") -- the identity the
//     upstream == asserts.
//   - The 2 PROJECTION assertions now port in full: the spot-bearing 6-arg
//     EquityIndex(name, calendar, currency, interest, dividend, spot) ctor is generated
//     (bug #3 fixed -- sci_new_EquityIndex now emits Rhs==6).  flat_rate uses the upstream
//     FlatForward(2, cal, makeQuoteHandle(r), dc) Handle<Quote> form (an object arg routes to
//     the Handle overload, not the scalar Rate overload; bug #4b).
//   - ql.IndexManager.instance().clearHistories() (upstream setUp) is not bound (the
//     IndexManager singleton accessor is not exported); not needed -- the index is freshly
//     constructed, so it carries no stale fixings, and the projections use no past fixing.

exec(get_absolute_file_path("p_equityindex.sce") + "assert.sce", -1);
exec(get_absolute_file_path("p_equityindex.sce") + "../../out/loader.sce", -1);
suite_reset();

mprintf("RESULT-BEGIN\n");

cal = new_TARGET();
dct = new_Actual365Fixed();
valuation_date = cal.adjust(new_Date(31, Month_January, 2023));
Settings_instance().setEvaluationDate(valuation_date);

// flat_rate(r) = FlatForward(2, cal, makeQuoteHandle(r), dc) -- upstream Handle<Quote> form.
interest_handle = new_YieldTermStructureHandle(new_FlatForward(2, cal, makeQuoteHandle(0.03), dct));
dividend_handle = new_YieldTermStructureHandle(new_FlatForward(2, cal, makeQuoteHandle(0.01), dct));
spot_handle = makeQuoteHandle(8690.0);

// 6-arg EquityIndex(name, cal, ccy, interest, dividend, spot) -- the full upstream ctor.
eq_idx = new_EquityIndex("eq_idx", cal, new_Currency(), interest_handle, dividend_handle, spot_handle);

// --- test_equity_index_inspectors ------------------------------------------------
assert_eq(eq_idx.name(), "eq_idx", "EquityIndex.name() == ""eq_idx""");
// fixingCalendar() == CAL, compared by calendar name (no object value-equality).
assert_eq(eq_idx.fixingCalendar().name(), cal.name(), "EquityIndex.fixingCalendar() == TARGET");

// --- test_equity_index_projections (delta 1e-2, upstream) ------------------------
assert_close(eq_idx.fixing(valuation_date), 8690.0, 1.0e-2, "EquityIndex.fixing(VALUATION_DATE) ~= 8690.0");
assert_close(eq_idx.fixing(new_Date(20, Month_May, 2030)), 10055.76, 1.0e-2, ..
             "EquityIndex.fixing(20-May-2030) ~= 10055.76");

suite_report("equityindex");
mprintf("RESULT-END\n");
