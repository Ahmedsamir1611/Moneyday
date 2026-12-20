package com.moneyday.moneyday

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.Service
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.IBinder
import androidx.core.app.NotificationCompat
import androidx.core.content.ContextCompat
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor

/**
 * The reader that keeps working when the app is not on screen.
 *
 * A receiver is not enough: Android can kill a process the moment the broadcast
 * returns, and a message parked in the queue would sit there. A foreground
 * service is the only thing the system promises to keep, so this holds one
 * while there is something to write, and runs the app's own Dart entrypoint in
 * a headless engine so the writing goes through the same ingest the screens
 * use - not a second implementation that could disagree with it.
 *
 * The service stops itself when the queue is empty: a permanent notification
 * for a reader with nothing to read is noise, and the next message starts it
 * again.
 */
class SmsService : Service() {
    companion object {
        private const val CHANNEL = "moneyday_reader"
        private const val NOTIFICATION_ID = 4711
        const val ENTRYPOINT = "smsBackgroundMain"

        private const val ERROR_KEY = "moneyday.sms.serviceError"

        fun start(context: Context) {
            val intent = Intent(context, SmsService::class.java)
            try {
                ContextCompat.startForegroundService(context, intent)
                note(context, "")
            } catch (e: Throwable) {
                // Android 12+ refuses a foreground start from the background in
                // some states. The message is still in the queue, and the app
                // drains it the next time it opens, so this is not lost work -
                // but he is told the phone refused, in the phone's own words,
                // instead of the page showing a silent zero.
                note(context, e.javaClass.simpleName + ": " + (e.message ?: ""))
            }
        }

        /** Why the last start failed, or empty when it did not. */
        fun lastError(context: Context): String =
            context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
                .getString(ERROR_KEY, "") ?: ""

        private fun note(context: Context, why: String) {
            context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
                .edit().putString(ERROR_KEY, why).apply()
        }

        fun stop(context: Context) {
            context.stopService(Intent(context, SmsService::class.java))
        }
    }

    private var engine: FlutterEngine? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        startForeground(NOTIFICATION_ID, notification())
        if (engine != null) return START_NOT_STICKY
        val pending = SmsQueue.size(this)
        if (pending == 0) {
            stopSelf()
            return START_NOT_STICKY
        }
        try {
            val loader = FlutterInjector.instance().flutterLoader()
            loader.startInitialization(applicationContext)
            loader.ensureInitializationComplete(applicationContext, null)
            val created = FlutterEngine(applicationContext)
            created.dartExecutor.executeDartEntrypoint(
                DartExecutor.DartEntrypoint(loader.findAppBundlePath(), ENTRYPOINT)
            )
            engine = created
        } catch (e: Throwable) {
            // Without the engine the queue still waits, and the app drains it on
            // the next open. The reason is recorded so the page can show it.
            note(this, e.javaClass.simpleName + ": " + (e.message ?: ""))
            stopSelf()
        }
        return START_NOT_STICKY
    }

    /** Called by the Dart side when the queue has been written. */
    fun finished() {
        stopSelf()
    }

    override fun onDestroy() {
        engine?.destroy()
        engine = null
        super.onDestroy()
    }

    private fun notification(): Notification {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            if (manager.getNotificationChannel(CHANNEL) == null) {
                manager.createNotificationChannel(
                    NotificationChannel(
                        CHANNEL,
                        "Recording bank messages",
                        NotificationManager.IMPORTANCE_LOW
                    )
                )
            }
        }
        return NotificationCompat.Builder(this, CHANNEL)
            .setContentTitle("Moneyday")
            .setContentText("Recording a bank message")
            .setSmallIcon(android.R.drawable.ic_dialog_info)
            .setOngoing(true)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .build()
    }
}
