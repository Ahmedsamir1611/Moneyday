package com.moneyday.moneyday

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.SystemClock
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * The phone side of the things Dart cannot do itself: the start-up marks, the
 * notifications, the file chooser and attachments, the ledger's lock, and the
 * in-app update. Every rule about what a value means lives in Dart; this file
 * hands over the raw facts.
 *
 * It used to hold the message reader as well. That feature was removed from
 * the app on 22 December, and this file kept the channel that walked the SMS
 * inbox for it; it is gone now, and so is the permission that made it possible.
 */
class MainActivity : FlutterFragmentActivity() {

    private val bootChannel = "moneyday/boot"
    private val notifyChannel = "moneyday/notify"
    private val filesChannel = "moneyday/files"
    private val pickCode = 7302
    private val imageCode = 7303
    private var pendingPick: MethodChannel.Result? = null
    private var pendingImage: MethodChannel.Result? = null
    private var pendingImageScope = "local"

    override fun onCreate(savedInstanceState: android.os.Bundle?) {
        // The earliest moment this app owns: the window, the splash and its
        // theme are already on their way by the time Dart exists.
        Boot.activityCreateMs = SystemClock.uptimeMillis()
        // Started before anything else the activity does, so the read runs
        // under the engine's own start-up instead of after it.
        Boot.startPrefsRead(applicationContext)
        super.onCreate(savedInstanceState)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        Boot.engineAttachedMs = SystemClock.uptimeMillis()
        super.configureFlutterEngine(flutterEngine)
        // The startup table's phone half: process, activity, engine, first
        // frame. Read once at the top of `main()` and again after the frame.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, bootChannel).setMethodCallHandler { call, result ->
            when (call.method) {
                "marks" -> result.success(Boot.marks())
                else -> result.notImplemented()
            }
        }
        // Choosing a file: the phone's own document chooser, so a CSV he saved
        // anywhere - Downloads, Drive, a share - can be read without pasting.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, filesChannel).setMethodCallHandler { call, result ->
            when (call.method) {
                "pickText" -> pickText(result)
                "pickImage" -> {
                    pendingImageScope = safeScope(call.argument<String>("scope"))
                    pickImage(result)
                }
                "readAttachment" -> {
                    val key = call.argument<String>("key") ?: ""
                    result.success(readAttachment(key, safeScope(call.argument<String>("scope"))))
                }
                "deleteAttachment" -> {
                    val key = call.argument<String>("key") ?: ""
                    result.success(deleteAttachment(key, safeScope(call.argument<String>("scope"))))
                }
                // A picture opened over the page, saved into his own pictures.
                // Null means it landed; a sentence means the phone refused it.
                "saveImage" -> result.success(saveImage(call.argument<ByteArray>("bytes")))
                else -> result.notImplemented()
            }
        }
        // In-app updates: the three facts only the phone knows - its own
        // signing certificate, the certificate inside a downloaded APK, and
        // whether this build may install packages at all - plus the handoff to
        // Android's installer. The decision to install lives in Dart; nothing
        // here downloads or decides anything.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, updateChannel).setMethodCallHandler { call, result ->
            when (call.method) {
                "device" -> result.success(deviceLabel())
                "installedSignature" -> result.success(installedSignature())
                "archiveSignature" -> result.success(archiveSignature(call.argument<String>("path") ?: ""))
                "canInstall" -> result.success(
                    Build.VERSION.SDK_INT < Build.VERSION_CODES.O || packageManager.canRequestPackageInstalls()
                )
                "requestInstallPermission" -> result.success(openUnknownSources())
                "install" -> result.success(installApk(call.argument<String>("path") ?: ""))
                else -> result.notImplemented()
            }
        }
        // The ledger's lock. The rows on the phone are sealed with a key in the
        // Android Keystore; this channel is the only way in or out of it.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, secureChannel).setMethodCallHandler { call, result ->
            val account = call.argument<String>("account") ?: ""
            when (call.method) {
                "seal" -> result.success(SecureVault.seal(account, call.argument<String>("value") ?: ""))
                "open" -> result.success(SecureVault.open(account, call.argument<String>("value") ?: ""))
                "selfTest" -> result.success(SecureVault.selfTest(account))
                "hasKey" -> result.success(SecureVault.hasKey(account))
                else -> result.notImplemented()
            }
        }
        // Notifications: what the app is allowed to do, whether Android will
        // still show the prompt, and the way to the system page when it will
        // not. The reminder button needs all three to never be a dead control.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, notifyChannel).setMethodCallHandler { call, result ->
            when (call.method) {
                "state" -> result.success(notificationState())
                "openSettings" -> {
                    openNotificationSettings()
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
    }

    private val secureChannel = "moneyday/secure"
    private val updateChannel = "moneyday/update"

    /// What the panel shows in its Users table. The phone's own words for
    /// itself, so a build that misbehaves on one model can be found there.
    private fun deviceLabel(): String =
        Build.MANUFACTURER.replaceFirstChar { it.uppercase() } + " " + Build.MODEL +
            ", Android " + Build.VERSION.RELEASE

    /// The certificate this installed app was signed with, as a SHA-256 digest.
    /// It is the only thing that makes an update an update: Android refuses a
    /// package with a different certificate, so the APK is checked against this
    /// before the installer is ever opened.
    private fun installedSignature(): String {
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                val info = packageManager.getPackageInfo(packageName, PackageManager.GET_SIGNING_CERTIFICATES)
                certDigest(info.signingInfo?.apkContentsSigners?.firstOrNull())
            } else {
                @Suppress("DEPRECATION")
                val info = packageManager.getPackageInfo(packageName, PackageManager.GET_SIGNATURES)
                @Suppress("DEPRECATION")
                certDigest(info.signatures?.firstOrNull())
            }
        } catch (e: Throwable) {
            ""
        }
    }

    /// The certificate inside a downloaded APK, read without installing it.
    /// PackageManager refuses a file it cannot parse, which is itself the
    /// answer: an unreadable APK has no certificate to match.
    private fun archiveSignature(path: String): String {
        if (path.isEmpty()) return ""
        return try {
            val info = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                packageManager.getPackageArchiveInfo(path, PackageManager.GET_SIGNING_CERTIFICATES)
            } else {
                @Suppress("DEPRECATION")
                packageManager.getPackageArchiveInfo(path, PackageManager.GET_SIGNATURES)
            }
            if (info == null) return ""
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                certDigest(info.signingInfo?.apkContentsSigners?.firstOrNull())
            } else {
                @Suppress("DEPRECATION")
                certDigest(info.signatures?.firstOrNull())
            }
        } catch (e: Throwable) {
            ""
        }
    }

    private fun certDigest(sig: android.content.pm.Signature?): String {
        if (sig == null) return ""
        val md = java.security.MessageDigest.getInstance("SHA-256")
        return md.digest(sig.toByteArray()).joinToString("") { String.format("%02x", it) }
    }

    /// The one-time grant that lets this app hand Android an installer. On
    /// Android 8 and later it is a per-app switch, and the system page for it
    /// is the only place it can be turned on.
    private fun openUnknownSources(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return true
        if (packageManager.canRequestPackageInstalls()) return true
        return try {
            startActivity(
                android.content.Intent(android.provider.Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES)
                    .setData(Uri.fromParts("package", packageName, null))
                    .addFlags(android.content.Intent.FLAG_ACTIVITY_NEW_TASK)
            )
            false
        } catch (e: Throwable) {
            false
        }
    }

    /// Hands the verified file to Android's own installer through a content URI
    /// the installer is allowed to read. Nothing here installs silently: the
    /// system asks him, which is the behaviour a money app should have.
    private fun installApk(path: String): String {
        return try {
            val file = java.io.File(path)
            if (!file.exists() || file.length() == 0L) return "missing"
            val uri = androidx.core.content.FileProvider.getUriForFile(
                this,
                packageName + ".fileprovider",
                file,
            )
            val intent = android.content.Intent(android.content.Intent.ACTION_VIEW).apply {
                setDataAndType(uri, "application/vnd.android.package-archive")
                addFlags(android.content.Intent.FLAG_GRANT_READ_URI_PERMISSION)
                addFlags(android.content.Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            startActivity(intent)
            "started"
        } catch (e: Throwable) {
            e.javaClass.simpleName + ": " + (e.message ?: "")
        }
    }

    private fun notificationState(): Map<String, Any?> {
        val granted = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            ContextCompat.checkSelfPermission(this, Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED
        } else {
            androidx.core.app.NotificationManagerCompat.from(this).areNotificationsEnabled()
        }
        val canAsk = Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU ||
            ActivityCompat.shouldShowRequestPermissionRationale(this, Manifest.permission.POST_NOTIFICATIONS)
        return mapOf("granted" to granted, "canAsk" to canAsk, "sdk" to Build.VERSION.SDK_INT)
    }

    private fun openNotificationSettings() {
        val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            android.content.Intent(android.provider.Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                .putExtra(android.provider.Settings.EXTRA_APP_PACKAGE, packageName)
        } else {
            android.content.Intent(android.provider.Settings.ACTION_APPLICATION_DETAILS_SETTINGS)
                .setData(Uri.fromParts("package", packageName, null))
        }
        intent.addFlags(android.content.Intent.FLAG_ACTIVITY_NEW_TASK)
        startActivity(intent)
    }

    /// Opens the system document chooser. CSV first, then any text, and no
    /// restriction at all as a last resort: some file managers report a generic
    /// type for a .csv, and refusing those would be the app's fault, not his.
    private fun pickText(result: MethodChannel.Result) {
        if (pendingPick != null) {
            result.error("busy", "A file chooser is already open.", null)
            return
        }
        pendingPick = result
        val intent = android.content.Intent(android.content.Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(android.content.Intent.CATEGORY_OPENABLE)
            type = "*/*"
            putExtra(
                android.content.Intent.EXTRA_MIME_TYPES,
                arrayOf(
                    "text/csv",
                    "text/comma-separated-values",
                    "text/plain",
                    "application/csv",
                    "application/vnd.ms-excel",
                ),
            )
        }
        try {
            startActivityForResult(intent, pickCode)
        } catch (e: Throwable) {
            pendingPick = null
            result.success(mapOf("error" to (e.javaClass.simpleName + ": " + (e.message ?: ""))))
        }
    }

    /// The picture store: one JPEG per key, in the app's own folder, and inside
    /// it one folder per account. The document only ever holds the key, so a
    /// picture never lands in the ledger - and the key only reaches a screen
    /// from the account that owns it, so the folder is what makes the picture
    /// invisible to the next account on the phone.
    private fun attachmentsRoot(): java.io.File = java.io.File(filesDir, "attachments")

    private fun attachmentsDir(scope: String): java.io.File {
        val dir = java.io.File(attachmentsRoot(), scope)
        if (!dir.exists()) dir.mkdirs()
        return dir
    }

    /// One account's folder name. Letters, digits, dashes and underscores only,
    /// so a scope that arrives from Dart can never name a path outside the
    /// store; anything else reads the phone's own folder, which is where a
    /// guest and every picture taken before the store was split lives.
    private fun safeScope(scope: String?): String {
        if (scope == null || scope.isEmpty() || scope.length > 40) return "local"
        for (c in scope) {
            if (!(c.isLetterOrDigit() || c == '-' || c == '_')) return "local"
        }
        return scope
    }

    /// A key is generated here and is only ever made of hex digits, so a key
    /// that arrives from Dart can never name a path outside this folder.
    private fun safeKey(key: String): String? {
        if (key.isEmpty() || key.length > 40) return null
        for (c in key) {
            if (!(c.isLetterOrDigit())) return null
        }
        return key
    }

    /// A picture is stored as WebP now and as JPEG by every build before it.
    /// Both are read, in that order, so a picture he already has keeps opening.
    private val kPictureExts = listOf("webp", "jpg")

    private fun pictureIn(dir: java.io.File, k: String): java.io.File? {
        for (ext in kPictureExts) {
            val f = java.io.File(dir, "$k.$ext")
            if (f.exists()) return f
        }
        return null
    }

    private fun readAttachment(key: String, scope: String): Any? {
        val k = safeKey(key) ?: return null
        return try {
            val ownDir = attachmentsDir(scope)
            val own = pictureIn(ownDir, k)
            if (own != null) return own.readBytes()
            // A picture taken before the store was split by account, or one
            // added before this phone signed in. It is copied into this
            // account's folder and read from there, so a picture he already
            // has never disappears on him.
            for (dir in listOf(attachmentsRoot(), attachmentsDir("local"))) {
                val f = pictureIn(dir, k) ?: continue
                if (f.canonicalPath == java.io.File(ownDir, f.name).canonicalPath) continue
                val bytes = f.readBytes()
                java.io.File(ownDir, f.name).writeBytes(bytes)
                return bytes
            }
            null
        } catch (e: Throwable) {
            null
        }
    }

    /// Removes the picture from this account's folder and from the older
    /// folders it may have been copied out of, so a removal he asked for is
    /// never undone by a stale copy.
    private fun deleteAttachment(key: String, scope: String): Boolean {
        val k = safeKey(key) ?: return false
        return try {
            var gone = false
            for (dir in listOf(attachmentsDir(scope), attachmentsRoot(), attachmentsDir("local"))) {
                for (ext in kPictureExts) {
                    val f = java.io.File(dir, "$k.$ext")
                    if (f.exists()) gone = f.delete() || gone
                }
            }
            gone
        } catch (e: Throwable) {
            false
        }
    }

    /// Writes a picture into the phone's own pictures folder and returns null,
    /// or the reason it could not. On Android 10 and later the file goes in
    /// through MediaStore, so no storage permission is asked for and the
    /// picture shows up in the gallery like any other.
    private fun saveImage(bytes: ByteArray?): String? {
        if (bytes == null || bytes.isEmpty()) return "The picture is empty."
        val stamp = java.text.SimpleDateFormat("yyyyMMdd-HHmmss", java.util.Locale.US)
            .format(java.util.Date())
        val name = "moneyday-$stamp.webp"
        return try {
            if (android.os.Build.VERSION.SDK_INT >= 29) {
                val values = android.content.ContentValues().apply {
                    put(android.provider.MediaStore.Images.Media.DISPLAY_NAME, name)
                    put(android.provider.MediaStore.Images.Media.MIME_TYPE, "image/webp")
                    put(
                        android.provider.MediaStore.Images.Media.RELATIVE_PATH,
                        android.os.Environment.DIRECTORY_PICTURES + "/Moneyday",
                    )
                    put(android.provider.MediaStore.Images.Media.IS_PENDING, 1)
                }
                val uri = contentResolver.insert(
                    android.provider.MediaStore.Images.Media.EXTERNAL_CONTENT_URI,
                    values,
                ) ?: return "The pictures folder refused the file."
                contentResolver.openOutputStream(uri)?.use { it.write(bytes) }
                    ?: return "The picture could not be written."
                values.clear()
                values.put(android.provider.MediaStore.Images.Media.IS_PENDING, 0)
                contentResolver.update(uri, values, null, null)
                null
            } else {
                val dir = java.io.File(
                    getExternalFilesDir(android.os.Environment.DIRECTORY_PICTURES),
                    "Moneyday",
                )
                dir.mkdirs()
                java.io.File(dir, name).writeBytes(bytes)
                null
            }
        } catch (e: Throwable) {
            e.javaClass.simpleName + ": " + (e.message ?: "")
        }
    }

    /// Shrinks to a longest side of 1200 and hands back a JPEG, the same limit
    /// the web app applies before it stores a picture. Decoding is done twice:
    /// once for the bounds so a 12-megapixel photo is not held whole, then at
    /// the sample size that gets it close.
    private fun decodeScaled(raw: ByteArray, maxSide: Int): android.graphics.Bitmap? {
        val bounds = android.graphics.BitmapFactory.Options()
        bounds.inJustDecodeBounds = true
        android.graphics.BitmapFactory.decodeByteArray(raw, 0, raw.size, bounds)
        if (bounds.outWidth <= 0 || bounds.outHeight <= 0) return null
        var sample = 1
        while (bounds.outWidth / (sample * 2) >= maxSide || bounds.outHeight / (sample * 2) >= maxSide) {
            sample *= 2
        }
        val opts = android.graphics.BitmapFactory.Options()
        opts.inSampleSize = sample
        val decoded = android.graphics.BitmapFactory.decodeByteArray(raw, 0, raw.size, opts) ?: return null
        val longest = kotlin.math.max(decoded.width, decoded.height)
        if (longest <= maxSide) return decoded
        val scale = maxSide.toFloat() / longest.toFloat()
        val w = kotlin.math.max(1, (decoded.width * scale).toInt())
        val h = kotlin.math.max(1, (decoded.height * scale).toInt())
        val scaled = android.graphics.Bitmap.createScaledBitmap(decoded, w, h, true)
        if (scaled !== decoded) decoded.recycle()
        return scaled
    }

    private fun pickImage(result: MethodChannel.Result) {
        if (pendingImage != null) {
            result.error("busy", "A picture chooser is already open.", null)
            return
        }
        pendingImage = result
        val intent = android.content.Intent(android.content.Intent.ACTION_GET_CONTENT).apply {
            addCategory(android.content.Intent.CATEGORY_OPENABLE)
            type = "image/*"
        }
        try {
            startActivityForResult(intent, imageCode)
        } catch (e: Throwable) {
            pendingImage = null
            result.success(mapOf("error" to (e.javaClass.simpleName + ": " + (e.message ?: ""))))
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: android.content.Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == imageCode) {
            val pending = pendingImage
            pendingImage = null
            if (pending == null) return
            if (resultCode != android.app.Activity.RESULT_OK) {
                pending.success(mapOf("cancelled" to true))
                return
            }
            val uri = data?.data
            if (uri == null) {
                pending.success(mapOf("error" to "The chooser returned no picture."))
                return
            }
            try {
                val raw = contentResolver.openInputStream(uri)?.use { it.readBytes() }
                    ?: throw IllegalStateException("The picture could not be opened.")
                // A receipt is read at a glance, not printed: 1400 on the long
                // side is more than the row ever draws. WebP at 80 is roughly a
                // third of the JPEG this used to write, which is the difference
                // between an upload that finishes and one that crawls.
                val bmp = decodeScaled(raw, 1400)
                    ?: return pending.success(mapOf("error" to "That file is not a picture the app can read."))
                val out = java.io.ByteArrayOutputStream()
                val webp = if (android.os.Build.VERSION.SDK_INT >= 30) {
                    android.graphics.Bitmap.CompressFormat.WEBP_LOSSY
                } else {
                    @Suppress("DEPRECATION")
                    android.graphics.Bitmap.CompressFormat.WEBP
                }
                bmp.compress(webp, 80, out)
                val bytes = out.toByteArray()
                val key = "p" + java.util.UUID.randomUUID().toString().replace("-", "").take(12)
                java.io.File(attachmentsDir(pendingImageScope), "$key.webp").writeBytes(bytes)
                pending.success(mapOf("key" to key, "w" to bmp.width, "h" to bmp.height, "bytes" to bytes.size))
            } catch (e: Throwable) {
                pending.success(mapOf("error" to (e.javaClass.simpleName + ": " + (e.message ?: ""))))
            }
            return
        }
        if (requestCode != pickCode) return
        val pending = pendingPick
        pendingPick = null
        if (pending == null) return
        if (resultCode != android.app.Activity.RESULT_OK) {
            pending.success(mapOf("cancelled" to true))
            return
        }
        val uri: Uri? = data?.data
        if (uri == null) {
            pending.success(mapOf("error" to "The chooser returned no file."))
            return
        }
        try {
            val name = queryName(uri)
            val bytes = contentResolver.openInputStream(uri)?.use { it.readBytes() }
                ?: throw IllegalStateException("The file could not be opened.")
            // A file saved by a spreadsheet often starts with a byte-order mark;
            // left in place it becomes part of the first column's name and the
            // header stops matching.
            var text = String(bytes, Charsets.UTF_8)
            if (text.startsWith("\uFEFF")) text = text.substring(1)
            pending.success(mapOf("name" to name, "text" to text))
        } catch (e: Throwable) {
            pending.success(mapOf("error" to (e.javaClass.simpleName + ": " + (e.message ?: ""))))
        }
    }

    private fun queryName(uri: Uri): String {
        try {
            contentResolver.query(uri, arrayOf(android.provider.OpenableColumns.DISPLAY_NAME), null, null, null)?.use { c ->
                if (c.moveToFirst()) {
                    val i = c.getColumnIndex(android.provider.OpenableColumns.DISPLAY_NAME)
                    if (i >= 0) return c.getString(i) ?: "file.csv"
                }
            }
        } catch (_: Throwable) {
            // A provider that will not answer still gives us the file itself.
        }
        return uri.lastPathSegment ?: "file.csv"
    }
}
