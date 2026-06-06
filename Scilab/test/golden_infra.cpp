// C++ golden for the infra/utility batch (types/null/tracing/timeseries/timebasket).
// Linked against the SAME Homebrew QuantLib 1.42.x that
// quantlib-swig/Scilab/build.sh links the Scilab backend against
// (/opt/homebrew/lib/libQuantLib.dylib).
//
// Mirrors test/t_infra.sce EXACTLY (same inputs, same printed quantities, same
// formatting) so every value printed by the Scilab smoke test can be diffed against
// the genuine QuantLib computation.  No value in t_infra.sce is pinned by hand;
// each one is produced here and copied into expected/t_infra.out.
//
// Surface exercised (the Scilab-callable subset of the six infra modules):
//   * null.i      : nullInt() / nullDouble()  (QuantLib::Null<int>/<double> sentinels)
//   * timeseries.i: RealTimeSeries  (TimeSeries<Real>) built from (dates, values):
//                     size() / firstDate() / lastDate() (compared by serialNumber()) /
//                     values() / empty()  -- dates() is an unsupported vector<Date>
//                     RETURN (stub) so it is NOT exercised.
//                   IntervalPrice(open,close,high,low): open()/close()/high()/low()/
//                     value(Type)  (Type enum constants IntervalPrice_Open..Low).
//   * timebasket.i: TimeBasket built from (dates, amounts): size().
//   * tracing.i   : enableTracing()/disableTracing() are called from Scilab purely to
//                   prove they are bound + safe to call; they print nothing here.
//   * types.i / tuple.i: no user-callable surface (typedefs / uninstantiated templates).
//
// Scenario inputs (identical to t_infra.sce):
//   TimeSeries dates  = {2020-01-15, 2020-02-15, 2020-03-15}  (d/m/y)
//   TimeSeries values = {1.5, 2.5, 3.5}
//   IntervalPrice     = open=10, close=11, high=12, low=9
//   TimeBasket dates  = {2021-06-15, 2021-12-15}   amounts = {100.0, 200.0}
#include <ql/quantlib.hpp>
#include <iostream>
#include <iomanip>
#include <vector>

using namespace QuantLib;

int main() {
    std::cout << std::fixed << std::setprecision(6);
    std::cout << "RESULT-BEGIN\n";

    // --- null.i : Null<T> sentinels -------------------------------------------------
    // The Scilab nullInt()/nullDouble() free functions just return these sentinels.
    std::cout << "nullInt=" << Null<int>() << "\n";
    std::cout << "nullDouble=" << Null<double>() << "\n";

    // --- timeseries.i : RealTimeSeries (TimeSeries<Real>) ---------------------------
    std::vector<Date> tsDates = {
        Date(15, January, 2020),
        Date(15, February, 2020),
        Date(15, March, 2020)
    };
    std::vector<Real> tsValues = {1.5, 2.5, 3.5};
    TimeSeries<Real> ts(tsDates.begin(), tsDates.end(), tsValues.begin());

    std::cout << "ts.size=" << ts.size() << "\n";
    std::cout << "ts.empty=" << (ts.empty() ? 1 : 0) << "\n";
    std::cout << "ts.firstDate=" << ts.firstDate().serialNumber() << "\n";
    std::cout << "ts.lastDate=" << ts.lastDate().serialNumber() << "\n";
    {
        std::vector<Real> v = ts.values();
        std::cout << "ts.values:";
        for (Size i = 0; i < v.size(); ++i)
            std::cout << " " << v[i];
        std::cout << "\n";
    }

    // --- timeseries.i : IntervalPrice OHLC ------------------------------------------
    IntervalPrice ip(10.0, 11.0, 12.0, 9.0);  // (open, close, high, low)
    std::cout << "ip.open=" << ip.open() << "\n";
    std::cout << "ip.close=" << ip.close() << "\n";
    std::cout << "ip.high=" << ip.high() << "\n";
    std::cout << "ip.low=" << ip.low() << "\n";
    std::cout << "ip.value(High)=" << ip.value(IntervalPrice::High) << "\n";

    // --- timebasket.i : TimeBasket --------------------------------------------------
    std::vector<Date> tbDates = { Date(15, June, 2021), Date(15, December, 2021) };
    std::vector<Real> tbAmounts = { 100.0, 200.0 };
    TimeBasket tb(tbDates, tbAmounts);
    std::cout << "tb.size=" << tb.size() << "\n";

    std::cout << "RESULT-END\n";
    return 0;
}
