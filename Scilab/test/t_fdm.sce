// FDM operator-framework batch (fdm.i) + in-out-ref methods, exercised from Scilab 2026
// against the loaded QuantLib slice and cross-checked value-for-value against native
// QuantLib (test/golden_fdm.cpp, linked against the SAME Homebrew QuantLib that build.sh
// links the backend against).
//
// What this proves about the new backend capabilities:
//   * std::vector<unsigned int> METHOD RETURNS ("vecu"): FdmLinearOpLayout::dim()/spacing()
//     and FdmLinearOpIterator::coordinates() arrive as Scilab double row vectors.
//   * IN-OUT non-const container reference args (promote-to-output): LMMDriftCalculator::
//     compute(const std::vector<Rate>& fwds, std::vector<Real>& drifts) -- the non-const
//     drifts& out-param is returned as a Scilab row vector by the self-ful gateway
//     LMMDriftCalculator_compute(self, fwds).
//   * Fdm1dMesher::locations(): a std::vector<Real> ("vec") method return.
//
// Inputs (identical to golden_fdm.cpp):
//   Uniform1dMesher(0.0, 1.0, 5)                 FdmLinearOpLayout dim=[3 4]
//   FdmLinearOpIterator over [3 4]               LMMDriftCalculator(pseudo=[0.10;0.10],
//   displacements=[0 0], taus=[1 1], numeraire=2, alive=0) ; fwds=[0.04 0.05]
exec(get_absolute_file_path("t_fdm.sce") + "../out/loader.sce", -1);

// Print a Scilab row vector exactly like golden's printVec (space then "%.6f" each).
function s = fmtvec(tag, v)
    s = tag;
    for k = 1:length(v)
        s = s + sprintf(" %.6f", v(k));
    end
endfunction
// Print a vecu (unsigned-int) row vector like golden (space then integer each).
function s = fmtuvec(tag, v)
    s = tag;
    for k = 1:length(v)
        s = s + sprintf(" %d", v(k));
    end
endfunction

mprintf("RESULT-BEGIN\n");

// --- Fdm1dMesher: a uniform 1-D mesh; locations() is a vec (std::vector<Real>) return ---
mesher = new_Uniform1dMesher(0.0, 1.0, 5);
mprintf("mesher.size=%d\n", mesher.size());
mprintf("%s\n", fmtvec("locs:", mesher.locations()));

// --- FdmLinearOpLayout: std::vector<unsigned int> dim()/spacing() (vecu method returns) ---
layout = new_FdmLinearOpLayout([3 4]);
mprintf("layout.size=%d\n", layout.size());
mprintf("%s\n", fmtuvec("dim:",     layout.dim()));
mprintf("%s\n", fmtuvec("spacing:", layout.spacing()));

// --- FdmLinearOpIterator: coordinates() (vecu) + index() at the begin() iterator ---
it = layout.begin();                     // valobj return: FdmLinearOpIterator by value
mprintf("%s\n", fmtuvec("coords:", it.coordinates()));
mprintf("iter.index=%d\n", it.index());

// --- LMMDriftCalculator: in-out non-const std::vector<Real>& drifts -> Scilab output ----
// pseudo is a `const Matrix&` ctor arg (qlmatrix category) -> pass a PLAIN Scilab matrix,
// not a new_Matrix _EObj; [0.10;0.10] is the 2x1 pseudo-sqrt of covariance (single factor).
calc = new_LMMDriftCalculator([0.10; 0.10], [0 0], [1 1], 2, 0);
//   compute(const std::vector<Rate>& fwds, std::vector<Real>& drifts) : the drifts& out-
//   param is read as an input (here a zero-seeded length-2 vector) AND promoted to the
//   gateway's single output (a row vector).  compute() is overloaded ((LMMCurveState&,...)
//   vs (std::vector<Rate>&,...)), so the gateway arity-dispatches and the in-out arg is
//   supplied explicitly (a plain Scilab row vector) rather than omitted.
drifts = LMMDriftCalculator_compute(calc, [0.04 0.05], [0 0]);
mprintf("%s\n", fmtvec("drifts:", drifts));

mprintf("RESULT-END\n");
