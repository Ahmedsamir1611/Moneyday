package com.moneyday.moneyday

import android.app.job.JobInfo
import android.app.job.JobParameters
import android.app.job.JobScheduler
import android.app.job.JobService
import android.content.ComponentName
import android.content.Context
import android.os.Build

/**
 * The write that did not fit inside the broadcast.
 *
 * A broadcast receiver is given about ten seconds, and starting a Flutter
 * engine, getting a session and pushing a row to the account does not always
 * fit in that on a phone that manages background work aggressively. When it
 * does not, the message stayed on disk and nothing retried it until he opened
 * the app - which is exactly what he saw: the message at 2:20, the row at 2:24,
 * and a notification that only appeared once the app was on screen.
 *
 * This job is the retry, and it runs outside the broadcast's window. It is
 * scheduled on every message, not only after a failure, because a job that
 * finds an empty queue costs nothing: the queue is taken atomically, so the two
 * paths cannot both write the same message.
 */
class SmsDrainJob : JobService() {
    override fun onStartJob(params: JobParameters?): Boolean {
        Thread {
            var outcome = ""
            try {
                SmsDrainer.drain(applicationContext)
                outcome = SmsQueue.outcome(applicationContext)
            } catch (e: Throwable) {
                // The queue keeps it; the next open writes it.
            } finally {
                if (outcome.isNotEmpty()) {
                    SmsNotice.show(
                        applicationContext,
                        if (SmsNotice.arabicFor(applicationContext)) "رسالة بنك" else "Bank message",
                        outcome,
                    )
                }
                params?.let { jobFinished(it, false) }
            }
        }.start()
        // Still working: the system must not consider this job done.
        return true
    }

    override fun onStopJob(params: JobParameters?): Boolean = true

    companion object {
        private const val ID = 4021

        /** Asks for the write to run now, outside the broadcast's window. */
        fun schedule(context: Context) {
            try {
                val scheduler =
                    context.getSystemService(Context.JOB_SCHEDULER_SERVICE) as JobScheduler
                val builder = JobInfo.Builder(
                    ID,
                    ComponentName(context, SmsDrainJob::class.java),
                )
                    .setMinimumLatency(0)
                    .setOverrideDeadline(1000)
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                    // A message that just arrived is user-visible work.
                    builder.setExpedited(true)
                }
                scheduler.schedule(builder.build())
            } catch (e: Throwable) {
                // A phone that refuses the job still has the queue on disk.
            }
        }
    }
}
