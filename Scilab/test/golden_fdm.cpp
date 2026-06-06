// C++ golden for the FDM operator-framework batch (fdm.i) + the in-out-ref methods
// re-enabled in 2b-2 (LMMDriftCalculator::compute, promote-in-out-ref-to-output).
// Linked against the SAME Homebrew QuantLib 1.42.x that quantlib-swig/Scilab/build.sh
// links the Scilab backend against (/opt/homebrew/lib/libQuantLib.dylib).
//
// Mirrors test/t_fdm.sce EXACTLY (same inputs, same printed quantities, same formatting)
// so every value printed by the Scilab smoke test is diffed against genuine QuantLib.
// No value in t_fdm.sce is pinned by hand; each is produced here and copied into
// expected/t_fdm.out.
//
// What this cross-checks about the new backend capabilities:
//   * std::vector<unsigned int> method returns ("vecu"): FdmLinearOpLayout::dim()/spacing(),
//     FdmLinearOpIterator::coordinates() arrive in Scilab as double row vectors.
//   * in-out non-const container reference args (promote to output): LMMDriftCalculator::
//     compute(const std::vector<Rate>& fwds, std::vector<Real>& drifts) -> the drifts vector
//     is returned as a Scilab row vector.
//   * Fdm1dMesher (Uniform1dMesher) locations(): a std::vector<Real> ("vec") method return.
//
// Scenario inputs (identical to t_fdm.sce):
//   Uniform1dMesher(0.0, 1.0, 5)                       -> 5 equally-spaced nodes on [0,1]
//   FdmLinearOpLayout dim = [3, 4]                      -> 12 cells; spacing = [1, 3]
//   FdmLinearOpIterator over dim [3,4]                  -> begin coordinates [0,0], index 0
//   LMMDriftCalculator(pseudo=[[0.10],[0.10]], displacements=[0,0], taus=[1,1],
//                      numeraire=2, alive=0); fwds=[0.04, 0.05]  -> drifts (in-out output)
#include <ql/quantlib.hpp>
#include <ql/methods/finitedifferences/operators/fdmlinearoplayout.hpp>
#include <ql/methods/finitedifferences/meshers/uniform1dmesher.hpp>
#include <ql/models/marketmodels/curvestate.hpp>
#include <ql/models/marketmodels/driftcomputation/lmmdriftcalculator.hpp>
#include <iostream>
#include <iomanip>

using namespace QuantLib;

static void printVec(const char* tag, const std::vector<Real>& v) {
    std::cout << tag;
    for (Size i = 0; i < v.size(); ++i) std::cout << " " << v[i];
    std::cout << "\n";
}

int main() {
    std::cout << std::fixed << std::setprecision(6);

    // --- Fdm1dMesher: a uniform 1-D mesh, vec (std::vector<Real>) locations() ---
    Uniform1dMesher mesher(0.0, 1.0, 5);
    std::cout << "mesher.size=" << mesher.size() << "\n";
    printVec("locs:", mesher.locations());

    // --- FdmLinearOpLayout: std::vector<unsigned int> dim()/spacing() (vecu) ---
    std::vector<Size> dim;
    dim.push_back(3); dim.push_back(4);
    FdmLinearOpLayout layout(dim);
    std::cout << "layout.size=" << layout.size() << "\n";
    {
        std::vector<Size> d = layout.dim();
        std::cout << "dim:";
        for (Size i = 0; i < d.size(); ++i) std::cout << " " << (unsigned)d[i];
        std::cout << "\n";
        std::vector<Size> sp = layout.spacing();
        std::cout << "spacing:";
        for (Size i = 0; i < sp.size(); ++i) std::cout << " " << (unsigned)sp[i];
        std::cout << "\n";
    }

    // --- FdmLinearOpIterator: coordinates() (vecu) + index() at begin ---
    {
        FdmLinearOpIterator it = layout.begin();
        std::vector<Size> c = it.coordinates();
        std::cout << "coords:";
        for (Size i = 0; i < c.size(); ++i) std::cout << " " << (unsigned)c[i];
        std::cout << "\n";
        std::cout << "iter.index=" << it.index() << "\n";
    }

    // --- LMMDriftCalculator: in-out drifts out-param (promote to output) ---
    // 2 rates, single factor. pseudo is the pseudo-sqrt of the covariance (here a single
    // column of 0.10 per rate); flat displacements; unit taus; numeraire=2 (terminal), alive=0.
    Matrix pseudo(2, 1);
    pseudo[0][0] = 0.10; pseudo[1][0] = 0.10;
    std::vector<Spread> displacements(2, 0.0);
    std::vector<Time> taus(2, 1.0);
    LMMDriftCalculator calc(pseudo, displacements, taus, 2, 0);
    std::vector<Rate> fwds(2);
    fwds[0] = 0.04; fwds[1] = 0.05;
    std::vector<Real> drifts(2, 0.0);
    calc.compute(fwds, drifts);
    printVec("drifts:", drifts);

    return 0;
}
