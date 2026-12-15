package com.moneyday.moneyday

import android.Manifest
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * The phone side of the automation page: whether the app may read messages,
 * asking for that permission, and reading the ones from the senders he picked.
 *
 * Only SMS is read. Nothing here decides what a message means; it hands the
 * sender, body and time to Dart, and the rules about what may be written and
 * what must never be stored live there, in one place.
 */
class MainActivity : FlutterActivity() {

    private val channelName = "moneyday/sms"
    private val requestCode = 7301
    private var pendingResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName).setMethodCallHandler { call, result ->
            when (call.method) {
                "permission" -> result.success(hasPermission())
                "request" -> requestPermission(result)
                "read" -> {
                    val senders = call.argument<List<String>>("senders") ?: emptyList()
                    val since = call.argument<Long>("since") ?: 0L
                    val limit = call.argument<Int>("limit") ?: 200
                    result.success(read(senders, since, limit))
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun hasPermission(): Boolean =
        ContextCompat.checkSelfPermission(this, Manifest.permission.READ_SMS) == PackageManager.PERMISSION_GRANTED

    private fun requestPermission(result: MethodChannel.Result) {
        if (hasPermission()) {
            result.success(true)
            return
        }
        if (pendingResult != null) {
            result.error("busy", "A permission request is already open.", null)
            return
        }
        pendingResult = result
        ActivityCompat.requestPermissions(this, arrayOf(Manifest.permission.READ_SMS), requestCode)
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != this.requestCode) return
        val granted = grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED
        pendingResult?.success(granted)
        pendingResult = null
    }

    /** Reads the inbox for the given sender addresses, newest first. */
    private fun read(senders: List<String>, since: Long, limit: Int): List<Map<String, Any?>> {
        val out = ArrayList<Map<String, Any?>>()
        if (!hasPermission()) return out
        val wanted = senders.map { it.trim().uppercase() }.filter { it.isNotEmpty() }
        val uri = Uri.parse("content://sms/inbox")
        val projection = arrayOf("address", "body", "date")
        val selection = if (since > 0) "date > ?" else null
        val selectionArgs = if (since > 0) arrayOf(since.toString()) else null
        contentResolver.query(uri, projection, selection, selectionArgs, "date DESC")?.use { c ->
            val addressIdx = c.getColumnIndex("address")
            val bodyIdx = c.getColumnIndex("body")
            val dateIdx = c.getColumnIndex("date")
            while (c.moveToNext() && out.size < limit) {
                val address = if (addressIdx >= 0) c.getString(addressIdx) ?: "" else ""
                if (wanted.isNotEmpty() && wanted.none { address.uppercase().contains(it) }) continue
                out.add(
                    mapOf(
                        "address" to address,
                        "body" to (if (bodyIdx >= 0) c.getString(bodyIdx) ?: "" else ""),
                        "date" to (if (dateIdx >= 0) c.getLong(dateIdx) else 0L),
                    )
                )
            }
        }
        return out
    }
}
