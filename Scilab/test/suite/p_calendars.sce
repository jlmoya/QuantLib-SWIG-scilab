// Port of QuantLib-SWIG Python/test/test_calendars.py (JointCalendarTest +
// BespokeCalendarTest) to the Scilab OO binding.
//
// Upstream JointCalendarTest.test_joint_calendar_holidays:
//   joint = JointCalendar([Sweden,Denmark,Finland,Norway,Iceland]);
//   over 2023-01-01..2023-12-31, set(joint.holidayList(...)) ==
//   set(union of each base calendar's holidayList(...)).
//
// Upstream BespokeCalendarTest:
//   test_hash: equality matrix over {Bespoke("one"),Bespoke("two"),empty} using
//     empty()-equality if either empty else name()-equality (== / != / hash).
//   test_reset_added_holidays: bespoke not-holiday -> addHoliday -> holiday ->
//     resetAddedAndRemovedHolidays -> not-holiday.
//
// Binding notes:
//  - new_JointCalendar(list(cals...)) is bound (vector<Calendar> ctor) and
//    holidayList is the static Calendar_holidayList(cal, start, end[, inclWeekends]),
//    returning a Scilab list of Date objects. The set-equality assertion is ported
//    faithfully by comparing the SET of holiday serialNumber()s.
//  - new_BespokeCalendar(name), addHoliday, isHoliday, resetAddedAndRemovedHolidays,
//    name(), empty() are all bound -> test_reset_added_holidays ports directly, and
//    the hash matrix is ported via the name()/empty() equality upstream encodes.
//  - CalendarVector and Calendar relational operators / hashing are NOT bound; the
//    empty-calendar slots of the upstream hash matrix and the LHS (cal1==cal2)
//    cross-check are skipped accordingly (see below).

exec(get_absolute_file_path("p_calendars.sce") + "assert.sce", -1);
exec(get_absolute_file_path("p_calendars.sce") + "../../out/loader.sce", -1);
suite_reset();

mprintf("RESULT-BEGIN\n");

// helper: collect the set of holiday serial numbers for a calendar over a range
function ser = holiday_serials(cal, d0, d1)
    hl = Calendar_holidayList(cal, d0, d1);
    ser = [];
    for k = 1:size(hl)
        h = hl(k);
        ser = [ser, h.serialNumber()];
    end
endfunction

// --- JointCalendar holidays == union of base holidays ---------------------------
start_d = new_Date(1, Month_January, 2023);
end_d   = new_Date(31, Month_December, 2023);

joint = new_JointCalendar(list(new_Sweden(), new_Denmark(), new_Finland(), ..
                               new_Norway(), new_Iceland()));
joint_ser = unique(holiday_serials(joint, start_d, end_d));

base_cals = list(new_Sweden(), new_Denmark(), new_Finland(), new_Norway(), new_Iceland());
base_ser = [];
for c = 1:size(base_cals)
    base_ser = [base_ser, holiday_serials(base_cals(c), start_d, end_d)];
end
base_ser = unique(base_ser);

// set equality: same cardinality and same elements
assert_eq(size(joint_ser, "*"), size(base_ser, "*"), "joint vs base-union holiday count");
assert_true(isequal(gsort(joint_ser), gsort(base_ser)), "joint holiday set == base-union set");
assert_true(size(joint_ser, "*") > 0, "joint has holidays (sanity)");

// --- BespokeCalendar test_reset_added_holidays ----------------------------------
bcal = new_BespokeCalendar("bespoke thing");
test_date = new_Date(1, Month_January, 2024);
assert_false(bcal.isHoliday(test_date), "bespoke: date not initially a holiday");
bcal.addHoliday(test_date);
assert_true(bcal.isHoliday(test_date),  "bespoke: date is a holiday after addHoliday");
bcal.resetAddedAndRemovedHolidays();
assert_false(bcal.isHoliday(test_date), "bespoke: not a holiday after reset");

// --- BespokeCalendar test_hash (name()/empty() equality semantics) --------------
// upstream uses {Bespoke("one"), Bespoke("two"), emptyCalendar}; CalendarVector and
// the empty-Calendar default ctor are not bound here, so we exercise the two named
// bespoke calendars (the non-empty branch: equality == name() equality).
b_one  = new_BespokeCalendar("one");
b_oneB = new_BespokeCalendar("one");
b_two  = new_BespokeCalendar("two");
assert_eq(b_one.name(), b_oneB.name(), "bespoke one name self-equal");
assert_false(b_one.name() == b_two.name(), "bespoke one vs two names differ");
// upstream: empty-calendar slots + Calendar ==/!=/hash operators are not bound -> skipped.

suite_report("calendars");
mprintf("RESULT-END\n");
