#!/usr/bin/env python3
"""Compare a Scilab test's output against the native C++ golden, value by value.

Both sides emit `key=value` lines at round-trippable precision (%.17g / setprecision(17)),
so a double that survived the SWIG boundary unchanged compares BIT-IDENTICAL. The
tolerance below is the contract, not the expectation: sciQuantLib does not reimplement
any QuantLib maths, it calls the same functions in the same libQuantLib and returns the
same double, so anything above zero deserves an explanation.

Comparison is BY KEY, not by line position. That is deliberate: it makes the gate immune
to the two sides printing the same values in a different order (which t_residuals does),
and it turns a reordering into a non-event instead of a spurious failure.

Non-numeric values (dates, type names, booleans) must match exactly -- a tolerance means
nothing for them. Comma-separated values are compared element-wise so a vector result is
held to the same numeric bar as a scalar.
"""

import sys

REL_TOL = 1e-12
# Below this magnitude a relative error is meaningless (0.0 vs 1e-300), so fall back to
# absolute. Chosen far under any quantity these tests produce.
ABS_FLOOR = 1e-300


def parse(path):
    """Read `key=value` lines into a dict, ignoring markers, blanks and commentary."""
    out = {}
    with open(path) as fh:
        for line in fh:
            line = line.strip()
            if not line or line.startswith("RESULT-"):
                continue
            if "=" not in line:
                continue
            key, val = line.split("=", 1)
            out[key.strip()] = val.strip()
    return out


def compare_scalar(a, b):
    """Return (ok, relative_error, kind) for one scalar field."""
    try:
        x, y = float(a), float(b)
    except ValueError:
        return (a == b, 0.0, "text")
    if x == y:                      # covers the bit-identical case, and inf == inf
        return (True, 0.0, "num")
    if x != x and y != y:           # NaN on both sides is agreement, not a difference
        return (True, 0.0, "num")
    denom = max(abs(y), ABS_FLOOR)
    rel = abs(x - y) / denom
    return (rel <= REL_TOL, rel, "num")


def compare_value(a, b):
    """Compare a field that may be a scalar or a comma-separated vector."""
    if ("," in a) != ("," in b):
        return (False, float("inf"), "shape")
    if "," not in a:
        return compare_scalar(a, b)
    xs, ys = a.split(","), b.split(",")
    if len(xs) != len(ys):
        return (False, float("inf"), "shape")
    worst, ok_all = 0.0, True
    for x, y in zip(xs, ys):
        ok, rel, _ = compare_scalar(x.strip(), y.strip())
        ok_all &= ok
        worst = max(worst, rel)
    return (ok_all, worst, "vec")


def main():
    if len(sys.argv) != 4:
        print("usage: equiv_compare.py <name> <scilab.txt> <cpp.txt>", file=sys.stderr)
        return 2
    name, sci_path, cpp_path = sys.argv[1], sys.argv[2], sys.argv[3]
    sci, cpp = parse(sci_path), parse(cpp_path)

    if not cpp:
        print(f"FAIL {name}: the C++ golden produced no key=value output")
        return 1
    if not sci:
        print(f"FAIL {name}: the Scilab run produced no key=value output")
        return 1

    missing = sorted(set(cpp) - set(sci))
    extra = sorted(set(sci) - set(cpp))
    failures, worst, exact, textual = [], 0.0, 0, 0

    for key in sorted(cpp):
        if key in missing:
            continue
        ok, rel, kind = compare_value(sci[key], cpp[key])
        worst = max(worst, rel if rel != float("inf") else worst)
        if kind == "text":
            # Dates, type names and booleans carry no tolerance -- they matched exactly
            # or they failed. Counting them as "bit-identical" would overstate what was
            # measured numerically; omitting them entirely made the tally look short.
            textual += 1
        elif rel == 0.0:
            exact += 1
        if not ok:
            failures.append((key, sci[key], cpp[key], rel, kind))

    if missing or extra or failures:
        print(f"FAIL {name}")
        for key in missing:
            print(f"    missing from Scilab : {key} (C++ = {cpp[key]})")
        for key in extra:
            print(f"    absent from C++     : {key} (Scilab = {sci[key]})")
        for key, s, c, rel, kind in failures:
            detail = "shape mismatch" if kind == "shape" else (
                "text differs" if kind == "text" else f"rel={rel:.3e} > {REL_TOL:g}")
            print(f"    {key}: scilab={s}  cpp={c}  [{detail}]")
        return 1

    total = len(cpp)
    numeric = total - textual
    if exact == numeric:
        note = f"{numeric} numeric all bit-identical"
    else:
        note = f"{exact}/{numeric} numeric bit-identical, worst rel={worst:.3e}"
    if textual:
        note += f"; {textual} textual exact"
    print(f"PASS {name}  ({total} values: {note})")
    return 0


if __name__ == "__main__":
    sys.exit(main())
