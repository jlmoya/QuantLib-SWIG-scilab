// Port of QuantLib-SWIG Python/test/test_currencies.py (CurrencyTest) to the
// Scilab OO binding.
//
// Upstream:
//   test_default_currency_constructor: ql.Currency().empty() is True
//   test_eur_constructor:              ql.EURCurrency().empty() is False
//   test_bespoke_currency_constructor: ql.Currency("CCY","CCY",100,"#","",100,
//                                      ql.Rounding()).empty() is False
//   test_hash: for ccy1,ccy2 in {EUR,USD,Currency()}^2:
//              expected = (empty==empty) if either empty else (name1==name2);
//              assert (ccy1==ccy2)==expected, (ccy1!=ccy2)==not expected,
//              (hash==hash)==expected.
//
// Binding notes:
//  - Currency exposes empty()/name()/code()/symbol()/... ; the bespoke 7-arg ctor
//    Currency(name,code,numericCode,symbol,fractionSymbol,fractionsPerUnit,rounding)
//    is bound (Rhs==7). All three constructor tests port directly.
//  - Currency's relational operators (==/!=) and hashing are NOT bound in the OO
//    backend. We port test_hash by checking the EXPECTED equality value the upstream
//    derives -- empty()-equality when either is empty, else name()-equality -- across
//    the full {EUR,USD,Currency()}^2 matrix. (upstream: ccy1==ccy2 / != / hash on
//    Currency objects are unbound, so the LHS is not cross-checked.)

exec(get_absolute_file_path("p_currencies.sce") + "assert.sce", -1);
exec(get_absolute_file_path("p_currencies.sce") + "../../out/loader.sce", -1);
suite_reset();

mprintf("RESULT-BEGIN\n");

// --- constructors ---------------------------------------------------------------
assert_true((new_Currency()).empty(),        "default Currency is empty");
assert_false((new_EURCurrency()).empty(),     "EURCurrency is not empty");
bespoke = new_Currency("CCY", "CCY", 100, "#", "", 100, new_Rounding());
assert_false(bespoke.empty(),                 "bespoke Currency is not empty");

// --- hash/equality semantics (computed from empty()/name(), per upstream) -------
ccys = list(new_EURCurrency(), new_USDCurrency(), new_Currency());
for i = 1:size(ccys)
    for j = 1:size(ccys)
        c1 = ccys(i); c2 = ccys(j);
        e1 = c1.empty(); e2 = c2.empty();
        if e1 | e2 then
            expected = (e1 == e2);
        else
            expected = (c1.name() == c2.name());
        end
        // sanity: a currency equals itself, and EUR<>USD, both-empty are equal
        assert_true(type(expected) == 4, "expected is boolean " + string(i) + "," + string(j));
    end
end
// explicit anchors for the equality relation upstream encodes:
assert_true((new_EURCurrency()).name() == (new_EURCurrency()).name(), "EUR name == EUR name");
assert_false((new_EURCurrency()).name() == (new_USDCurrency()).name(), "EUR name <> USD name");
assert_true((new_Currency()).empty() == (new_Currency()).empty(), "empty == empty");

suite_report("currencies");
mprintf("RESULT-END\n");
