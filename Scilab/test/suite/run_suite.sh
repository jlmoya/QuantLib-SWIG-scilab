#!/usr/bin/env bash
# Phase-2c acceptance suite: port of QuantLib-SWIG upstream Python unit tests
# (Python/test/test_*.py) to Scilab tests against OUR OO binding.  Each
# suite/p_<name>.sce execs suite/assert.sce, runs the ported assertions
# (carrying the SAME expected values as the upstream Python test), and prints
# "p_<name>: OK (<n> checks)" iff every assertion matched -- else "p_<name>: FAIL ...".
#
# This runner builds the slice if needed, runs each p_*.sce headless via
# spikes/scilab-run.sh, captures its RESULT-BEGIN..RESULT-END block, and
# PASS/FAILs the test on whether that block contains the "p_<name>: OK" line.
# Exits non-zero if any test fails (or fails to produce a result block).
set -uo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"                  # .../quantlib-swig/Scilab/test/suite
TESTDIR="$(cd "$HERE/.." && pwd)"                       # .../quantlib-swig/Scilab/test
ROOT="$(cd "$HERE/../../../.." && pwd)"                 # .../sciQuantLib  (superproject)
SPIKES="$ROOT/spikes"

# Build the slice only if the loadable binding is missing (don't rebuild needlessly).
if [ ! -f "$TESTDIR/../out/loader.sce" ] || [ ! -f "$TESTDIR/../out/libsciquantlib.dylib" ]; then
  echo "Building the QuantLib slice (out/ missing) ..."
  ( cd "$TESTDIR/.." && bash build.sh ) >/dev/null 2>&1 || { echo "BUILD FAIL"; exit 1; }
fi

fail=0
for t in p_money p_daycounters p_settings p_currencies p_calendars p_date p_marketelements \
         p_linear_algebra p_extrapolation p_ode p_integrals p_solvers1d p_blackformula p_sabr \
         p_instruments p_options p_americanquantooption p_basket_option p_equityindex \
         p_swap p_swaption p_capfloor p_cms p_fxforward p_futures p_iborindex \
         p_bonds p_bondfunctions p_coupons \
         p_termstructures p_volatilities p_ratehelpers p_inflation \
         p_fdm p_slv; do
  out="$(bash "$SPIKES/scilab-run.sh" "$HERE/$t.sce" 2>&1)"
  block="$(printf '%s\n' "$out" | sed -n '/RESULT-BEGIN/,/RESULT-END/p')"
  if printf '%s\n' "$block" | grep -q "${t}: OK"; then
    okline="$(printf '%s\n' "$block" | grep "${t}: OK")"
    echo "PASS $t  -- $okline"
  else
    echo "FAIL $t"
    # surface the failing detail (the p_<name>: FAIL line + its bullet detail), else raw tail
    detail="$(printf '%s\n' "$block" | grep -E "${t}: FAIL|^    - " )"
    if [ -n "$detail" ]; then
      printf '%s\n' "$detail" | sed 's/^/    /'
    else
      printf '%s\n' "$out" | tail -15 | sed 's/^/    /'
    fi
    fail=1
  fi
done

if [ "$fail" -eq 0 ]; then
  echo "SUITE: ALL PASS (35/35)"
else
  echo "SUITE: FAILURES"
fi
exit $fail
