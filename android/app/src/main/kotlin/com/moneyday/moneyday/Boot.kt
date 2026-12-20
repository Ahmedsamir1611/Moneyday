package com.moneyday.moneyday

import android.content.Context
import android.os.Build
import android.os.Process
import android.os.SystemClock
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit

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

    /**
     * The app's saved values, read off the phone's own file on a background
     * thread while the engine is still coming up.
     *
     * `SharedPreferences.getInstance()` in Dart reads this same file, and on
     * this app the file also holds the ledger - so the first call cost 69-77ms
     * on the launch path. Here it costs nothing that the user waits for: the
     * read starts in `onCreate` and the engine takes longer than the read does.
     */
    @Volatile
    private var prefsSnapshot: Map<String, Any?>? = null
    private val prefsReady = CountDownLatch(1)

    fun startPrefsRead(context: Context) {
        val worker = Thread {
            try {
                val all = context
                    .getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
                    .all
                val copy = HashMap<String, Any?>(all.size)
                for ((key, value) in all) copy[key] = value
                prefsSnapshot = copy
            } catch (_: Throwable) {
                // A file that cannot be read is the same as no file: Dart then
                // reads it itself, the way it always did.
            } finally {
                prefsReady.countDown()
            }
        }
        worker.name = "moneyday-boot-prefs"
        worker.isDaemon = true
        worker.start()
    }

    /** The values, waiting at most [timeoutMs] for the read to finish. */
    fun prefs(timeoutMs: Long): Map<String, Any?>? {
        try {
            prefsReady.await(timeoutMs, TimeUnit.MILLISECONDS)
        } catch (_: Throwable) {
        }
        return prefsSnapshot
    }

    /** Everything above, plus what the clock reads right now. */
    fun marks(): Map<String, Any?> = mapOf(
        "processStart" to (if (processStartMs > 0L) processStartMs else activityCreateMs),
        "activityCreate" to activityCreateMs,
        "engineAttached" to engineAttachedMs,
        "now" to SystemClock.uptimeMillis(),
        "prefs" to (prefs(1500L) ?: emptyMap<String, Any?>()),
    )
}
