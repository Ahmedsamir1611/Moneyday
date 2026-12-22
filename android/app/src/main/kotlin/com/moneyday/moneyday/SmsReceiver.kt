package com.moneyday.moneyday

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.provider.Telephony

/**
 * A message arrived while the app was closed.
 *
 * The receiver does one thing: park the message in the queue and wake the
 * service, which is the only place that can run Dart. It never decides what a
 * message means - that is the ingest's job, and there is exactly one of it.
 */
class SmsReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != Telephony.Sms.Intents.SMS_RECEIVED_ACTION) return
        // Counted first, before anything that can throw: the page has to be
        // able to say whether the phone ever handed a message over.
        try {
            SmsQueue.entered(context)
        } catch (e: Throwable) {
        }
        val parts = try {
            Telephony.Sms.Intents.getMessagesFromIntent(intent)
        } catch (e: Throwable) {
            return
        }
        if (parts == null || parts.isEmpty()) return

        // A long message arrives in pieces with the same timestamp and sender.
        // Joined here, so the reader sees one message and not four fragments.
        val byKey = LinkedHashMap<String, StringBuilder>()
        var at = 0L
        for (part in parts) {
            val address = part.displayOriginatingAddress ?: part.originatingAddress ?: continue
            val key = "$address|${part.timestampMillis}"
            byKey.getOrPut(key) { StringBuilder() }.append(part.displayMessageBody ?: "")
            at = part.timestampMillis
        }
        if (byKey.isEmpty()) return
        // On disk before anything else: if the process dies mid-way the message
        // is still there, and the app writes it when it next opens.
        for ((key, body) in byKey) {
            val address = key.substringBefore('|')
            SmsQueue.append(context, address, body.toString(), at)
        }
        // He sees it in the same second it arrived: posted from here, before
        // Flutter has started. The same notification is updated when the row is
        // written, and taken away a few seconds later.
        // No amount here on purpose. Two messages arrive as two broadcasts and
        // update the same notification, so naming one amount made a batch look
        // like a single transaction of that size; the amount belongs in the
        // line that knows how many were written.
        SmsNotice.show(
            context,
            if (SmsNotice.arabicFor(context)) "رسالة بنك" else "Bank message",
            if (SmsNotice.arabicFor(context)) "بيتسجل دلوقتي" else "Recording now",
        )
        // The broadcast's own window, used properly: the write happens on a
        // background thread and the receiver reports back when it is done. No
        // service, no notification, nothing left running afterwards.
        // The retry is scheduled before the fast path is tried, so a phone that
        // kills this receiver mid-write still has a job that finishes it.
        SmsDrainJob.schedule(context)
        val pending = goAsync()
        Thread {
            var outcome = ""
            try {
                // Waits for Dart to finish, so what it decided is on disk before
                // this reads it. Starting the entrypoint used to return at once
                // and the outcome was read from an empty file.
                SmsDrainer.drain(context.applicationContext)
                outcome = SmsQueue.outcome(context)
            } catch (e: Throwable) {
                // The queue keeps it; the next open writes it.
            } finally {
                if (outcome.isNotEmpty()) {
                    SmsNotice.show(
                        context,
                        if (SmsNotice.arabicFor(context)) "رسالة بنك" else "Bank message",
                        outcome,
                    )
                }
                // It stays in the shade until he taps it. Taking it away six
                // seconds later is why "it was recorded" was never seen: the
                // only proof of the write deleted itself.
                pending.finish()
            }
        }.start()
    }
}
