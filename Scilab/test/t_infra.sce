// infra/utility batch: exercise the Scilab-callable surface of the six infra modules
// (types/null/tuple/tracing/timeseries/timebasket) against the loaded QuantLib slice,
// cross-checked value-for-value against native QuantLib (test/golden_infra.cpp, linked
// against the SAME Homebrew QuantLib that build.sh links the backend against).
//
// What this proves about the infra modules under SWIGSCILAB:
//   * null.i      : nullInt()/nullDouble() are bound GLOBAL free-function gateways that
//                   return the QuantLib::Null<int>/<double> sentinels.
//   * timeseries.i: RealTimeSeries (TimeSeries<Real>) is a usable date->Real container --
//                   built from a list(...) of Date objects + a [values] row vector via the
//                   %extend ctor; NAMED accessors size()/empty()/firstDate()/lastDate()/
//                   values() bind (firstDate/lastDate return Date objects, compared via
//                   .serialNumber()).  (dates() is an unsupported vector<Date> RETURN ->
//                   erroring stub, so it is NOT exercised here.)
//                   IntervalPrice(open,close,high,low) binds with open()/close()/high()/
//                   low()/value(Type); the Type enum constants are the loader globals
//                   IntervalPrice_Open/_Close/_High/_Low.
//   * timebasket.i: TimeBasket is a usable date->amount container -- built from a
//                   list(...) of Date objects + an [amounts] row via the (vector<Date>,
//                   vector<Real>) ctor; size() binds.  (rebin() returns TimeBasket BY
//                   VALUE and is not registered as an OO method -> not exercised.)
//   * tracing.i   : enableTracing()/disableTracing() are bound global gateways; called
//                   here purely to prove they exist + are safe to call (no value).
//   * types.i / tuple.i: no user-callable surface (scalar typedefs / uninstantiated
//                   std::tuple templates) -- nothing to call.
//
// Inputs (identical to golden_infra.cpp):
//   TimeSeries dates  = {2020-01-15, 2020-02-15, 2020-03-15}   values = {1.5,2.5,3.5}
//   IntervalPrice     = open=10 close=11 high=12 low=9
//   TimeBasket dates  = {2021-06-15, 2021-12-15}   amounts = {100.0, 200.0}

exec(get_absolute_file_path("t_infra.sce") + "../out/loader.sce", -1);

mprintf("RESULT-BEGIN\n");

// --- null.i : Null<T> sentinels (global free-function gateways) ---------------------
mprintf("nullInt=%d\n", nullInt());
mprintf("nullDouble=%.6f\n", nullDouble());

// --- timeseries.i : RealTimeSeries (TimeSeries<Real>) -------------------------------
d1 = new_Date(15, 1, 2020);
d2 = new_Date(15, 2, 2020);
d3 = new_Date(15, 3, 2020);
ts = new_RealTimeSeries(list(d1, d2, d3), [1.5 2.5 3.5]);   // %extend (dates, values) ctor
mprintf("ts.size=%d\n", ts.size());
mprintf("ts.empty=%d\n", ts.empty());
mprintf("ts.firstDate=%d\n", ts.firstDate().serialNumber());  // Date-object return
mprintf("ts.lastDate=%d\n",  ts.lastDate().serialNumber());
tsv = ts.values();                                            // vector<Real> return
s = "ts.values:";
for k = 1:length(tsv)
    s = s + sprintf(" %.6f", tsv(k));
end
mprintf("%s\n", s);

// --- timeseries.i : IntervalPrice OHLC ----------------------------------------------
ip = new_IntervalPrice(10.0, 11.0, 12.0, 9.0);   // (open, close, high, low)
mprintf("ip.open=%.6f\n",  ip.open());
mprintf("ip.close=%.6f\n", ip.close());
mprintf("ip.high=%.6f\n",  ip.high());
mprintf("ip.low=%.6f\n",   ip.low());
mprintf("ip.value(High)=%.6f\n", ip.value(IntervalPrice_High));  // enum const from loader

// --- timebasket.i : TimeBasket ------------------------------------------------------
b1 = new_Date(15, 6, 2021);
b2 = new_Date(15, 12, 2021);
tb = new_TimeBasket(list(b1, b2), [100.0 200.0]);   // (dates, amounts) ctor
mprintf("tb.size=%d\n", tb.size());

// --- tracing.i : toggles are bound + safe to call (prove they exist) ----------------
enableTracing();
disableTracing();

mprintf("RESULT-END\n");
