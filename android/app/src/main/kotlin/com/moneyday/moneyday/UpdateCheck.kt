package com.moneyday.moneyday

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.work.Constraints
import androidx.work.CoroutineWorker
import androidx.work.ExistingPeriodicWorkPolicy
import androidx.work.NetworkType
import androidx.work.OneTimeWorkRequestBuilder
import androidx.work.PeriodicWorkRequestBuilder
import androidx.work.WorkManager
import androidx.work.WorkerParameters
import java.net.HttpURLConnection
import java.net.URL
import java.util.concurrent.TimeUnit
import org.json.JSONArray

/**
 * The background half of the update notice.
 *
 * The app already reads the panel when it opens; this is what reaches him when
 * he has not opened it. Once every six hours Android wakes this worker, it asks
 * the panel's public `app_releases` table for the current row, and if that row
 * is a higher version code than the one installed - and he has not already been
 * told about that exact version - it posts one notification.
 *
 * Nothing here decides anything else. It cannot install, it cannot change what
 * the app shows, and a failed check is silence: no notification, no retry storm.
 */
class UpdateCheckWorker(context: Context, params: WorkerParameters) :
    CoroutineWorker(context, params) {

    companion object {
        const val CHANNEL_ID = "app-updates"
        const val WORK_NAME = "moneyday-update-check"
        private const val PREFS = "moneyday.updates"
        private const val KEY_TOLD = "notified_code"
        private const val KEY_TOLD_NAME = "notified_name"
        private const val API =
            "https://kgzwyfjllqduttngwheh.supabase.co/rest/v1/app_releases" +
                "?select=version_name,version_code,notes_en,notes_ar&is_current=eq.true" +
                "&order=version_code.desc&limit=1"
        private const val KEY =
            "sb_publishable_CNYNgvKBWVD7KD1OBhY4Ug_f56l9tdm"

        /// Called from the activity at start, and after the app is installed.
        /// KEEP, not REPLACE: a worker that has not run yet must not be pushed
        /// back by every launch.
        fun schedule(context: Context) {
            val constraints = Constraints.Builder()
                .setRequiredNetworkType(NetworkType.CONNECTED)
                .build()
            val periodic = PeriodicWorkRequestBuilder<UpdateCheckWorker>(6, TimeUnit.HOURS)
                .setConstraints(constraints)
                .build()
            WorkManager.getInstance(context).enqueueUniquePeriodicWork(
                WORK_NAME,
                ExistingPeriodicWorkPolicy.KEEP,
                periodic,
            )
        }

        /// One check now, for the moment the app opens.
        fun checkSoon(context: Context) {
            val once = OneTimeWorkRequestBuilder<UpdateCheckWorker>()
                .setConstraints(
                    Constraints.Builder().setRequiredNetworkType(NetworkType.CONNECTED).build()
                )
                .build()
            WorkManager.getInstance(context).enqueue(once)
        }

        /// The notification channel. Its own, not the reminders': he must be
        /// able to silence update notices without silencing a bill reminder.
        fun ensureChannel(context: Context) {
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
            val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            if (manager.getNotificationChannel(CHANNEL_ID) != null) return
            val channel = NotificationChannel(
                CHANNEL_ID,
                "تحديثات التطبيق · App updates",
                NotificationManager.IMPORTANCE_DEFAULT,
            ).apply {
                description = "A new version of Moneyday is ready to install."
            }
            manager.createNotificationChannel(channel)
        }

        private fun installedCode(context: Context): Long {
            return try {
                val info = context.packageManager.getPackageInfo(context.packageName, 0)
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                    info.longVersionCode
                } else {
                    @Suppress("DEPRECATION")
                    info.versionCode.toLong()
                }
            } catch (e: Throwable) {
                0L
            }
        }
    }

    override suspend fun doWork(): Result {
        return try {
            val body = fetch(API) ?: return Result.success()
            val rows = JSONArray(body)
            if (rows.length() == 0) return Result.success()
            val row = rows.getJSONObject(0)
            val code = row.optLong("version_code", 0L)
            val name = row.optString("version_name", "")
            if (code <= installedCode(applicationContext)) return Result.success()

            val prefs = applicationContext.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            if (prefs.getLong(KEY_TOLD, 0L) == code) return Result.success()

            post(name, code)
            prefs.edit().putLong(KEY_TOLD, code).putString(KEY_TOLD_NAME, name).apply()
            Result.success()
        } catch (e: Throwable) {
            // No signal, a panel that is down, a schema that is not there yet:
            // all of them mean "nothing to say", never a notification about a
            // failure. WorkManager retries the next period on its own.
            Result.success()
        }
    }

    private fun fetch(url: String): String? {
        val conn = URL(url).openConnection() as HttpURLConnection
        return try {
            conn.connectTimeout = 15000
            conn.readTimeout = 15000
            conn.setRequestProperty("apikey", KEY)
            conn.setRequestProperty("Authorization", "Bearer " + KEY)
            conn.setRequestProperty("Accept", "application/json")
            if (conn.responseCode != 200) return null
            conn.inputStream.bufferedReader().use { it.readText() }
        } finally {
            conn.disconnect()
        }
    }

    private fun post(name: String, code: Long) {
        ensureChannel(applicationContext)
        if (Build.VERSION.SDK_INT >= 33) {
            val granted = androidx.core.content.ContextCompat.checkSelfPermission(
                applicationContext,
                "android.permission.POST_NOTIFICATIONS",
            ) == PackageManager.PERMISSION_GRANTED
            // Without the grant the notification is dropped by Android. That is
            // his choice, and it is not worth a second prompt from a worker.
            if (!granted) return
        }
        val open = Intent(applicationContext, MainActivity::class.java).apply {
            putExtra(MainActivity.EXTRA_OPEN_UPDATE, true)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
        }
        val pending = PendingIntent.getActivity(
            applicationContext,
            4201,
            open,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val notif = NotificationCompat.Builder(applicationContext, CHANNEL_ID)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle("تحديث جديد لموني داي · A new Moneyday build")
            .setContentText("$name · اضغط للتحديث · Tap to update")
            .setPriority(NotificationCompat.PRIORITY_DEFAULT)
            .setAutoCancel(true)
            .setContentIntent(pending)
            .build()
        NotificationManagerCompat.from(applicationContext).notify(4201, notif)
    }
}
