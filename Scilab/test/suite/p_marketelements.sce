// Port of QuantLib-SWIG Python/test/test_marketelements.py (MarketElementTest) to
// the Scilab OO binding.
//
// Upstream tests:
//  testObservable / testObservableHandle / testObservableErrors: use ql.Observer
//    with a Python callback to assert notification on SimpleQuote.setValue and
//    RelinkableQuoteHandle.linkTo.
//  test_SimpleQuote: SimpleQuote(value).value() ~= value for {100, 2.71, 1e100}.
//  test_DerivedQuote:  DerivedQuote(QuoteHandle(sq), fn).value() ~= fn(sq.value()).
//  test_CompositeQuote / test_MultiCompositeQuote: composite quotes over Python fns.
//
// Binding notes / skips:
//  - SimpleQuote(value)/value()/setValue()/reset() ARE bound and correct ->
//    test_SimpleQuote ports directly (the {100, 2.71, 1e100} value round-trip).
//  - ql.Observer is NOT bound (it is a SWIG-director callback into the host
//    language) -> the observability NOTIFICATION tests
//    (testObservable / testObservableHandle flag checks / testObservableErrors)
//    are skipped.
//  - ql.DerivedQuote / ql.CompositeQuote / ql.MultiCompositeQuote take a
//    host-language function (std::function via director) and ql.QuoteHandleVector
//    is not bound -> test_DerivedQuote / test_CompositeQuote /
//    test_MultiCompositeQuote are skipped.
//  - QuoteHandle.value() / .isValid() are pointee methods (Quote::value/isValid) injected
//    onto the Handle<Quote> %template by SWIG's smart-pointer support; they now FORWARD
//    through the handle ((*self)->value()) and return the wrapped quote's value, so the
//    handle-value-propagation slice of testObservableHandle is exercised below.

exec(get_absolute_file_path("p_marketelements.sce") + "assert.sce", -1);
exec(get_absolute_file_path("p_marketelements.sce") + "../../out/loader.sce", -1);
suite_reset();

mprintf("RESULT-BEGIN\n");

// --- test_SimpleQuote ------------------------------------------------------------
vals = [100, 2.71, 1e100];
for k = 1:size(vals, "*")
    q = new_SimpleQuote(vals(k));
    assert_close(q.value(), vals(k), 1e-10, "SimpleQuote(" + sprintf("%g", vals(k)) + ").value()");
end

// SimpleQuote.setValue then value() round-trips (the observable's own state path,
// independent of the buggy handle value() above).
q2 = new_SimpleQuote(0.0);
q2.setValue(3.14);
assert_close(q2.value(), 3.14, 1e-12, "SimpleQuote.setValue then value()");
q2.setValue(2.71);
assert_close(q2.value(), 2.71, 1e-12, "SimpleQuote.setValue again then value()");

// --- QuoteHandle.empty() (correctly bound via Handle<Quote>*) --------------------
hq = new_QuoteHandle(new_SimpleQuote(42.0));
assert_false(hq.empty(), "QuoteHandle wrapping a live quote is not empty");

// --- QuoteHandle.value() / .isValid() forward through the handle (bug #1 fixed) ---
// testObservableHandle value-propagation: the handle reads its wrapped quote's value.
assert_close(hq.value(), 42.0, 1e-12, "QuoteHandle.value() forwards to the wrapped quote");
assert_true(hq.isValid(), "QuoteHandle.isValid() forwards to the wrapped quote");

suite_report("marketelements");
mprintf("RESULT-END\n");
