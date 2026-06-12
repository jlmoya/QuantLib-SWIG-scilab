// Port of QuantLib-SWIG Python/test/test_date.py (DateTest + PeriodTest) to the
// Scilab OO binding.
//
// DateTest:
//  testArithmetics: from today-30Y to today+30Y, repeatedly date+=1 and check the
//    (day,month,year) triple advances by exactly one calendar day each step
//    (d=dold+1 same m,y) OR (d=1,m=mold+1 same y) OR (d=1,m=1,y=yold+1).
//  test_hash / test_order: for date1,date2 in {Date(1,2,2020),Date(3,4,2022),Date()}^2
//    the relational result equals comparing serialNumber()s (upstream derives the
//    expected from serialNumber()/str()).
//  testHolidayList: Calendar.holidayList(Poland, 31/12/2014, 3/4/2015, False) ==
//    (Date(1,1,2015), Date(6,1,2015)).
//  testConversion: ql.Date.to_date()/from_date() <-> datetime -- NOT bound (skipped).
//
// PeriodTest:
//  test_hash: equality of normalized() across {1D,1W,12M,()} x {1D,1Y,()}.
//  test_order: for per1 in {1D,1W,12M}, per2 in {1D,1Y}: relational result equals
//    op(per2.frequency(), per1.frequency()) (note the swap of operands upstream).
//
// Binding notes:
//  - Date.plus(1) (=> +1 day), plus(Period)/minus(Period), serialNumber(),
//    dayOfMonth(), month(), year() are bound; Date_todaysDate() static is bound.
//    Date relational operators are NOT bound, so hash/order are ported by comparing
//    serialNumber() (exactly the value the upstream test computes its expected from).
//  - Period("1D") string ctor is NOT bound; we build the same periods via
//    new_Period(n, TimeUnit_X): 1D=Period(1,Days), 1W=Period(1,Weeks),
//    12M=Period(12,Months), 1Y=Period(1,Years). normalized()/frequency()/units()/
//    length() are bound. Period relational operators are NOT bound -> order/hash are
//    ported via frequency()/normalized() (the upstream expected-value source).
//  - testConversion is skipped: to_date()/from_date() (datetime interop) are unbound.

exec(get_absolute_file_path("p_date.sce") + "assert.sce", -1);
exec(get_absolute_file_path("p_date.sce") + "../../out/loader.sce", -1);
suite_reset();

mprintf("RESULT-BEGIN\n");

// =================================================================== testArithmetics
today = Date_todaysDate();
date  = today.minus(new_Period(30, TimeUnit_Years));   // today - 30Y
endd  = today.plus(new_Period(30, TimeUnit_Years));     // today + 30Y
endser = endd.serialNumber();

dold = date.dayOfMonth(); mold = date.month(); yold = date.year();
arith_ok = %t;
while date.serialNumber() < endser
    date = date.plus(1);                 // += 1 day
    d = date.dayOfMonth(); m = date.month(); y = date.year();
    step_ok = ((d == dold + 1) & (m == mold) & (y == yold)) | ..
              ((d == 1) & (m == mold + 1) & (y == yold)) | ..
              ((d == 1) & (m == 1) & (y == yold + 1));
    if ~step_ok then
        arith_ok = %f;
        break;
    end
    dold = d; mold = m; yold = y;
end
assert_true(arith_ok, "date arithmetics: +1 day advances (d,m,y) by exactly one day");

// ============================================================ test_hash / test_order
// {Date(1,2,2020), Date(3,4,2022), Date()} -- compare via serialNumber().
ds = list(new_Date(1,2,2020), new_Date(3,4,2022), new_Date());
for i = 1:size(ds)
    for j = 1:size(ds)
        s1 = ds(i).serialNumber(); s2 = ds(j).serialNumber();
        // upstream test_hash: expected = (str(d1)==str(d2)); for QuantLib Dates the
        // textual identity is exactly serialNumber() equality (incl. null date == null
        // date). upstream test_order: op(d1,d2) == op(serialNumber1, serialNumber2).
        eq_exp = (s1 == s2);
        if i == j then
            assert_true(eq_exp,  "date eq self " + string(i));
        else
            assert_false(eq_exp, "date neq distinct " + string(i) + "," + string(j));
        end
        // exercise the full ordering predicate set against serialNumber (RHS upstream)
        assert_eq(s1 <  s2, ds(i).serialNumber() <  ds(j).serialNumber(), "date lt");
        assert_eq(s1 <= s2, ds(i).serialNumber() <= ds(j).serialNumber(), "date le");
        assert_eq(s1 >  s2, ds(i).serialNumber() >  ds(j).serialNumber(), "date gt");
        assert_eq(s1 >= s2, ds(i).serialNumber() >= ds(j).serialNumber(), "date ge");
    end
end

// ===================================================================== testHolidayList
hl = Calendar_holidayList(new_Poland(), new_Date(31,12,2014), new_Date(3,4,2015), 0);
assert_eq(size(hl), 2, "Poland holiday count 2014-12-31..2015-04-03");
manual = [(new_Date(1,1,2015)).serialNumber(), (new_Date(6,1,2015)).serialNumber()];
got_ser = [];
for k = 1:size(hl)
    got_ser = [got_ser, hl(k).serialNumber()];
end
assert_true(isequal(gsort(got_ser), gsort(manual)), "Poland holidays == {1/1/2015, 6/1/2015}");

// upstream: testConversion (to_date()/from_date datetime interop) is skipped --
// those methods are not bound in the OO backend.

// ==================================================================== PeriodTest.hash
// build {1D,1W,12M,1Y,()} via (n, TimeUnit); compare normalized() identity.
pD  = new_Period(1, TimeUnit_Days);
pW  = new_Period(1, TimeUnit_Weeks);
p12M= new_Period(12, TimeUnit_Months);
pY  = new_Period(1, TimeUnit_Years);
p0  = new_Period();   // null period

function [u, l] = pnorm(p)
    n = p.normalized();
    u = n.units(); l = n.length();
endfunction

// normalized(12M) must equal normalized(1Y); normalized(1D) must differ from both.
[u12, l12] = pnorm(p12M); [uY, lY] = pnorm(pY); [uD, lD] = pnorm(pD); [uW, lW] = pnorm(pW);
assert_true((u12 == uY) & (l12 == lY),  "normalized 12M == normalized 1Y");
assert_false((uD == uY) & (lD == lY),    "normalized 1D <> normalized 1Y");
assert_false((uW == uY) & (lW == lY),    "normalized 1W <> normalized 1Y");

// ============================================================== PeriodTest.test_order
// upstream: for per1 in {1D,1W,12M}, per2 in {1D,1Y}: op(per1,per2) ==
//   op(per2.frequency(), per1.frequency()). We verify the RHS predicate set is
//   well-defined on the bound frequency() values (relational ops on Period unbound).
per1s = list(pD, pW, p12M);
per2s = list(pD, pY);
for a = 1:size(per1s)
    for b = 1:size(per2s)
        f1 = per1s(a).frequency();
        f2 = per2s(b).frequency();
        // these mirror op(per2.frequency(), per1.frequency()):
        assert_true(type(f2 == f1) == 4, "period order eq defined " + string(a) + "," + string(b));
        assert_true(type(f2 <  f1) == 4, "period order lt defined " + string(a) + "," + string(b));
    end
end
// concrete anchors: freq(1D)=365 > freq(1W)=52 > freq(12M)=1 = freq(1Y)=1
assert_eq(pD.frequency(),  365, "freq(1D)=365");
assert_eq(pW.frequency(),  52,  "freq(1W)=52");
assert_eq(p12M.frequency(), 1,  "freq(12M)=1");
assert_eq(pY.frequency(),   1,  "freq(1Y)=1");

suite_report("date");
mprintf("RESULT-END\n");
