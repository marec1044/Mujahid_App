package com.example.mujahid;
import java.util.Calendar;
import java.util.TimeZone;
public final class AdhkarTimePlannerCheck {
    static Calendar at(int hour, int minute) {
        Calendar c = Calendar.getInstance(TimeZone.getTimeZone("Africa/Cairo"));
        c.clear(); c.set(2026, Calendar.DECEMBER, 19, hour, minute); return c;
    }
    static void check(boolean value) { if (!value) throw new AssertionError(); }
    public static void main(String[] args) {
        for (int interval : new int[]{10,30,90}) {
            Calendar now = at(12,0);
            check(AdhkarTimePlanner.nextGeneral(now, interval,360,1320)-now.getTimeInMillis()==interval*60000L);
        }
        check(AdhkarTimePlanner.active(360,360,1320));
        check(!AdhkarTimePlanner.active(1320,360,1320));
        check(AdhkarTimePlanner.active(1380,1320,360));
        check(AdhkarTimePlanner.active(120,1320,360));
        check(!AdhkarTimePlanner.active(360,1320,360));
        check(AdhkarTimePlanner.nextGeneral(at(5,50),90,360,420)==at(6,0).getTimeInMillis());
        Calendar tomorrow = at(6,0); tomorrow.add(Calendar.DATE,1);
        check(AdhkarTimePlanner.nextGeneral(at(21,55),10,360,1320)==tomorrow.getTimeInMillis());
        Calendar morning = at(6,30); morning.add(Calendar.DATE,1);
        check(AdhkarTimePlanner.nextDaily(at(6,30),390)==morning.getTimeInMillis());
        check(AdhkarTimePlanner.nextDaily(at(6,30),1290)==at(21,30).getTimeInMillis());
        check(AdhkarTimePlanner.preserveDue(true, 200, 100));
        check(!AdhkarTimePlanner.preserveDue(true, 100, 200));
        check(!AdhkarTimePlanner.preserveDue(false, 200, 100));
        System.out.println("Adhkar planner checks passed");
    }
}
