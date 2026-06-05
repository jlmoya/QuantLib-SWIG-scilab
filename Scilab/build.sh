#!/usr/bin/env bash
set -euo pipefail
source "$(cd "$(dirname "$0")/../../swig-oo" && pwd)/env.sh"
HERE="$(cd "$(dirname "$0")" && pwd)"; cd "$HERE"; OUT="$HERE/out"; mkdir -p "$OUT"
QL="$QL_DIR"
INC="-I$BOOST_INC -I$SCI_INC -I$GETTEXT_INC -I$HERE/../../swig/Lib/scilab -I$QL"
( cd "$OUT" && "$SWIG_OO" -c++ -scilab -oo -o sciquantlib_wrap.cxx "$HERE/quantlib_slice.i" )
clang++ -std=c++17 -stdlib=libc++ -fPIC $INC -c "$OUT/sciquantlib_wrap.cxx" -o "$OUT/wrap.o"
# Use the Homebrew QuantLib library (compiled with QL_HIGH_RESOLUTION_DATE, matching
# the Homebrew headers that BOOST_INC pulls in from /opt/homebrew/include).
QL_HB_LIB=/opt/homebrew/lib
clang++ -dynamiclib -undefined dynamic_lookup -o "$OUT/libsciquantlib.dylib" "$OUT/wrap.o" \
   -L"$QL_HB_LIB" -lQuantLib -Wl,-rpath,"$QL_HB_LIB"
echo "built $OUT/libsciquantlib.dylib"
