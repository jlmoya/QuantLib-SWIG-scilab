// Shared assertion helpers for the Scilab acceptance suite (suite/p_*.sce).
// Each ported test execs this file first, then builds up a count of checks and
// failures via the helpers below, and finally calls suite_report(name) which
// prints "p_<name>: OK" iff every assertion passed (else "p_<name>: FAIL ...").
// The runner (run_suite.sh) greps for that "OK" line.
//
// Tests do NOT call error()/abort on a failed assertion -- they record the
// failure and keep going, so one test reports ALL its mismatches at once.

// module-level accumulators (globals so helpers can mutate them)
global SUITE_NCHECK SUITE_NFAIL SUITE_MSGS
SUITE_NCHECK = 0;
SUITE_NFAIL  = 0;
SUITE_MSGS   = [];

function suite_reset()
    global SUITE_NCHECK SUITE_NFAIL SUITE_MSGS
    SUITE_NCHECK = 0; SUITE_NFAIL = 0; SUITE_MSGS = [];
endfunction

function _suite_pass()
    global SUITE_NCHECK
    SUITE_NCHECK = SUITE_NCHECK + 1;
endfunction

function _suite_fail(msg)
    global SUITE_NCHECK SUITE_NFAIL SUITE_MSGS
    SUITE_NCHECK = SUITE_NCHECK + 1;
    SUITE_NFAIL  = SUITE_NFAIL + 1;
    SUITE_MSGS   = [SUITE_MSGS; msg];
endfunction

// assert_true(cond, msg): cond must be a scalar boolean/true-ish
function assert_true(cond, msg)
    if cond then
        _suite_pass();
    else
        _suite_fail("expected TRUE: " + msg);
    end
endfunction

function assert_false(cond, msg)
    if cond then
        _suite_fail("expected FALSE: " + msg);
    else
        _suite_pass();
    end
endfunction

// assert_eq(got, exp, msg): exact equality for integers/booleans/strings
function assert_eq(got, exp, msg)
    ok = %f;
    if (type(got) == 10) | (type(exp) == 10) then     // string
        ok = (string(got) == string(exp));
    else
        ok = (got == exp);
    end
    if ok then
        _suite_pass();
    else
        _suite_fail(msg + " (got=" + string(got) + " exp=" + string(exp) + ")");
    end
endfunction

// assert_close(got, exp, tol, msg): |got-exp| <= tol + tol*|exp| (abs+rel)
function assert_close(got, exp, tol, msg)
    if isnan(got) | isnan(exp) then
        _suite_fail(msg + " (NaN: got=" + string(got) + " exp=" + string(exp) + ")");
        return;
    end
    d = abs(got - exp);
    thr = tol + tol * abs(exp);
    if d <= thr then
        _suite_pass();
    else
        _suite_fail(msg + " (got=" + sprintf("%.12g", got) + ..
                    " exp=" + sprintf("%.12g", exp) + " |d|=" + sprintf("%.3g", d) + ")");
    end
endfunction

// suite_report(name): print the OK/FAIL line and return nfail count
function nfail = suite_report(name)
    global SUITE_NCHECK SUITE_NFAIL SUITE_MSGS
    nfail = SUITE_NFAIL;
    if SUITE_NFAIL == 0 then
        mprintf("p_%s: OK (%d checks)\n", name, SUITE_NCHECK);
    else
        mprintf("p_%s: FAIL %d/%d checks failed\n", name, SUITE_NFAIL, SUITE_NCHECK);
        for i = 1:size(SUITE_MSGS, "*")
            mprintf("    - %s\n", SUITE_MSGS(i));
        end
    end
endfunction
