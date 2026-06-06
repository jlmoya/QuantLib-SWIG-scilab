// linearalgebra batch: exercise QuantLib::Array / Matrix from Scilab 2026 against the
// loaded QuantLib slice, cross-checked value-for-value against native QuantLib
// (test/golden_linalg.cpp, linked against the SAME Homebrew QuantLib that build.sh
// links the backend against).
//
// What this proves about the new qlarray/qlmatrix marshalling (scilab.cxx):
//   * QuantLib::Array  <-> a Scilab double ROW VECTOR
//   * QuantLib::Matrix <-> a Scilab double MATRIX (column-major round-trip)
//   as CONSTRUCTOR args (new_Array([..]) / new_Matrix([..;..]) / new_SVD(M) /
//   new_SymmetricSchurDecomposition(M)), as METHOD ARGS (Array.dotProduct([..]),
//   Matrix.timesArray([..]), ...), and as METHOD RETURNS (transposeM(), inverseM(),
//   SVD.singularValues(), Schur.eigenvalues(), ...).  The operations themselves are
//   the genuine QuantLib operators / free functions (Array +-*/ scalar & elementwise,
//   DotProduct, Norm2, Matrix*Array, Matrix*Matrix, transpose, inverse, outerProduct,
//   eigen-decomposition, SVD), reached through the named %extend methods added in the
//   slice (the upstream operators are Python/R-only).
//
// Inputs (identical to golden_linalg.cpp):
//   a=[1 2 3 4]  b=[4 3 2 1]   M=[4 1;2 3]  N=[1 2;3 4]  x=[1 1]
//   S=[2 1;1 2] (symmetric)   D=[3 0;0 2] (diagonal)   u=[1 2] v=[3 4]

exec(get_absolute_file_path("t_linalg.sce") + "../out/loader.sce", -1);

// Print a Scilab row vector exactly like golden's printArray (space then "%.6f" each).
function s = fmtvec(tag, v)
    s = tag;
    for k = 1:length(v)
        s = s + sprintf(" %.6f", v(k));
    end
endfunction
// Print a Scilab matrix exactly like golden's printMatrix (ROW-major traversal).
function s = fmtmat(tag, m)
    s = tag;
    [nr, nc] = size(m);
    for i = 1:nr
        for j = 1:nc
            s = s + sprintf(" %.6f", m(i, j));
        end
    end
endfunction

mprintf("RESULT-BEGIN\n");

// --- Array: construction from a Scilab row vector + arithmetic + reductions --------
a = new_Array([1 2 3 4]);          // qlarray ctor arg (row vector -> Array)
b = [4 3 2 1];                     // a plain Scilab row vector used as a qlarray method arg
mprintf("a.size=%d\n", a.size());
mprintf("%s\n", fmtvec("a+10:", a.plusScalar(10)));    // qlarray return
mprintf("%s\n", fmtvec("a*2:",  a.timesScalar(2)));
mprintf("%s\n", fmtvec("a+b:",  a.plusArray(b)));       // qlarray arg + return
mprintf("%s\n", fmtvec("a.*b:", a.timesArray(b)));      // elementwise
mprintf("dot=%.6f\n",   a.dotProduct(b));               // qlarray arg -> Real
mprintf("norm2=%.6f\n", a.norm2());

// --- Matrix: construction from a Scilab matrix + products + transpose/inverse ------
M = new_Matrix([4 1; 2 3]);        // qlmatrix ctor arg (matrix -> Matrix)
N = [1 2; 3 4];                    // plain Scilab matrix used as a qlmatrix method arg
mprintf("M.rows=%d M.cols=%d\n", M.rows(), M.columns());
mprintf("%s\n", fmtvec("M*x:",   M.timesArray([1 1])));   // matrix * vector -> Array
mprintf("%s\n", fmtmat("M*N:",   M.timesMatrix(N)));      // qlmatrix arg + return
mprintf("%s\n", fmtmat("Mt:",    M.transposeM()));        // qlmatrix return
mprintf("%s\n", fmtmat("inv(M):", M.inverseM()));
mprintf("%s\n", fmtmat("M+N:",   M.plusMatrix(N)));
mprintf("%s\n", fmtmat("outer:", M.outerWith([1 2], [3 4])));  // two qlarray args -> qlmatrix

// --- Decompositions: Matrix ctor arg + Array/Matrix returns ------------------------
schur = new_SymmetricSchurDecomposition([2 1; 1 2]);   // qlmatrix ctor arg
mprintf("%s\n", fmtvec("eig:", schur.eigenvalues()));  // Array return

svd = new_SVD([3 0; 0 2]);                             // qlmatrix ctor arg
mprintf("%s\n", fmtvec("svd:", svd.singularValues())); // Array return

mprintf("RESULT-END\n");
