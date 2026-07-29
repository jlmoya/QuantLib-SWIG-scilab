#!/usr/bin/env bash
# Equivalence gate: prove every value sciQuantLib produces equals what native QuantLib
# produces, at 1e-12 relative or better, against the QuantLib CURRENTLY INSTALLED.
#
# Why this exists, and why it is not run_all.sh:
#   run_all.sh diffs Scilab output against expected/*.out -- stored snapshots captured
#   once against QuantLib 1.42.x. Those snapshots go stale the moment Homebrew moves
#   QuantLib, and a stale snapshot is indistinguishable from a real regression. It also
#   compares printed text at %.6f, so it cannot see a discrepancy below 1e-6 at all.
#
#   This gate never reads a stored snapshot. It rebuilds the C++ goldens against whatever
#   libQuantLib is installed right now, re-emits BOTH sides at round-trippable precision,
#   and compares numerically by key. It cannot rot, and it can see a 1e-15 divergence.
#
# Usage:  bash test/equivalence.sh [test-name ...]     (default: every test with a golden)
set -uo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"          # .../quantlib-swig/Scilab/test
SCILAB_DIR="$(cd "$HERE/.." && pwd)"           # .../quantlib-swig/Scilab
ROOT="$(cd "$SCILAB_DIR/../.." && pwd)"        # .../sciQuantLib
SPIKES="$ROOT/spikes"

# The generated .sce must live in a DIRECT CHILD of Scilab/, because every test resolves
# its loader as get_absolute_file_path(...) + "../out/loader.sce". A sibling of test/
# keeps that path correct; anywhere else silently fails to load the toolbox.
WORK="$SCILAB_DIR/.equiv"
mkdir -p "$WORK/cpp" "$WORK/sci" "$WORK/bin"

QL_PREFIX="${QL_PREFIX:-/opt/homebrew}"
QL_VER="$( (brew list --versions quantlib 2>/dev/null || echo 'quantlib unknown') | awk '{print $2}')"
echo "Equivalence gate: sciQuantLib vs native QuantLib ${QL_VER} (${QL_PREFIX})"
echo "Tolerance: bit-identical expected; relative 1e-12 enforced."
echo

# Build the toolbox first, so we are testing the current bindings and not a stale dylib.
echo "Building the QuantLib slice ..."
if ! ( cd "$SCILAB_DIR" && bash build.sh ) >"$WORK/build.log" 2>&1; then
    echo "BUILD FAILED -- see $WORK/build.log"
    tail -20 "$WORK/build.log"
    exit 1
fi

if [ "$#" -gt 0 ]; then
    NAMES=("$@")
else
    NAMES=()
    for g in "$HERE"/golden_*.cpp; do
        NAMES+=("$(basename "$g" .cpp | sed 's/^golden_//')")
    done
fi

pass=0; fail=0; skipped=0
for n in "${NAMES[@]}"; do
    gold="$HERE/golden_$n.cpp"
    sce="$HERE/t_$n.sce"
    if [ ! -f "$gold" ]; then echo "SKIP t_$n: no C++ golden"; skipped=$((skipped+1)); continue; fi
    if [ ! -f "$sce" ];  then echo "SKIP t_$n: no Scilab test"; skipped=$((skipped+1)); continue; fi

    # --- C++ side at round-trippable precision -------------------------------------
    # Drop std::fixed (it caps at N decimals regardless of setprecision) and raise every
    # setprecision(N) -- some goldens change precision mid-file, so this must be global.
    sed -e 's/std::fixed[[:space:]]*<<[[:space:]]*std::setprecision([0-9]*)/std::setprecision(17)/g' \
        -e 's/std::setprecision([0-9]*)/std::setprecision(17)/g' \
        "$gold" > "$WORK/golden_$n.cpp"
    if ! clang++ -std=c++17 -I"$QL_PREFIX/include" "$WORK/golden_$n.cpp" -o "$WORK/bin/golden_$n" \
            -L"$QL_PREFIX/lib" -lQuantLib -Wl,-rpath,"$QL_PREFIX/lib" 2>"$WORK/cpp/$n.build"; then
        echo "FAIL t_$n: C++ golden did not compile against QuantLib ${QL_VER}"
        grep -m3 "error:" "$WORK/cpp/$n.build" | sed 's/^/      /'
        fail=$((fail+1)); continue
    fi
    "$WORK/bin/golden_$n" > "$WORK/cpp/$n.txt" 2>"$WORK/cpp/$n.err"

    # --- Scilab side at round-trippable precision ----------------------------------
    # Raise ONLY conversions with an explicit precision: %.Nf and %.Ne.
    #
    # Bare %f, %e and %t must NOT be touched: in Scilab those are the LITERALS false,
    # Euler's number and true, not format specifiers. Rewriting them turns
    # `isParameterFixed = [%f %t %f %f]` into a syntax error, which is exactly how this
    # was found. Verified across all 29 tests: every genuine float conversion carries an
    # explicit precision, and no bare %f/%e appears inside an mprintf format string.
    sed -E 's/%\.[0-9]+[fe]/%.17g/g' "$sce" > "$WORK/t_$n.sce"

    # Guard the assumption above rather than trusting it: a float conversion left at low
    # precision would silently weaken this gate to ~1e-6 for that value while still
    # reporting PASS. Look for a bare %f/%e inside a double-quoted mprintf argument.
    if grep -nE 'mprintf[^"]*"[^"]*%[fe]([^a-zA-Z0-9]|")' "$sce" >/dev/null 2>&1; then
        echo "FAIL t_$n: a bare %f/%e is used as a printf format; it would stay at default"
        echo "      precision and this gate would pass on ~6 significant figures."
        grep -nE 'mprintf[^"]*"[^"]*%[fe]([^a-zA-Z0-9]|")' "$sce" | head -3 | sed 's/^/      /'
        fail=$((fail+1)); continue
    fi
    bash "$SPIKES/scilab-run.sh" "$WORK/t_$n.sce" 2>"$WORK/sci/$n.err" \
        | sed -n '/RESULT-BEGIN/,/RESULT-END/p' > "$WORK/sci/$n.txt"

    # --- Compare -------------------------------------------------------------------
    if python3 "$HERE/equiv_compare.py" "t_$n" "$WORK/sci/$n.txt" "$WORK/cpp/$n.txt"; then
        pass=$((pass+1))
    else
        fail=$((fail+1))
    fi
done

echo
echo "equivalence: $pass passed, $fail failed, $skipped skipped   (artifacts in $WORK)"
[ "$fail" -eq 0 ]
