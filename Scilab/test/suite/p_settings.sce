// Port of QuantLib-SWIG Python/test/test_settings.py (SettingsTest) to the Scilab
// OO binding.
//
// Upstream test_properties: inside a SavedSettings() block, for v in {Date(1,1,2023),
//   Date(2,2,2023)} set settings.evaluationDate=v and assert it reads back == v;
//   then likewise for the boolean properties enforcesTodaysHistoricFixings,
//   includeReferenceDateEvents, includeTodaysCashFlows.
// Upstream test_saved_settings: set evaluationDate=Date(1,1,2023); inside a
//   SavedSettings() block set it to Date(2,2,2023) and assert; on block exit assert
//   it is restored to Date(1,1,2023).
//
// Binding notes:
//  - Settings exposes getEvaluationDate()/setEvaluationDate(Date) (via the real
//    Settings::instance() singleton) -- we port the evaluationDate round-trip
//    faithfully, comparing Dates by serialNumber() (the OO backend does not bind
//    Date relational operators).
//  - SavedSettings (RAII save/restore) is NOT bound in the OO backend. We emulate
//    its observable contract by snapshotting getEvaluationDate() before mutating
//    and restoring it explicitly, and assert the restore -- this reproduces the
//    test_saved_settings end-state check.
//  - The boolean properties enforcesTodaysHistoricFixings / includeReferenceDateEvents
//    / includeTodaysCashFlows are member-variable accessors with NO callable Scilab
//    gateway in the OO backend -- those assertions are skipped (see below).

exec(get_absolute_file_path("p_settings.sce") + "assert.sce", -1);
exec(get_absolute_file_path("p_settings.sce") + "../../out/loader.sce", -1);
suite_reset();

mprintf("RESULT-BEGIN\n");

S = Settings_instance();

// snapshot the real singleton's eval date so this test leaves no global side-effect
saved0 = S.getEvaluationDate();

// --- test_properties: evaluationDate set/get round-trip --------------------------
d1 = new_Date(1, 1, 2023);
d2 = new_Date(2, 2, 2023);
for d = list(d1, d2)
    S.setEvaluationDate(d);
    got = S.getEvaluationDate();
    assert_eq(got.serialNumber(), d.serialNumber(), "evaluationDate round-trip");
end
// upstream: the boolean properties enforcesTodaysHistoricFixings /
// includeReferenceDateEvents / includeTodaysCashFlows are not reachable -- the OO
// backend emits _get/_set accessors but no callable gateway and no OO method, so
// those three property loops are skipped.

// --- test_saved_settings: save/restore around a mutation -------------------------
S.setEvaluationDate(d1);
snap = S.getEvaluationDate();           // emulate entering SavedSettings()
S.setEvaluationDate(d2);
assert_eq(S.getEvaluationDate().serialNumber(), d2.serialNumber(), "inside saved block == d2");
S.setEvaluationDate(snap);              // emulate SavedSettings() restoring on exit
assert_eq(S.getEvaluationDate().serialNumber(), d1.serialNumber(), "restored to d1 on exit");

// restore the original global eval date
S.setEvaluationDate(saved0);

suite_report("settings");
mprintf("RESULT-END\n");
