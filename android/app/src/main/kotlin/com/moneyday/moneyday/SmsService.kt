package com.moneyday.moneyday

import android.content.Context
import android.os.Handler
import android.os.Looper
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit

/**
 * Writes the messages the receiver parked, with no service and no notification.
 *
 * The phone already wakes the app for SMS_RECEIVED - that broadcast is one of
 * the explicit exceptions to the implicit-broadcast limits - so nothing has to
 * sit running between messages. The receiver parks the message on disk and
 * calls this; the app's own Dart entrypoint does the writing, so the rules stay
 * in one place.
 *
 * Two things this engine must be given that the app's own engine gets from its
 * activity:
 *
 * 1. The `moneyday/sms` channel. The queue is on the phone's disk and needs no
 *    activity, but the channel was answered only by MainActivity, so in here
 *    `takeQueue` found nobody and the ingest wrote nothing: a bank message
 *    arrived, the phone said "recording", and the ledger never saw it.
 * 2. A finish line. Starting the entrypoint returns at once, so the receiver
 *    used to read the outcome before Dart had decided anything and end the
 *    broadcast. Dart now reports when it is done and this waits for it, inside
 *    the window a broadcast is given.
 *
 * If the process is killed before this finishes, the message is still on disk
 * and the app writes it the next time it opens. Nothing is lost, and nothing
 * runs in the background when there is nothing to do.
 */
object SmsDrainer {
    const val ENTRYPOINT = "smsBackgroundMain"
    private const val CHANNEL = "moneyday/sms"

    /** Inside the ten seconds a broadcast receiver is given to finish. */
    private const val WAIT_MS = 9000L

    /** Held while Dart runs: an engine with no reference is collected mid-write. */
    @Volatile
    private var engine: FlutterEngine? = null

    /** Runs the app's entrypoint once. Returns true when Dart said it was done. */
    fun drain(context: Context): Boolean {
        val app = context.applicationContext
        val done = CountDownLatch(1)
        val main = Handler(Looper.getMainLooper())
        main.post {
            try {
                val loader = FlutterInjector.instance().flutterLoader()
                loader.startInitialization(app)
                loader.ensureInitializationComplete(app, null)
                val created = FlutterEngine(app)
                engine = created
                MethodChannel(created.dartExecutor.binaryMessenger, CHANNEL)
                    .setMethodCallHandler { call, result ->
                        when (call.method) {
                            "takeQueue" -> result.success(SmsQueue.take(app))
                            "peekQueue" -> result.success(SmsQueue.peek(app))
                            "clearQueue" -> {
                                SmsQueue.clear(app)
                                result.success(true)
                            }
                            "queueSize" -> result.success(SmsQueue.size(app))
                            "setOutcome" -> {
                                val text = call.argument<String>("text") ?: ""
                                app.getSharedPreferences(
                                    "FlutterSharedPreferences",
                                    Context.MODE_PRIVATE,
                                ).edit().putString("moneyday.sms.outcome", text).apply()
                                result.success(true)
                            }
                            "serviceFinished" -> {
                                result.success(true)
                                done.countDown()
                            }
                            else -> result.notImplemented()
                        }
                    }
                created.dartExecutor.executeDartEntrypoint(
                    DartExecutor.DartEntrypoint(loader.findAppBundlePath(), ENTRYPOINT)
                )
            } catch (e: Throwable) {
                done.countDown()
            }
        }
        return try {
            done.await(WAIT_MS, TimeUnit.MILLISECONDS)
        } catch (e: Throwable) {
            false
        }
    }
}
