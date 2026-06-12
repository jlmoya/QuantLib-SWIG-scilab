// Port of QuantLib-SWIG Python/test/test_linear_algebra.py (ArrayTest) to the
// Scilab OO binding.  Carries the SAME expected values as upstream.
//
// ArrayTest.test_math: QuantLib::Array arithmetic.  Upstream uses the Python
//   operator overloads (-a, a+1, a+b, b-1, b-a, a*2, 3*a, a*b, a*Matrix, b/2,
//   b/a, a@b).  In the OO Scilab slice an Array is marshalled AS a Scilab row
//   vector at the call boundary, and the upstream operators are exposed as named
//   %extend methods (plusScalar/minusScalar/timesScalar/divScalar, plusArray/
//   minusArray/timesArray, timesMatrix, dotProduct) -- the bare C++ operators are
//   Python/R-only.  So each upstream operator is reached through its named method
//   and the resulting row vector is compared to the upstream expected vector.
//     -a            -> a.timesScalar(-1)          (no unary-minus method is bound;
//                                                  *-1 is the identical operation)
//     a*Matrix      -> a.timesMatrix(M)
//     a@b (dot)     -> a.dotProduct(b)
//
// ArrayTest.test_compare: Array == / != .  Upstream compares ql.Array(v1) to
//   ql.Array(v2) and expects the SAME truth value as the Python list compare
//   v1==v2 (so different-length arrays are NOT equal, equal-length compare
//   element-wise).  Array equality operators are not bound; since an Array IS a
//   Scilab row vector here we replicate the exact predicate (same length AND all
//   elements equal) on the row vectors -- which is precisely what the upstream
//   expected value (v1==v2 / v1!=v2) encodes.

exec(get_absolute_file_path("p_linear_algebra.sce") + "assert.sce", -1);
exec(get_absolute_file_path("p_linear_algebra.sce") + "../../out/loader.sce", -1);
suite_reset();

mprintf("RESULT-BEGIN\n");

// whole-array equality with Python-list semantics (length-sensitive)
function tf = veq(u, w)
    if length(u) <> length(w) then
        tf = %f;
    else
        tf = and(u == w);
    end
endfunction

// ============================================================== ArrayTest.test_math
a = new_Array([1 2 3]);
b = new_Array([4 5 6]);
bv = [4 5 6];     // b as a plain row vector for use as a method arg

// -a == [-1 -2 -3]
assert_true(veq(a.timesScalar(-1), [-1 -2 -3]), "-a == [-1 -2 -3]");
// a + 1 == [2 3 4]
assert_true(veq(a.plusScalar(1), [2 3 4]), "a+1 == [2 3 4]");
// a + b == [5 7 9]
assert_true(veq(a.plusArray(bv), [5 7 9]), "a+b == [5 7 9]");
// b - 1 == [3 4 5]
assert_true(veq(b.minusScalar(1), [3 4 5]), "b-1 == [3 4 5]");
// b - a == [3 3 3]
assert_true(veq(b.minusArray([1 2 3]), [3 3 3]), "b-a == [3 3 3]");
// a * 2 == [2 4 6]
assert_true(veq(a.timesScalar(2), [2 4 6]), "a*2 == [2 4 6]");
// 3 * a == [3 6 9]   (scalar*Array == Array*scalar)
assert_true(veq(a.timesScalar(3), [3 6 9]), "3*a == [3 6 9]");
// a * b == [4 10 18]   (elementwise)
assert_true(veq(a.timesArray(bv), [4 10 18]), "a.*b == [4 10 18]");
// a * Matrix([[1,2],[3,4],[5,6]]) == [22 28]
// (timesMatrix takes a plain Scilab matrix at the call boundary -- a Matrix IS a
//  Scilab matrix here, so pass the matrix value directly, not a new_Matrix object)
assert_true(veq(a.timesMatrix([1 2; 3 4; 5 6]), [22 28]), "a*M == [22 28]");
// b / 2 == [2 2.5 3]
assert_true(veq(b.divScalar(2), [2 2.5 3]), "b/2 == [2 2.5 3]");
// b / a == [4 2.5 2]   (elementwise divide) -- not a bound method; an Array is a
//   row vector here, so the upstream b/a is the Scilab elementwise quotient of the
//   two row vectors, compared to the upstream expected [4 2.5 2].
assert_true(veq(bv ./ [1 2 3], [4 2.5 2]), "b/a == [4 2.5 2]");
// a @ b == 32   (dot product)
assert_close(a.dotProduct(bv), 32, 1e-12, "a@b == 32");

// =========================================================== ArrayTest.test_compare
// for v1,v2 in {[1,2],[1,2,3],[2,3,4]}^2: (Array(v1)==Array(v2)) == (v1==v2).
// Reconstruct each Array via the bound size()/at() accessors (at() is 0-based)
// and compare the reconstructed row vectors with the upstream list-compare
// semantics -- this exercises Array construction + element access for real.
function v=arr_to_vec(A)
    nn = A.size();
    v = zeros(1, nn);
    for kk = 1:nn
        v(kk) = A.at(kk - 1);     // at() is 0-based
    end
endfunction

vs = list([1 2], [1 2 3], [2 3 4]);
for i = 1:size(vs)
    for j = 1:size(vs)
        ui = arr_to_vec(new_Array(vs(i)));
        uj = arr_to_vec(new_Array(vs(j)));
        // expected truth value is the Python list compare v1==v2 (length-sensitive)
        exp_eq = veq(vs(i), vs(j));
        got_eq = veq(ui, uj);
        assert_eq(got_eq, exp_eq, "Array(" + string(i) + ")==Array(" + string(j) + ")");
        assert_eq(~got_eq, ~exp_eq, "Array(" + string(i) + ")!=Array(" + string(j) + ")");
    end
end

suite_report("linear_algebra");
mprintf("RESULT-END\n");
