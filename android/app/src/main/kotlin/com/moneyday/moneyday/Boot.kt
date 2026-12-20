package com.moneyday.moneyday

import android.os.Build
import android.os.Process
import android.os.SystemClock

/**
 * The phone's half of a cold start.
 *
 * Everything the app itself does is timed in Dart, but the app's clock only
 * starts when Dart runs - and the two seconds he sees happen before that: the
 * system creating the process, the activity, the engine, the plugins. Those are
 * timed here, on the phone's own monotonic clock, and handed to Dart once so
 * the table has one timeline instead of two.
 *
 * Nothing here changes what the app does; it only writes down when things
 * happened.
 */
object Boot {

    /**
     * The moment the system created this process, on the same clock as
     * [SystemClock.uptimeMillis]. API 24 is this app's minimum, so the fallback
     * is only for a device that reports nothing: the activity's own creation is
     * then the earliest mark there is.
     */
    val processStartMs: Long =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) Process.getStartUptimeMillis() else 0L

    /** When the activity was created: the window, the splash and its theme. */
    @Volatile
    var activityCreateMs: Long = 0L

    /** When the Flutter engine was attached and the plugins were registered. */
    @Volatile
    var engineAttachedMs: Long = 0L

    /** Everything above, plus what the clock reads right now. */
    fun marks(): Map<String, Any?> = mapOf(
        "processStart" to (if (processStartMs > 0L) processStartMs else activityCreateMs),
        "activityCreate" to activityCreateMs,
        "engineAttached" to engineAttachedMs,
        "now" to SystemClock.uptimeMillis(),
    )
}
