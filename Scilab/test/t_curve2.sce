// Phase-2b-2: build the three INTERPOLATED yield curves (ZeroCurve / DiscountCurve /
// ForwardCurve) directly from a Scilab list(...) of Date objects + a [values] row +
// a DayCounter, from Scilab 2026 against the generated libsciquantlib.  This exercises
// the new "vecvalobj" backend capability: the curve ctors take
//   (const std::vector<Date>&, const std::vector<Rate|DiscountFactor>&, const DayCounter&)
// where the std::vector<Date> arg arrives as a Scilab list of Date _EObj and is rebuilt
// by value in the ctor gateway.
//
// Every printed value is cross-checked against native QuantLib in test/golden_curve2.cpp
// (same Homebrew QuantLib 1.42.1).  Scenario: eval date 2023-06-15, Actual365Fixed,
// nodes at t0,+1y,+2y,+3y (serial+365k), queried at the +1y node and a ~1.5y mid-point.
//
// Golden (golden_curve2.cpp):
//   zc_zero_node=0.032000  zc_zero_mid=0.033496  zc_disc_node=0.968507  zc_disc_mid=0.951041
//   dc_disc_node=0.970000  dc_disc_mid=0.949844  dc_zero_mid=0.034336
//   fc_disc_node=0.967539  fc_disc_mid=0.950326  fc_fwd_mid=0.036000

exec(get_absolute_file_path("t_curve2.sce") + "../out/loader.sce", -1);
mprintf("RESULT-BEGIN\n");

Continuous = Compounding_Continuous; Annual = Frequency_Annual;

t0 = new_Date(15, 6, 2023);
Settings_instance().setEvaluationDate(t0);     // pin the global evaluation date
dc = new_Actual365Fixed();

s0 = t0.serialNumber();
d0 = new_Date(s0);          // t0
d1 = new_Date(s0 + 365);    // +1y  (a curve node)
d2 = new_Date(s0 + 730);    // +2y
d3 = new_Date(s0 + 1095);   // +3y
dates = list(d0, d1, d2, d3);

dNode = new_Date(s0 + 365); // exactly the +1y node
dMid  = new_Date(s0 + 547); // ~1.5y, between nodes 1 and 2

// --- ZeroCurve: dates + continuous/annual zero rates + dayCounter (vector<Date> ctor) ---
zc = new_ZeroCurve(dates, [0.030 0.032 0.035 0.037], dc);
mprintf("zc_zero_node=%.6f\n", zc.zeroRate(dNode, dc, Continuous, Annual).rate());
mprintf("zc_zero_mid=%.6f\n",  zc.zeroRate(dMid,  dc, Continuous, Annual).rate());
mprintf("zc_disc_node=%.6f\n", zc.discount(dNode));
mprintf("zc_disc_mid=%.6f\n",  zc.discount(dMid));

// --- DiscountCurve: dates + discount factors + dayCounter (vector<Date> ctor) ---
dcurve = new_DiscountCurve(dates, [1.0 0.97 0.93 0.88], dc);
mprintf("dc_disc_node=%.6f\n", dcurve.discount(dNode));
mprintf("dc_disc_mid=%.6f\n",  dcurve.discount(dMid));
mprintf("dc_zero_mid=%.6f\n",  dcurve.zeroRate(dMid, dc, Continuous, Annual).rate());

// --- ForwardCurve: dates + instantaneous forwards + dayCounter (vector<Date> ctor) ---
fc = new_ForwardCurve(dates, [0.030 0.033 0.036 0.038], dc);
mprintf("fc_disc_node=%.6f\n", fc.discount(dNode));
mprintf("fc_disc_mid=%.6f\n",  fc.discount(dMid));
mprintf("fc_fwd_mid=%.6f\n",   fc.forwardRate(dNode, dMid, dc, Continuous, Annual).rate());

mprintf("RESULT-END\n");
