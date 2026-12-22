package com.moneyday.moneyday

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Handler
import android.os.Looper
import androidx.core.app.NotificationCompat

/**
 * What the app says the moment a bank message arrives.
 *
 * The old web app felt instant because something was always listening. Nothing
 * listens now: the receiver is woken by the message itself, and this notice is
 * posted from inside it, before Flutter has started - so the phone shows
 * "a bank message arrived" in the same second it did. The same notification is
 * updated when the row is written, and taken away a few seconds later.
 *
 * It is a notification, not a service: nothing keeps running between messages.
 */
object SmsNotice {
    private const val CHANNEL = "moneyday_sms_v1"
    private const val ID = 4720

    /** Whether the phone is in Arabic, for the receiver's own wording. */
    fun arabicFor(context: Context): Boolean = arabic()

    private fun arabic(): Boolean =
        java.util.Locale.getDefault().language == "ar"

    private fun channel(context: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager =
            context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (manager.getNotificationChannel(CHANNEL) != null) return
        manager.createNotificationChannel(
            NotificationChannel(
                CHANNEL,
                if (arabic()) "رسايل البنك" else "Bank messages",
                NotificationManager.IMPORTANCE_DEFAULT
            ).apply {
                setSound(null, null)
                enableVibration(false)
                setShowBadge(true)
            }
        )
    }

    /**
     * Whether the app's own lock is set on this phone.
     *
     * Read from the app's own stored settings: the lock is a passcode kept on
     * the device, and this notice has to know about it before it prints an
     * amount on a locked screen.
     */
    fun locked(context: Context): Boolean = try {
        val raw = context
            .getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
            .getString("money-tracker.lock.v1", "") ?: ""
        raw.contains("\"on\":true")
    } catch (e: Throwable) {
        false
    }

    /** Posts or replaces the notice. The same id, so it updates in place. */
    fun show(context: Context, title: String, text: String) {
        channel(context)
        val open = PendingIntent.getActivity(
            context,
            2,
            Intent(context, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP),
            PendingIntent.FLAG_IMMUTABLE,
        )
        val n = NotificationCompat.Builder(context, CHANNEL)
            .setSmallIcon(R.drawable.ic_stat_moneyday)
            .setLargeIcon(
                android.graphics.BitmapFactory.decodeResource(
                    context.resources,
                    R.mipmap.ic_launcher,
                )
            )
            .setContentTitle(title)
            .setContentText(text)
            // A batch is several lines: one per transaction, amount and
            // account. Collapsed into one line it read as a single amount.
            .setStyle(NotificationCompat.BigTextStyle().bigText(text))
            .setColor(0xFF3F68E8.toInt())
            .setColorized(false)
            .setOnlyAlertOnce(true)
            .setAutoCancel(true)
            .setContentIntent(open)
            .setCategory(NotificationCompat.CATEGORY_MESSAGE)
            .setPriority(NotificationCompat.PRIORITY_DEFAULT)
            .apply {
                // With the app locked, the amount and the account are the
                // things the lock exists to hide: the lock screen shows the
                // count and nothing else, and the detail is there when he
                // opens it. A notification that printed the figures would
                // defeat the passcode without ever asking for it.
                if (locked(context)) {
                    setVisibility(NotificationCompat.VISIBILITY_PRIVATE)
                    setPublicVersion(
                        NotificationCompat.Builder(context, CHANNEL)
                            .setSmallIcon(R.drawable.ic_stat_moneyday)
                            .setContentTitle(title)
                            .setContentText(text.substringBefore('\n'))
                            .setColor(0xFF3F68E8.toInt())
                            .setOnlyAlertOnce(true)
                            .build()
                    )
                }
            }
            .build()
        val manager =
            context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        manager.notify(ID, n)
    }

    /** Takes the notice away a few seconds after the row is written. */
    fun dismissSoon(context: Context, afterMs: Long = 6000) {
        val app = context.applicationContext
        Handler(Looper.getMainLooper()).postDelayed({
            val manager =
                app.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            manager.cancel(ID)
        }, afterMs)
    }
}
