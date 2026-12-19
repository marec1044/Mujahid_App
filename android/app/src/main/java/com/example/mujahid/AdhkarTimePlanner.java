package com.example.mujahid;

import java.util.Calendar;

/** Pure wall-clock calculations shared by the alarm receiver and JVM checks. */
public final class AdhkarTimePlanner {
    public static boolean preserveDue(boolean reconcile, long savedDue, long now) {
        return reconcile && savedDue > now;
    }
    public static boolean active(int current, int start, int end) {
        return start == end || (start < end ? current >= start && current < end : current >= start || current < end);
    }
    public static long nextGeneral(Calendar now, int interval, int start, int end) {
        Calendar next = (Calendar) now.clone();
        if (active(now.get(Calendar.HOUR_OF_DAY) * 60 + now.get(Calendar.MINUTE), start, end)) {
            next.add(Calendar.MINUTE, interval);
        }
        while (!active(next.get(Calendar.HOUR_OF_DAY) * 60 + next.get(Calendar.MINUTE), start, end)) {
            next.add(Calendar.MINUTE, 1);
            next.set(Calendar.SECOND, 0);
            next.set(Calendar.MILLISECOND, 0);
        }
        return next.getTimeInMillis();
    }
    public static long nextDaily(Calendar now, int minute) {
        Calendar next = (Calendar) now.clone();
        next.set(Calendar.HOUR_OF_DAY, minute / 60);
        next.set(Calendar.MINUTE, minute % 60);
        next.set(Calendar.SECOND, 0);
        next.set(Calendar.MILLISECOND, 0);
        if (next.getTimeInMillis() <= now.getTimeInMillis()) next.add(Calendar.DAY_OF_YEAR, 1);
        return next.getTimeInMillis();
    }
}
