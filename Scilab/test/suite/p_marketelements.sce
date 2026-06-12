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
//  - BINDING BUG (documented, not worked around): QuoteHandle.value() and
//    QuoteHandle.isValid() are mis-generated -- their method bodies do
//        Quote* self = dynamic_cast<Quote*>(static_cast<Observable*>(objptr));
//        self->value();
//    but the stored object is a Handle<Quote>, not an Observable/Quote, so the cast
//    reinterprets the pointer and the call SEGFAULTS the process. (QuoteHandle.empty()
//    / currentLink() / asObservable() are generated correctly via Handle<Quote>*.)
//    We therefore do NOT call value()/isValid() on any QuoteHandle here; the
//    handle-value-propagation slice of testObservableHandle is consequently skipped.
//    We still exercise the correctly-bound QuoteHandle.empty().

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

suite_report("marketelements");
mprintf("RESULT-END\n");
