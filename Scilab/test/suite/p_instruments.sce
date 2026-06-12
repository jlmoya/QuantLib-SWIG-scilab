// Port of QuantLib-SWIG Python/test/test_instruments.py (InstrumentTest) to the
// Scilab OO binding.
//
// Upstream test:
//  testObservable: builds Stock(RelinkableQuoteHandle(SimpleQuote(0))), calls NPV(),
//    attaches an ql.Observer(raiseFlag), and asserts that the global `flag` is set
//    whenever the instrument is notified of a change: on me1.setValue(3.14), on
//    h.linkTo(me2), and (after unfreeze) again -- while asserting NO notification
//    arrives while the instrument is frozen (me2.setValue(2.71) under freeze()).
//
// Binding notes / skips:
//  - ql.Observer(raiseFlag) is a SWIG-director callback into the host language and is
//    NOT bound in the OO backend (same as test_marketelements' observability tests),
//    so the NOTIFICATION-flag assertions cannot be ported as written.
//  - We instead port the OBSERVABLE STATE side of the same scenario, which exercises
//    every bound surface the test touches: Stock(RelinkableQuoteHandle(SimpleQuote)),
//    Instrument.NPV() (== underlying quote value), SimpleQuote.setValue, the
//    RelinkableQuoteHandle.linkTo relink, and LazyObject.freeze()/unfreeze() +
//    recalculate(). The semantics we assert (NPV tracks the live quote; a frozen
//    instrument does NOT pick up a quote change until unfreeze()+recalculate()) are
//    exactly the property the upstream flag checks stand in for.
//  - BINDING BUG (documented in p_marketelements, not worked around): QuoteHandle.value()
//    SEGFAULTS, so we never read the handle's value(); Stock.NPV() and the SimpleQuote
//    objects give us the values we need.

exec(get_absolute_file_path("p_instruments.sce") + "assert.sce", -1);
exec(get_absolute_file_path("p_instruments.sce") + "../../out/loader.sce", -1);
suite_reset();

mprintf("RESULT-BEGIN\n");

// --- Stock over a relinkable quote handle: NPV tracks the live quote ---------------
me1 = new_SimpleQuote(0.0);
h   = new_RelinkableQuoteHandle(me1);
s   = new_Stock(h);

// Stock has no pricing engine; its NPV is the underlying quote value.
assert_close(s.NPV(), 0.0, 1e-12, "Stock.NPV() == initial quote (0.0)");

// setValue on the linked quote -> NPV updates (the path the upstream setValue(3.14)
// notification stands for).
me1.setValue(3.14);
assert_close(s.NPV(), 3.14, 1e-12, "Stock.NPV() tracks me1.setValue(3.14)");

// relink the handle to a fresh quote -> NPV follows the new link (upstream h.linkTo(me2)).
me2 = new_SimpleQuote(0.0);
h.linkTo(me2);
assert_close(s.NPV(), 0.0, 1e-12, "Stock.NPV() follows linkTo(me2=0.0)");
me2.setValue(5.0);
assert_close(s.NPV(), 5.0, 1e-12, "Stock.NPV() tracks me2.setValue(5.0)");

// --- freeze()/unfreeze(): a frozen instrument does not pick up quote changes -------
// (this is the bound, value-level analogue of the upstream "Observer was notified of
//  frozen instrument change" check.)
s.freeze();
me2.setValue(2.71);
assert_close(s.NPV(), 5.0, 1e-12, "frozen Stock.NPV() stays at last value (5.0)");
s.unfreeze();
s.recalculate();
assert_close(s.NPV(), 2.71, 1e-12, "after unfreeze()+recalculate() NPV == 2.71");

// upstream: the ql.Observer(raiseFlag) notification-flag assertions are skipped --
// the director-callback Observer is not bound in the OO backend.

suite_report("instruments");
mprintf("RESULT-END\n");
