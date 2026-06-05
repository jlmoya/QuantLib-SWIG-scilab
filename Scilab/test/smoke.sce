exec(get_absolute_file_path("smoke.sce") + "../out/loader.sce", -1);
mprintf("RESULT-BEGIN\n");
d = new_Date(15, 5, 2026);              // Date(day, month-int, year) — wrapped class
mprintf("type=%d\n", type(d));          // 17 = external object (mlist)
mprintf("serial=%d\n", d.serialNumber());   // a serial number (integer)
q = new_SimpleQuote(100.0);
mprintf("quote=%.1f\n", q.value());     // 100.0
mprintf("RESULT-END\n");
