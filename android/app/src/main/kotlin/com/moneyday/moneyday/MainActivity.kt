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
 * The phone side of the automation page: whether the app may read messages,
 * asking for that permission, and reading the ones from the senders he picked.
 *
 * Only SMS is read. Nothing here decides what a message means; it hands the
 * sender, body and time to Dart, and the rules about what may be written and
 * what must never be stored live there, in one place.
 */
class MainActivity : FlutterFragmentActivity() {

    private val channelName = "moneyday/sms"
    private val bootChannel = "moneyday/boot"
    private val notifyChannel = "moneyday/notify"
    private val filesChannel = "moneyday/files"
    private val requestCode = 7301
    private val pickCode = 7302
    private val imageCode = 7303
    private var pendingResult: MethodChannel.Result? = null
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
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName).setMethodCallHandler { call, result ->
            when (call.method) {
                "permission" -> result.success(hasPermission())
                "request" -> requestPermission(result)
                "openSettings" -> {
                    // The permission page for this app, for when the prompt will
                    // not come back. Same shape as the notification one.
                    val intent = android.content.Intent(android.provider.Settings.ACTION_APPLICATION_DETAILS_SETTINGS)
                        .setData(Uri.fromParts("package", packageName, null))
                        .addFlags(android.content.Intent.FLAG_ACTIVITY_NEW_TASK)
                    startActivity(intent)
                    result.success(true)
                }
                "read" -> {
                    // Dart sends a number that fits in 32 bits as an int and a
                    // bigger one as a long. Asking for a fixed type threw a cast
                    // error on the platform thread for every read with no date
                    // bound - which is the read the page runs - so the page was
                    // told the call failed and blamed it on the permission.
                    // Numbers are read as numbers and converted here.
                    try {
                        val senders = (call.argument<List<*>>("senders") ?: emptyList<Any?>())
                            .mapNotNull { it as? String }
                        val since = (call.argument<Any?>("since") as? Number)?.toLong() ?: 0L
                        val limit = (call.argument<Any?>("limit") as? Number)?.toInt() ?: 200
                        result.success(read(senders, since, limit))
                    } catch (e: Throwable) {
                        result.success(
                            mapOf(
                                "messages" to emptyList<Map<String, Any?>>(),
                                "scanned" to 0,
                                "skippedSender" to 0,
                                "permission" to hasPermission(),
                                "error" to (e.javaClass.simpleName + ": " + (e.message ?: "")),
                            )
                        )
                    }
                }
                // No service and no notification: the receiver writes the
                // message with the broadcast's own window, and the app writes
                // anything left over when it opens.
                "serviceFinished" -> result.success(true)
                "setOutcome" -> {
                    val text = call.argument<String>("text") ?: ""
                    getSharedPreferences("FlutterSharedPreferences", MODE_PRIVATE)
                        .edit().putString("moneyday.sms.outcome", text).apply()
                    result.success(true)
                }
                "batteryState" -> result.success(batteryState())
                "requestBatteryExemption" -> {
                    // Which screen opened, so the page can say where it took
                    // him instead of guessing that it worked.
                    result.success(requestBatteryExemption())
                }
                "openVendorSettings" -> result.success(openVendorSettings())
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
                // What the phone itself says about listening, asked before the
                // app claims any cause. The microphone and the recogniser are
                // two different things: the first is a permission, the second
                // is a service on the phone that Android 11 and later also hide
                // from an app that does not ask for them in <queries>.
                "voiceState" -> result.success(voiceState())
                "openVoiceSettings" -> {
                    // Where the phone installs speech-recognition languages.
                    // Telling him the phone has no Arabic and leaving him to
                    // find this page himself is the same problem in a nicer
                    // font, so the message he reads comes with a way there.
                    result.success(openVoiceSettings())
                }
                else -> result.notImplemented()
            }
        }
    }

    /// The four facts that decide why listening did not start, each read from
    /// the OS rather than guessed from an error string:
    ///  - the RECORD_AUDIO permission this app actually holds;
    ///  - whether the system says a recogniser is available to us;
    ///  - whether one is installed and visible at all (a query for the
    ///    RecognizerIntent service: zero means none, and a count above zero with
    ///    isRecognitionAvailable false means it is installed but not ours to see);
    ///  - whether an on-device recogniser exists, which Android 12 and later can
    ///    use without the online one.
    private fun voiceState(): Map<String, Any> {
        val permission = ContextCompat.checkSelfPermission(
            this,
            Manifest.permission.RECORD_AUDIO,
        ) == PackageManager.PERMISSION_GRANTED
        val available = try {
            android.speech.SpeechRecognizer.isRecognitionAvailable(this)
        } catch (_: Exception) {
            false
        }
        // The service interface, not the activity action: this count exists to
        // tell "none installed" apart from "installed but hidden from us", and
        // only the service query answers that.
        val services = try {
            packageManager.queryIntentServices(
                android.content.Intent(android.speech.RecognitionService.SERVICE_INTERFACE),
                0,
            ).size
        } catch (_: Exception) {
            0
        }
        val onDevice = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            try {
                android.speech.SpeechRecognizer.isOnDeviceRecognitionAvailable(this)
            } catch (_: Exception) {
                false
            }
        } else {
            false
        }
        return mapOf(
            "permission" to permission,
            "available" to available,
            "services" to services,
            "onDevice" to onDevice,
            "sdk" to Build.VERSION.SDK_INT,
        )
    }

    /// The phone's speech-recognition language page, with the general
    /// settings page as a fallback for a phone that has neither.
    private fun openVoiceSettings(): Boolean {
        val pages = listOf(
            android.provider.Settings.ACTION_VOICE_INPUT_SETTINGS,
            android.provider.Settings.ACTION_SETTINGS,
        )
        for (page in pages) {
            try {
                startActivity(
                    android.content.Intent(page)
                        .addFlags(android.content.Intent.FLAG_ACTIVITY_NEW_TASK)
                )
                return true
            } catch (_: Exception) {
                // Try the next one.
            }
        }
        return false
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

    /**
     * Whether this phone will leave the reader alone. Asked on every device,
     * not only the ones known to be strict: the answer is the phone's, and
     * guessing it from the manufacturer is how a feature silently stops.
     */
    private fun batteryState(): Map<String, Any?> {
        val manager = getSystemService(Context.POWER_SERVICE) as android.os.PowerManager
        val exempt = manager.isIgnoringBatteryOptimizations(packageName)
        val canAsk = Build.VERSION.SDK_INT >= Build.VERSION_CODES.M
        // The notification that keeps the reader alive is hidden without this
        // on Android 13+, and a hidden one is still a running one - but he
        // should be told the reader is running without a visible sign.
        val notif = if (Build.VERSION.SDK_INT >= 33) {
            ContextCompat.checkSelfPermission(this, "android.permission.POST_NOTIFICATIONS") ==
                PackageManager.PERMISSION_GRANTED
        } else true
        return mapOf(
            "exempt" to exempt,
            "canAsk" to canAsk,
            "permission" to hasPermission(),
            "manufacturer" to Build.MANUFACTURER.lowercase(java.util.Locale.ROOT),
            "model" to Build.MODEL,
            "notifications" to notif,
            "receive" to hasReceive(),
            "vendor" to (vendorIntent() != null),
        )
    }

    /**
     * The screen this maker puts its own battery and autostart switches on.
     *
     * The stock Android list is not where a Xiaomi, an Oppo or a Vivo keeps
     * them: the app is missing from that list, so allowing it there is
     * impossible and the warning comes back every time he tries. These are the
     * activities those builds actually ship.
     */
    private fun vendorIntent(): android.content.Intent? {
        val maker = Build.MANUFACTURER.lowercase(java.util.Locale.ROOT)
        val target: Pair<String, String>? = when {
            maker.contains("xiaomi") || maker.contains("redmi") || maker.contains("poco") ->
                "com.miui.securitycenter" to "com.miui.permcenter.autostart.AutoStartManagementActivity"
            maker.contains("huawei") || maker.contains("honor") ->
                "com.huawei.systemmanager" to "com.huawei.systemmanager.startupmgr.ui.StartupNormalAppListActivity"
            maker.contains("oppo") || maker.contains("realme") || maker.contains("oneplus") ->
                "com.coloros.safecenter" to "com.coloros.safecenter.permission.startup.StartupAppListActivity"
            maker.contains("vivo") || maker.contains("iqoo") ->
                "com.vivo.permissionmanager" to "com.vivo.permissionmanager.activity.BgStartUpManagerActivity"
            maker.contains("samsung") ->
                "com.samsung.android.lool" to "com.samsung.android.sm.ui.battery.BatteryActivity"
            else -> null
        }
        if (target == null) return null
        val intent = android.content.Intent()
            .setComponent(android.content.ComponentName(target.first, target.second))
            .addFlags(android.content.Intent.FLAG_ACTIVITY_NEW_TASK)
        // A build that ships the package but not that activity answers false,
        // and the page keeps its own fallback.
        return if (intent.resolveActivity(packageManager) != null) intent else null
    }

    /**
     * The exemption, asked from inside the app. Android shows its own dialog
     * naming the app; the screen explains why before this is called, because a
     * dialog with no reason reads as the app asking for a favour.
     */
    private fun requestBatteryExemption(): String {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return "none"
        val manager = getSystemService(Context.POWER_SERVICE) as android.os.PowerManager
        if (manager.isIgnoringBatteryOptimizations(packageName)) return "already"
        // 1. The app's own dialog: the one place a single tap answers it.
        try {
            startActivity(
                android.content.Intent(
                    android.provider.Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS
                ).setData(Uri.fromParts("package", packageName, null))
            )
            return "dialog"
        } catch (ignored: Throwable) {
        }
        // 2. The system's list of unrestricted apps.
        try {
            startActivity(
                android.content.Intent(
                    android.provider.Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS
                )
            )
            return "list"
        } catch (ignored: Throwable) {
        }
        // 3. The maker's own screen, which is where these phones keep it.
        val vendor = vendorIntent()
        if (vendor != null) {
            try {
                startActivity(vendor)
                return "vendor"
            } catch (ignored: Throwable) {
            }
        }
        // 4. The app's page, the last place with a route to any of the above.
        try {
            startActivity(
                android.content.Intent(android.provider.Settings.ACTION_APPLICATION_DETAILS_SETTINGS)
                    .setData(Uri.fromParts("package", packageName, null))
            )
            return "app"
        } catch (ignored: Throwable) {
        }
        return "none"
    }

    /** The maker's own autostart screen, for the second line on the page. */
    private fun openVendorSettings(): Boolean {
        val intent = vendorIntent() ?: return false
        return try {
            startActivity(intent)
            true
        } catch (e: Throwable) {
            false
        }
    }

    private fun granted(what: String): Boolean =
        ContextCompat.checkSelfPermission(this, what) == PackageManager.PERMISSION_GRANTED

    /// Reading the inbox. This is the sweep: it asks the phone for messages that
    /// are already there.
    private fun hasPermission(): Boolean = granted(Manifest.permission.READ_SMS)

    /// Being handed a message as it arrives. A different permission, and the one
    /// the receiver needs: READ_SMS lets the app walk the inbox but does not
    /// deliver SMS_RECEIVED, so a message that arrived while the app was closed
    /// never reached the receiver at all. The app asked only for READ_SMS, so
    /// the receiver was declared, installed, and never once fired.
    private fun hasReceive(): Boolean = granted(Manifest.permission.RECEIVE_SMS)

    private fun requestPermission(result: MethodChannel.Result) {
        // Both, not either. This returned early the moment READ_SMS was
        // granted, so a phone that had allowed reading was never asked for the
        // permission that delivers a message: the prompt never appeared, the
        // receiver never fired, and the page still said "Permission granted".
        if (hasPermission() && hasReceive()) {
            result.success(true)
            return
        }
        if (pendingResult != null) {
            result.error("busy", "A permission request is already open.", null)
            return
        }
        pendingResult = result
        // Both, in one prompt: the sweep and the delivery of a message that
        // arrives while the app is closed. Asking for READ_SMS alone left the
        // receiver permanently deaf and the failure silent.
        ActivityCompat.requestPermissions(
            this,
            arrayOf(Manifest.permission.READ_SMS, Manifest.permission.RECEIVE_SMS),
            requestCode,
        )
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != this.requestCode) return
        val readAt = permissions.indexOf(Manifest.permission.READ_SMS)
        val granted = readAt >= 0 &&
            readAt < grantResults.size &&
            grantResults[readAt] == PackageManager.PERMISSION_GRANTED
        pendingResult?.success(granted)
        pendingResult = null
    }

    /**
     * Reads the inbox for the given sender addresses, newest first, and says
     * how many rows it actually walked. A scan that finds nothing has to be
     * able to explain itself: an empty inbox and a read that never reached the
     * messages look identical from the screen otherwise.
     */
    private fun read(senders: List<String>, since: Long, limit: Int): Map<String, Any?> {
        val out = ArrayList<Map<String, Any?>>()
        var scanned = 0
        var skippedSender = 0
        if (!hasPermission()) {
            return mapOf("messages" to out, "scanned" to 0, "skippedSender" to 0, "permission" to false)
        }
        val wanted = senders.map { it.trim().uppercase() }.filter { it.isNotEmpty() }
        val uri = Uri.parse("content://sms/inbox")
        val projection = arrayOf("address", "body", "date")
        val selection = if (since > 0) "date > ?" else null
        val selectionArgs = if (since > 0) arrayOf(since.toString()) else null
        // A read that fails has to say why. An exception here used to leave the
        // channel silent, and the screen could only guess at the cause.
        try {
        contentResolver.query(uri, projection, selection, selectionArgs, "date DESC")?.use { c ->
            val addressIdx = c.getColumnIndex("address")
            val bodyIdx = c.getColumnIndex("body")
            val dateIdx = c.getColumnIndex("date")
            while (c.moveToNext() && out.size < limit) {
                scanned++
                val address = if (addressIdx >= 0) c.getString(addressIdx) ?: "" else ""
                if (wanted.isNotEmpty() && wanted.none { address.uppercase().contains(it) }) {
                    skippedSender++
                    continue
                }
                out.add(
                    mapOf(
                        "address" to address,
                        "body" to (if (bodyIdx >= 0) c.getString(bodyIdx) ?: "" else ""),
                        "date" to (if (dateIdx >= 0) c.getLong(dateIdx) else 0L),
                    )
                )
            }
        }
        } catch (e: Throwable) {
            return mapOf(
                "messages" to out,
                "scanned" to scanned,
                "skippedSender" to skippedSender,
                "permission" to hasPermission(),
                "error" to (e.javaClass.simpleName + ": " + (e.message ?: "")),
            )
        }
        return mapOf(
            "messages" to out,
            "scanned" to scanned,
            "skippedSender" to skippedSender,
            "permission" to true,
        )
    }
}
