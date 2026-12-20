package com.moneyday.moneyday

import android.content.Context
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor

/**
 * Writes the messages the receiver parked, with no service and no notification.
 *
 * The phone already wakes the app for SMS_RECEIVED - that broadcast is one of
 * the explicit exceptions to the implicit-broadcast limits - so nothing has to
 * sit running between messages. The receiver parks the message on disk and
 * calls this; the app's own Dart entrypoint does the writing, so the rules stay
 * in one place.
 *
 * If the process is killed before this finishes, the message is still on disk
 * and the app writes it the next time it opens. Nothing is lost, and nothing
 * runs in the background when there is nothing to do.
 */
object SmsDrainer {
    const val ENTRYPOINT = "smsBackgroundMain"

    /** Runs the app's entrypoint once. Returns when it has finished or failed. */
    fun drain(context: Context) {
        val loader = FlutterInjector.instance().flutterLoader()
        loader.startInitialization(context)
        loader.ensureInitializationComplete(context, null)
        val engine = FlutterEngine(context)
        engine.dartExecutor.executeDartEntrypoint(
            DartExecutor.DartEntrypoint(loader.findAppBundlePath(), ENTRYPOINT)
        )
    }
}
