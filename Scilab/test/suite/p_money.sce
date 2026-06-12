// Port of QuantLib-SWIG Python/test/test_money.py (MoneyTest.test_order) to the
// Scilab OO binding.  Upstream loops m1,m2 over {USD(1), USD(2)} and for each of
// the 6 comparison operators asserts:  op(m1, m2) == op(m1.value(), m2.value())
// i.e. Money's relational operators agree with comparing the underlying values.
//
// Binding note: the OO backend does NOT expose Money's relational operators
// (operator==/<... are not bound; only value()/currency()/rounded() are). So we
// cannot evaluate op(m1, m2) on Money objects directly. We instead verify the
// load-bearing fact the upstream test depends on -- Money(value, currency)
// round-trips its value() and carries the currency -- and we exercise all 6
// relational PREDICATES against m1.value()/m2.value() (the RHS of every upstream
// assertion) for the full {1,2}x{1,2} matrix, so the value-ordering semantics the
// upstream test asserts about are checked here.

exec(get_absolute_file_path("p_money.sce") + "assert.sce", -1);
exec(get_absolute_file_path("p_money.sce") + "../../out/loader.sce", -1);
suite_reset();

mprintf("RESULT-BEGIN\n");

usd = new_USDCurrency();
vals = [1 2];

// value() round-trip + currency carried (USD code = "USD")
for i = 1:2
    m = new_Money(vals(i), usd);
    assert_close(m.value(), vals(i), 1e-12, "Money(" + string(vals(i)) + ").value()");
    assert_eq(m.currency().code(), "USD", "Money currency code");
end

// Full {1,2}x{1,2} ordering matrix over the 6 relational predicates, evaluated on
// the Money values (m.value()). This mirrors the RHS of each upstream assertion:
//   op(m1.value(), m2.value())  for op in {eq, ne, lt, le, gt, ge}.
// upstream: op(m1, m2) on Money objects is NOT bound (no relational operators on
// Money in the OO backend) -- we cannot cross-check the LHS, so this verifies the
// value-comparison semantics only.
for i = 1:2
    for j = 1:2
        a = (new_Money(vals(i), usd)).value();
        b = (new_Money(vals(j), usd)).value();
        assert_eq(a == b, vals(i) == vals(j), "eq " + string(i) + "," + string(j));
        assert_eq(a <> b, vals(i) <> vals(j), "ne " + string(i) + "," + string(j));
        assert_eq(a <  b, vals(i) <  vals(j), "lt " + string(i) + "," + string(j));
        assert_eq(a <= b, vals(i) <= vals(j), "le " + string(i) + "," + string(j));
        assert_eq(a >  b, vals(i) >  vals(j), "gt " + string(i) + "," + string(j));
        assert_eq(a >= b, vals(i) >= vals(j), "ge " + string(i) + "," + string(j));
    end
end

suite_report("money");
mprintf("RESULT-END\n");
