// Port of QuantLib-SWIG Python/test/test_fdm.py (FdmTest) to the Scilab OO binding.
// Carries the SAME expected values as upstream.  This is the FDM operator-framework
// surface (fdm.i): meshers, the linear-op layout/iterator, mesher composites, the
// concrete FDM operators (apply()), Dirichlet boundary conditions, inner-value
// calculators, the BSM risk-neutral-density calculator, the Ornstein-Uhlenbeck PDE
// engine, and the 1-D backward solver (Fdm1DimSolver / FdmHeston variance mesher).
//
// Binding adaptations (Python -> Scilab-OO), all value-preserving:
//  * Array <-> Scilab row vector at the call boundary; ql.Array(v) is the row vector v,
//    ql.Array(n, x) is a constant row vector (we use zeros(1,n)/x).  Tuple returns such
//    as m.dim()==(2,2,3) are compared as the row vector [2 2 3].
//  * An in-out non-const Array& out-param (FdmDirichletBoundary::applyAfterApplying)
//    is reached through the self-ful free gateway FdmDirichletBoundary_applyAfterApplying
//    (self, x) -- the mutated array comes back as the single output row vector (same shape
//    as t_fdm.sce's LMMDriftCalculator_compute), because the method-call form would
//    arity-collide with the Real applyAfterApplying(Real,Real) overload.
//  * ql.Payoff.__call__ is Python-only (no operator() gateway in the slice).  Every
//    payoff here is a plain-vanilla call/put, so its value max(+-(S-K),0) is computed
//    directly in Scilab -- this is exactly the function the upstream payoff(S) evaluates.
//  * A vector-of-objects ctor arg is a Scilab list(...); an empty DividendSchedule and an
//    empty FdmBoundaryConditionSet are list().  vanillaComposite / FdmSolverDesc statics
//    take them that way.
//  * KNOWN binding bug avoided: never call <X>Handle.<pointee-method>(); we keep plain
//    scalars (s0, strike) instead of QuoteHandle.value(), and call discount() on the bare
//    YieldTermStructure object, not on a handle.
//
// Skipped upstream sub-tests (need an unbound director/callback or unbound template):
//  - testFdmLinearOpComposite          : ql.FdmLinearOpCompositeProxy (Python director).
//  - testFdmStepConditionCallBack      : ql.FdmStepConditionProxy (Python director).
//  - testFdmInnerValueCalculatorCallBack: ql.FdmInnerValueCalculatorProxy (Python director).
//  - testSparseLinearMatrixSolver      : ql.MatrixMultiplicationProxy/BiCGstab/GMRES (director).
//  - test1dMesher (cPoints variant)    : Concentrating1dMesher(.., list-of-tuple cPoints)
//                                        -- std::tuple<Real,Real,bool> is not bound here.
//  - testAmericanOptionPricing (proxy + leverage parts): FdmBackwardSolver needs the Python
//                                        OperatorProxy (director); FdmHestonSolver(..,
//                                        leverageFct=) needs a NULL FdmQuantoHelper positional
//                                        that the OO gateway cannot express.  The bound subset
//                                        (FdBlackScholesVanillaEngine NPV, Fdm1DimSolver
//                                        interpolateAt, FdmHestonLocalVolatilityVarianceMesher
//                                        volaEstimate) IS ported.

exec(get_absolute_file_path("p_fdm.sce") + "assert.sce", -1);
exec(get_absolute_file_path("p_fdm.sce") + "../../out/loader.sce", -1);
suite_reset();

mprintf("RESULT-BEGIN\n");

// whole-vector equality with Python-tuple semantics (length-sensitive)
function tf = veq(u, w)
    if length(u) <> length(w) then
        tf = %f;
    else
        tf = and(u == w);
    end
endfunction

dc   = new_Actual365Fixed();
Days  = TimeUnit_Days;
Years = TimeUnit_Years;

// ============================================================ test1dMesher
// Concentrating1dMesher(0,1,10): 10 equally-spaced nodes; location(i) == i/9.
m = new_Concentrating1dMesher(0, 1, 10);
assert_eq(m.size(), 10, "Concentrating1d.size==10");
for i = 0:9
    assert_close(m.location(i), i/9.0, 1e-14, "Concentrating1d.location(" + string(i) + ")");
end
// (cPoints list-of-tuple variant skipped -- std::tuple<Real,Real,bool> not bound)
// Predefined1dMesher([0,2,4]): exactly those node locations.
mp = new_Predefined1dMesher([0 2 4]);
assert_eq(mp.size(), 3, "Predefined1d.size==3");
assert_eq(mp.location(0), 0, "Predefined1d.location(0)==0");
assert_eq(mp.location(1), 2, "Predefined1d.location(1)==2");
assert_eq(mp.location(2), 4, "Predefined1d.location(2)==4");

// =================================================== testFdmLinearOpIterator
// FdmLinearOpIterator(dim,pos,idx) over [2,2,3]: increment walks coordinates, index++.
dim = [2 2 3];
opIter = new_FdmLinearOpIterator(dim, [0 0 0], 0);
assert_eq(opIter.index(), 0, "iter.index==0");
opIter.increment();
assert_eq(opIter.index(), 1, "iter.index==1 after inc");
assert_true(veq(opIter.coordinates(), [1 0 0]), "iter.coordinates==(1,0,0)");
opIter.increment();
assert_true(veq(opIter.coordinates(), [0 1 0]), "iter.coordinates==(0,1,0)");
opIter2 = new_FdmLinearOpIterator(dim, [0 0 0], 0);
assert_true(opIter.notEqual(opIter2), "iter.notEqual(fresh)==True");
assert_false(opIter.notEqual(opIter), "iter.notEqual(self)==False");

// ===================================================== testFdmLinearOpLayout
// FdmLinearOpLayout([2,2,3]): size, dim, spacing, index, neighbourhood, iter_neighbourhood.
lay = new_FdmLinearOpLayout([2 2 3]);
assert_eq(lay.size(), 2*2*3, "layout.size==12");
assert_true(veq(lay.dim(), [2 2 3]), "layout.dim==(2,2,3)");
assert_true(veq(lay.spacing(), [1 2 4]), "layout.spacing==(1,2,4)");
assert_eq(lay.index([0 1 2]), 10, "layout.index((0,1,2))==10");
assert_eq(lay.neighbourhood(lay.begin(), 0, 1), 1, "layout.neighbourhood(begin,0,1)==1");
assert_eq(lay.neighbourhood(lay.begin(), 2, 2), 8, "layout.neighbourhood(begin,2,2)==8");
assert_eq(lay.neighbourhood(lay.begin(), 0, 1, 2, 2), 9, "layout.neighbourhood(begin,0,1,2,2)==9");
nbIter = lay.iter_neighbourhood(lay.begin(), 0, 1);
oi = lay.begin();
oi.increment();
assert_false(oi.notEqual(nbIter), "iter_neighbourhood matches begin+1");

// ===================================================== testFdmMesherComposite
// FdmMesherComposite(m1,m2): two 1-D meshers; locations(dir) is a row vector (Array).
m1 = new_Concentrating1dMesher(0, 1, 2);
m2 = new_Uniform1dMesher(0, 2, 3);
mc = new_FdmMesherComposite(m1, m2);
assert_eq(size(FdmMesherComposite_getFdm1dMeshers(mc)), 2, "composite has 2 1d-meshers");
loc0 = mc.locations(0);
assert_eq(length(loc0), 6, "composite.locations(0) len==6");
assert_true(veq(round(loc0), [0 1 0 1 0 1]), "composite.locations(0) rounds to (0,1,0,1,0,1)");
loc1 = mc.locations(1);
assert_true(veq(round(loc1), [0 0 1 1 2 2]), "composite.locations(1) rounds to (0,0,1,1,2,2)");

// ===================================================== testFdmBlackScholesOp
// Linear Black-Scholes operator: apply() against the upstream-pinned response vector.
today = new_Date(1, 1, 2020);
Settings_instance().setEvaluationDate(today);
settle = today.plus(2);
rf  = new_FlatForward(settle, 0.05, dc);
exc = new_EuropeanExercise(new_Date(27, 12, 2020));
mat = dc.yearFraction(today, exc.lastDate());
strike = 110.0;
und = new_SimpleQuote(100.0);
vol = new_BlackConstantVol(settle, new_TARGET(), 0.10, dc);
dy  = new_FlatForward(settle, 0.05, dc);
bsproc = new_BlackScholesMertonProcess(new_QuoteHandle(und), ...
            new_YieldTermStructureHandle(dy), new_YieldTermStructureHandle(rf), ...
            new_BlackVolTermStructureHandle(vol));
bsmesher = new_FdmMesherComposite(new_FdmBlackScholesMesher(10, bsproc, mat, strike));
bsop = new_FdmBlackScholesOp(bsmesher, bsproc, strike);
assert_eq(bsop.size(), 1, "FdmBlackScholesOp.size==1");
bsop.setTime(0, 0.1);
xloc = bsmesher.locations(0);
c = max(exp(xloc) - strike, 0);     // PlainVanillaPayoff(Call, 110) at exp(x)
p = bsop.apply(c);
e = [0.0, 0.0, 0.0, 0.0, 0.0, 3.18353, 0.755402, -1.30583, -2.19881, -4.0271];
for i = 1:length(e)
    assert_close(e(i), p(i), 1e-5, "FdmBlackScholesOp.apply[" + string(i) + "]");
end

// ===================================================== testFdmFirstOrderOperator
// FirstDerivativeOp applied to sin == cos on a fine uniform mesh (4-dp upstream tol).
fmesher = new_Uniform1dMesher(0.0, %pi, 1000);
op1 = new_FirstDerivativeOp(0, new_FdmMesherComposite(fmesher));
l = fmesher.locations();
y1 = op1.apply(sin(l));
assert_true(max(abs(y1 - cos(l))) < 5e-5, "FirstDerivativeOp(sin) ~= cos (max err)");

// ==================================================== testFdmSecondOrderOperator
// SecondDerivativeOp applied to sin == -sin (4-dp upstream tol).
op2 = new_SecondDerivativeOp(0, new_FdmMesherComposite(fmesher));
xs = sin(fmesher.locations());
y2 = op2.apply(xs);
assert_true(max(abs(y2 + xs)) < 5e-5, "SecondDerivativeOp(sin) ~= -sin (max err)");

// ===================================================== testFdmBoundaryCondition
// Dirichlet upper boundary writes pi at the last node; the in-out Array& is returned.
mb = new_FdmMesherComposite(new_Uniform1dMesher(0.0, 1.0, 5));
b  = new_FdmDirichletBoundary(mb, %pi, 0, FdmBoundaryCondition_Upper);
nloc = length(mb.locations(0));
xb = FdmDirichletBoundary_applyAfterApplying(b, zeros(1, nloc));
assert_true(veq(xb, [0 0 0 0 %pi]), "Dirichlet upper -> [0,0,0,0,pi]");

// ==================================================== testFdmLogInnerValue
// FdmLogInnerValue(payoff,mesher,0).innerValue(iter,t) == payoff(exp(location(iter,0)))
// over every node of the layout.
ml = new_FdmMesherComposite(new_Uniform1dMesher(log(50), log(150), 11));
Kc = 100;
ivc = new_FdmLogInnerValue(new_PlainVanillaPayoff(Option_Call, Kc), ml, 0);
itr = ml.layout().begin();
while itr.notEqual(ml.layout().end())
    xn = exp(ml.location(itr, 0));
    assert_close(max(xn - Kc, 0), ivc.innerValue(itr, 1.0), 1e-12, "FdmLogInnerValue==payoff");
    itr.increment();
end

// ====================================================== testFdmZeroInnerValue
zit = new_FdmLinearOpIterator([1], [0], 0);
assert_close(new_FdmZeroInnerValue().innerValue(zit, 1.0), 0.0, 1e-14, "FdmZeroInnerValue==0");

// ======================================================== testBSMRNDCalculator
// Black-Scholes risk-neutral-density pdf vs the closed-form lognormal density (8-dp).
todayR = new_Date(15, 1, 2020);
Settings_instance().setEvaluationDate(todayR);
rr = 0.0; qq = 0.0; volr = 0.2; s0r = 100;
procR = new_BlackScholesMertonProcess( ...
    new_QuoteHandle(new_SimpleQuote(s0r)), ...
    new_YieldTermStructureHandle(new_FlatForward(todayR, qq, dc)), ...
    new_YieldTermStructureHandle(new_FlatForward(todayR, rr, dc)), ...
    new_BlackVolTermStructureHandle(new_BlackConstantVol(todayR, new_TARGET(), volr, dc)));
rnd = new_BSMRNDCalculator(procR);
tR = 1.2; xR = log(80.0);
muR = log(s0r) + (rr - qq - 0.5*volr*volr)*tR;
stdevR = volr*sqrt(tR);
expR = (1.0/(sqrt(2*%pi)*stdevR)) * exp(-0.5*((xR - muR)/stdevR)^2);
assert_close(rnd.pdf(xR, tR), expR, 1e-8, "BSMRNDCalculator.pdf ~= lognormal density");

// =================================================== testOrnsteinUhlenbeckVsBachelier
// FdOrnsteinUhlenbeckVanillaEngine put price vs the Bachelier formula (2-dp upstream).
todayO = new_Date(15, 1, 2020);
Settings_instance().setEvaluationDate(todayO);
rTS = new_FlatForward(todayO, 0.06, dc);
strikeO = 110.0;
matDateO = todayO.plus(new_Period(2, Years));
optO = new_VanillaOption(new_PlainVanillaPayoff(Option_Put, strikeO), new_EuropeanExercise(matDateO));
x0 = 100; sigmaO = 20.0; speedO = 5;
optO.setPricingEngine(new_FdOrnsteinUhlenbeckVanillaEngine( ...
    new_OrnsteinUhlenbeckProcess(speedO, sigmaO, x0, x0), rTS, 50));
calcO   = optO.NPV();
stdevO  = sqrt(sigmaO*sigmaO/(2*speedO));
discO   = rTS.discount(matDateO);            // bare YTS object (NOT a handle) -> safe
expO    = bachelierBlackFormula(Option_Put, strikeO, x0, stdevO, discO);
assert_close(calcO, expO, 5e-3, "FdOrnsteinUhlenbeck put ~= bachelierBlackFormula");

// ==================================== testAmericanOptionPricing (bound subset)
// Black-Scholes American put: the FdBlackScholesVanillaEngine NPV is the reference; we
// reproduce it via the 1-D backward solver Fdm1DimSolver.interpolateAt (2-dp upstream),
// and check the Heston local-vol variance mesher's vol estimate (5-dp upstream ~ 0.2).
xSteps = 100; tSteps = 25; dampSteps = 0;
todayA = new_Date(15, 1, 2020);
Settings_instance().setEvaluationDate(todayA);
rfA = new_YieldTermStructureHandle(new_FlatForward(todayA, 0.06, dc));
qA  = new_YieldTermStructureHandle(new_FlatForward(todayA, 0.02, dc));
strikeA = 110.0;
payoffA = new_PlainVanillaPayoff(Option_Put, strikeA);
matDateA = todayA.plus(new_Period(1, Years));
maturityA = dc.yearFraction(todayA, matDateA);
exerA = new_AmericanExercise(todayA, matDateA);
s0A = 100.0;
undA = new_QuoteHandle(new_SimpleQuote(s0A));
volA = new_BlackConstantVol(todayA, new_TARGET(), 0.20, dc);
procA = new_BlackScholesMertonProcess(undA, qA, rfA, new_BlackVolTermStructureHandle(volA));
optA = new_VanillaOption(payoffA, exerA);
// ctor order is (process, tGrid, xGrid, dampingSteps): tGrid=tSteps, xGrid=xSteps.
optA.setPricingEngine(new_FdBlackScholesVanillaEngine(procA, tSteps, xSteps, dampSteps));
expectedA = optA.NPV();
assert_true(expectedA > 0, "FdBlackScholesVanillaEngine NPV > 0");

equityMesher = new_FdmBlackScholesMesher(xSteps, procA, maturityA, strikeA);
mesherA = new_FdmMesherComposite(equityMesher);
ivcA = new_FdmLogInnerValue(payoffA, mesherA, 0);
// empty DividendSchedule == list(); empty FdmBoundaryConditionSet == list()
scA = FdmStepConditionComposite_vanillaComposite(list(), exerA, mesherA, ivcA, todayA, dc);
solverDescA = new_FdmSolverDesc(mesherA, list(), scA, ivcA, maturityA, tSteps, dampSteps);
opA = new_FdmBlackScholesOp(mesherA, procA, strikeA);
calcA = new_Fdm1DimSolver(solverDescA, FdmSchemeDesc_Douglas(), opA).interpolateAt(log(s0A));
assert_close(calcA, expectedA, 5e-3, "Fdm1DimSolver.interpolateAt ~= FdBS NPV");

// Heston local-volatility variance mesher: average vol estimate ~ 0.2 (sigma->0 Heston).
v0H = 0.4*0.4; kappaH = 1.0; thetaH = v0H; sigmaH = 1e-4; rhoH = 0.0;
hpA = new_HestonProcess(rfA, qA, undA, v0H, kappaH, thetaH, sigmaH, rhoH);
levA = new_LocalVolSurface(new_BlackVolTermStructureHandle( ...
        new_BlackConstantVol(todayA, new_TARGET(), 0.50, dc)), rfA, qA, undA);
vMesher = new_FdmHestonLocalVolatilityVarianceMesher(3, hpA, levA, maturityA);
assert_close(vMesher.volaEstimate(), 0.2, 1e-5, "FdmHestonLocalVolatilityVarianceMesher.volaEstimate ~= 0.2");
// (FdmHestonSolver(..,leverageFct=) skipped: needs a null FdmQuantoHelper positional that
//  the OO gateway can't express; FdmBackwardSolver+OperatorProxy skipped: Python director.)

suite_report("fdm");
mprintf("RESULT-END\n");
