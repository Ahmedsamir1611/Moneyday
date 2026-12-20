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

        /** The notification's own stop button. */
        const val ACTION_STOP = "com.moneyday.moneyday.STOP_READER"

        /**
         * Whether the reader is supposed to be running. Written by the app when
         * he turns automation on or off, and read by the boot receiver: without
         * it a phone that restarted would either stay silent or wake a service
         * he had turned off.
         */
        private const val ARMED_KEY = "moneyday.sms.armed"

        fun isArmed(context: Context): Boolean =
            prefs(context).getBoolean(ARMED_KEY, false)

        fun setArmed(context: Context, armed: Boolean) {
            prefs(context).edit().putBoolean(ARMED_KEY, armed).apply()
        }

        /** Whether the service is up right now, for the page to print. */
        @Volatile
        var running: Boolean = false
            private set

        private fun prefs(context: Context) =
            context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)

        private const val ERROR_KEY = "moneyday.sms.serviceError"

        fun start(context: Context) {
            setArmed(context, true)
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
            setArmed(context, false)
            context.stopService(Intent(context, SmsService::class.java))
        }
    }

    private var engine: FlutterEngine? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        // The notification's stop button: he turned automation off, so the
        // reader stops and does not come back on its own.
        if (intent?.action == ACTION_STOP) {
            setArmed(this, false)
            stopSelf()
            return START_NOT_STICKY
        }
        startForeground(NOTIFICATION_ID, notification())
        running = true
        // The service now stays up for as long as automation is on: it is what
        // keeps the process alive between messages, so a message is written the
        // moment it arrives instead of waiting for a cold start.
        val pending = SmsQueue.size(this)
        if (engine != null || pending == 0) {
            if (pending == 0) note(this, "")
            return START_STICKY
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
        }
        return START_STICKY
    }

    /**
     * Called by the Dart side when the queue has been written. The engine is
     * torn down (a second Flutter engine has no business living for nothing)
     * but the service stays: the next message starts a fresh one, and the
     * process it lives in is already warm.
     */
    fun finished() {
        engine?.destroy()
        engine = null
    }

    override fun onDestroy() {
        running = false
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
            .setContentText(
                if (java.util.Locale.getDefault().language == "ar")
                    "بيراقب رسايل البنك"
                else "Watching your bank messages"
            )
            .setSmallIcon(android.R.drawable.ic_dialog_info)
            .setOngoing(true)
            .setSilent(true)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .addAction(
                0,
                if (java.util.Locale.getDefault().language == "ar")
                    "وقّف الأتمتة"
                else "Stop automation",
                android.app.PendingIntent.getService(
                    this,
                    1,
                    Intent(this, SmsService::class.java).setAction(ACTION_STOP),
                    android.app.PendingIntent.FLAG_IMMUTABLE,
                ),
            )
            .build()
    }
}
