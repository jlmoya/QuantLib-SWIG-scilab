// Port of QuantLib-SWIG Python/test/test_iborindex.py (IborIndexTest) to the Scilab
// OO binding.  Upstream exercises the Index fixing-history API on a Euribor3M:
//   setUp: clearFixings(); addFixing(17-Jul-2018,-0.3);
//          addFixings([12,13-Jul-2018],[-0.3,-0.3])   (values fake, real ones copyrighted)
//   testAddFixingFail: addFixing / addFixings that OVERWRITE an existing level with a
//                      DIFFERENT value must raise RuntimeError.
//   testAddFixing:     the same overwrite with force_overwrite=True must SUCCEED, and a
//                      clearFixings()+re-add at the original levels must succeed.
//   testTimeSeries:    timeSeries().dates()/.values() round-trip the added fixings.
//
// Binding mapping:
//   - addFixing(date, value[, forceOverwrite]) is bound as an OO method (n==2 and n==3).
//   - addFixings([dates],[values][, forceOverwrite]) is NOT an OO method; it is the free
//     gateway Index_addFixings(self, list(dates...), [values][, force]) (vector form).
//   - A duplicate-with-different-value fixing raises a QuantLib error which the gateway
//     surfaces via Scierror -> catchable in Scilab with execstr(...,"errcatch") (ierr<>0).
//
// Skip:
//   - testTimeSeries is SKIPPED.  BINDING DEFECT (precise): Index::timeSeries is registered
//     but its body unconditionally throws "oo: Index::timeSeries uses an unsupported type
//     (not yet bound)" (the RealTimeSeries return type's dates()/values() accessors are not
//     wired through the OO layer), so the fixing time-series cannot be read back.

exec(get_absolute_file_path("p_iborindex.sce") + "assert.sce", -1);
exec(get_absolute_file_path("p_iborindex.sce") + "../../out/loader.sce", -1);
suite_reset();

mprintf("RESULT-BEGIN\n");

idx = new_Euribor3M();

d17 = new_Date(17, 7, 2018);
d12 = new_Date(12, 7, 2018);
d13 = new_Date(13, 7, 2018);

// --- setUp: clear + add the (fake) baseline fixings ------------------------------
idx.clearFixings();
idx.addFixing(d17, -0.3);
Index_addFixings(idx, list(d12, d13), [-0.3, -0.3]);

// --- testAddFixingFail: overwriting an existing level with a DIFFERENT value errors
ierr1 = execstr("idx.addFixing(d17, -0.4)", "errcatch");
assert_true(ierr1 <> 0, "addFixing overwrite (different value) must raise");

ierr2 = execstr("Index_addFixings(idx, list(d12, d13), [-0.4, -0.4])", "errcatch");
assert_true(ierr2 <> 0, "addFixings overwrite (different values) must raise");

// --- testAddFixing: the same overwrite with force_overwrite=1 must SUCCEED ---------
// (true is passed as 1; the OO gateway reads the flag as a double scalar, like eom/boolean
//  ctor args elsewhere in the binding.)
ierr3 = execstr("idx.addFixing(d17, -0.4, 1)", "errcatch");
assert_eq(ierr3, 0, "forced addFixing overwrite must succeed");

ierr4 = execstr("Index_addFixings(idx, list(d12, d13), [-0.4, -0.4], 1)", "errcatch");
assert_eq(ierr4, 0, "forced addFixings overwrite must succeed");

// clearFixings + re-add at the original levels must succeed (no residual conflict).
idx.clearFixings();
ierr5 = execstr("idx.addFixing(d17, -0.3)", "errcatch");
assert_eq(ierr5, 0, "re-add after clearFixings must succeed (single)");
ierr6 = execstr("Index_addFixings(idx, list(d12, d13), [-0.3, -0.3])", "errcatch");
assert_eq(ierr6, 0, "re-add after clearFixings must succeed (vector)");

// upstream: testTimeSeries (timeSeries().dates()/.values()) is SKIPPED -- the OO
// Index::timeSeries body throws "uses an unsupported type (not yet bound)", so the
// added fixings cannot be read back as a time series.

suite_report("iborindex");
mprintf("RESULT-END\n");
