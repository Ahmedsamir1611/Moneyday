package com.moneyday.moneyday

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject

/**
 * Messages that arrived while the app was not running.
 *
 * The receiver cannot write into the ledger: the rules about what may be
 * written - the one-time codes that are never kept, the senders he allowed,
 * the messages it could not read - live in Dart, in one place. So the receiver
 * parks each message here and the service hands the queue to the same ingest
 * the review screen uses.
 *
 * The queue is bounded: a phone that receives hundreds of messages while the
 * app is dead must not turn into an unbounded blob of text.
 */
object SmsQueue {
    private const val KEY = "moneyday.sms.queue.v1"
    private const val LIMIT = 200

    @Synchronized
    fun append(context: Context, address: String, body: String, at: Long) {
        val prefs = context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
        val current = read(prefs)
        current.put(
            JSONObject()
                .put("address", address)
                .put("body", body)
                .put("date", at)
        )
        while (current.length() > LIMIT) current.remove(0)
        prefs.edit().putString(KEY, current.toString()).apply()
    }

    /** What is waiting, without taking it. */
    @Synchronized
    fun peek(context: Context): String {
        val prefs = context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
        return read(prefs).toString()
    }

    /** Drops what was waiting, after it has been written. */
    @Synchronized
    fun clear(context: Context) {
        context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
            .edit().putString(KEY, "[]").apply()
    }

    @Synchronized
    fun take(context: Context): String {
        val prefs = context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
        val all = read(prefs)
        prefs.edit().putString(KEY, "[]").apply()
        return all.toString()
    }

    /**
     * Marks that the phone handed this app a message.
     *
     * Written before anything else in the receiver runs, so the page can tell
     * "the broadcast never arrived" from "it arrived and the write failed".
     * Without it the two look identical from the phone: nothing in the ledger.
     */
    fun entered(context: Context) {
        val prefs = context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
        val count = prefs.getLong("moneyday.sms.receiver.count", 0L) + 1L
        prefs.edit()
            .putLong("moneyday.sms.receiver.count", count)
            .putLong("moneyday.sms.receiver.at", System.currentTimeMillis())
            .apply()
    }

    /** When the phone last handed a message over, and how many it has ever. */
    fun enteredAt(context: Context): Long =
        context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
            .getLong("moneyday.sms.receiver.at", 0L)

    fun enteredCount(context: Context): Long =
        context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
            .getLong("moneyday.sms.receiver.count", 0L)

    /** What the last write decided, for the notification: set by Dart. */
    fun outcome(context: Context): String =
        context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
            .getString("moneyday.sms.outcome", "") ?: ""

    @Synchronized
    fun size(context: Context): Int {
        val prefs = context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
        return read(prefs).length()
    }

    private fun read(prefs: android.content.SharedPreferences): JSONArray {
        val raw = prefs.getString(KEY, null) ?: return JSONArray()
        return try {
            JSONArray(raw)
        } catch (e: Throwable) {
            JSONArray()
        }
    }
}
