#!/usr/bin/env bash
# Phase-2a/2b acceptance: build the QuantLib slice + run the pricing scenarios against goldens.
set -uo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"                  # .../quantlib-swig/Scilab/test
ROOT="$(cd "$HERE/../../.." && pwd)"                    # .../sciQuantLib  (superproject)
SPIKES="$ROOT/spikes"
source "$ROOT/swig-oo/env.sh"
echo "Building the QuantLib slice (swig -scilab -oo; zero hand-written per-class glue) ..."
( cd "$HERE/.." && bash build.sh ) >/dev/null 2>&1 || { echo "BUILD FAIL"; exit 1; }
fail=0
for t in t_european t_curve t_curve2 t_priced_on_curve t_swap t_options2 t_options3 t_rates t_bonds t_credit t_linalg t_blackformula t_math t_operators t_vol t_volcube t_volcube2 t_models t_inflation_mc t_calibration t_infra t_introspect t_callback t_optimize t_volengine t_tails t_fdm t_residuals t_swing; do
  got="$(bash "$SPIKES/scilab-run.sh" "$HERE/$t.sce" 2>&1 | sed -n '/RESULT-BEGIN/,/RESULT-END/p')"
  if diff <(printf '%s\n' "$got") "$HERE/../expected/$t.out" >/dev/null 2>&1; then
    echo "PASS $t"
  else
    echo "FAIL $t"; diff <(printf '%s\n' "$got") "$HERE/../expected/$t.out" | head -20; fail=1
  fi
done
exit $fail
