// C++ golden for the linearalgebra batch: QuantLib::Array / Matrix algebra.
// Linked against the SAME Homebrew QuantLib 1.42.x that
// quantlib-swig/Scilab/build.sh links the Scilab backend against
// (/opt/homebrew/lib/libQuantLib.dylib).
//
// Mirrors test/t_linalg.sce EXACTLY (same inputs, same printed quantities, same
// formatting) so every value printed by the Scilab smoke test can be diffed against
// the genuine QuantLib computation.  No value in t_linalg.sce is pinned by hand;
// each one is produced here and copied into expected/t_linalg.out.
//
// Scenario inputs:
//   a = [1, 2, 3, 4]          b = [4, 3, 2, 1]
//   M = [[4,1],[2,3]]         (2x2)        x = [1, 1]
//   N = [[1,2],[3,4]]         (2x2)
//   S = [[2,1],[1,2]]         (symmetric, for eigen-decomposition)
//   D = [[3,0],[0,2]]         (diagonal, for SVD singular values)
//   u = [1,2]                 v = [3,4]    (for outer product)
#include <ql/quantlib.hpp>
#include <iostream>
#include <iomanip>

using namespace QuantLib;

static void printArray(const char* tag, const Array& a) {
    std::cout << tag;
    for (Size i = 0; i < a.size(); ++i)
        std::cout << " " << a[i];
    std::cout << "\n";
}

static void printMatrix(const char* tag, const Matrix& m) {
    std::cout << tag;
    for (Size i = 0; i < m.rows(); ++i)
        for (Size j = 0; j < m.columns(); ++j)
            std::cout << " " << m(i, j);
    std::cout << "\n";
}

int main() {
    std::cout << std::fixed << std::setprecision(6);

    Array a(4), b(4);
    a[0] = 1; a[1] = 2; a[2] = 3; a[3] = 4;
    b[0] = 4; b[1] = 3; b[2] = 2; b[3] = 1;

    std::cout << "a.size=" << a.size() << "\n";
    printArray("a+10:", a + 10.0);
    printArray("a*2:", a * 2.0);
    printArray("a+b:", a + b);
    printArray("a.*b:", a * b);            // elementwise
    std::cout << "dot=" << DotProduct(a, b) << "\n";
    std::cout << "norm2=" << Norm2(a) << "\n";

    Matrix M(2, 2);
    M(0,0) = 4; M(0,1) = 1; M(1,0) = 2; M(1,1) = 3;
    Matrix N(2, 2);
    N(0,0) = 1; N(0,1) = 2; N(1,0) = 3; N(1,1) = 4;

    std::cout << "M.rows=" << M.rows() << " M.cols=" << M.columns() << "\n";
    Array x(2); x[0] = 1; x[1] = 1;
    printArray("M*x:", M * x);
    printMatrix("M*N:", M * N);
    printMatrix("Mt:", transpose(M));
    printMatrix("inv(M):", inverse(M));
    printMatrix("M+N:", M + N);

    Array u(2), v(2);
    u[0] = 1; u[1] = 2;
    v[0] = 3; v[1] = 4;
    printMatrix("outer:", outerProduct(u, v));

    // Symmetric eigen-decomposition: S = [[2,1],[1,2]] -> eigenvalues {3,1}.
    Matrix S(2, 2);
    S(0,0) = 2; S(0,1) = 1; S(1,0) = 1; S(1,1) = 2;
    SymmetricSchurDecomposition schur(S);
    printArray("eig:", schur.eigenvalues());

    // SVD of a diagonal matrix D = [[3,0],[0,2]] -> singular values {3,2}.
    Matrix D(2, 2);
    D(0,0) = 3; D(0,1) = 0; D(1,0) = 0; D(1,1) = 2;
    SVD svd(D);
    printArray("svd:", svd.singularValues());

    return 0;
}
