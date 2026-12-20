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
        // The broadcast's own window, used properly: the write happens on a
        // background thread and the receiver reports back when it is done. No
        // service, no notification, nothing left running afterwards.
        val pending = goAsync()
        Thread {
            try {
                SmsDrainer.drain(context.applicationContext)
            } catch (e: Throwable) {
                // The queue keeps it; the next open writes it.
            } finally {
                pending.finish()
            }
        }.start()
    }
}
