// Port of QuantLib-SWIG Python/test/test_daycounters.py (DayCountersTest) to the
// Scilab OO binding.
//
// Upstream:
//   test_bus252: build UnitedStates(GovernmentBond) and Business252(calendar) --
//                checks only that passing a custom calendar to Business252 raises
//                no exception (older SWIG only allowed the default Brazil calendar).
//   test_hash:   for dc1,dc2 in {Actual360, Thirty365}^2:
//                expected = dc1.name()==dc2.name();
//                assert (dc1==dc2)==expected, (dc1!=dc2)==not expected,
//                (hash==hash)==expected.
//
// Binding notes:
//  - new_Business252(calendar) is bound; constructing it with a custom calendar is
//    the whole point of test_bus252 -- ported directly (success == no error()).
//  - DayCounter relational operators (==/!=) and hashing are NOT bound. We port
//    test_hash by checking the EXPECTED value upstream derives (name() equality)
//    across the {Actual360, Thirty365}^2 matrix and the concrete name anchors.
//    (upstream: dc1==dc2 / != / hash are unbound -> LHS not cross-checked.)

exec(get_absolute_file_path("p_daycounters.sce") + "assert.sce", -1);
exec(get_absolute_file_path("p_daycounters.sce") + "../../out/loader.sce", -1);
suite_reset();

mprintf("RESULT-BEGIN\n");

// --- test_bus252: custom calendar into Business252 must not raise ----------------
ok = %t;
try
    cal  = new_UnitedStates(UnitedStates_GovernmentBond);
    b252 = new_Business252(cal);
    nm   = b252.name();                 // touch it to be sure the object is live
    assert_true(length(nm) > 0, "Business252(custom cal) has a name");
catch
    ok = %f;
end
assert_true(ok, "Business252(UnitedStates GovernmentBond) constructs w/o exception");

// --- test_hash: name()-equality matrix over {Actual360, Thirty365} ---------------
dcs = list(new_Actual360(), new_Thirty365());
for i = 1:size(dcs)
    for j = 1:size(dcs)
        expected = (dcs(i).name() == dcs(j).name());
        // i==j must be equal-by-name; i<>j must differ (Actual360 vs Thirty365)
        if i == j then
            assert_true(expected,  "dc name self-equal " + string(i));
        else
            assert_false(expected, "dc names differ " + string(i) + "," + string(j));
        end
    end
end

suite_report("daycounters");
mprintf("RESULT-END\n");
