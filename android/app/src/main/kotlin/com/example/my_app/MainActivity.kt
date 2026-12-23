package com.example.my_app

import android.Manifest
import android.app.NotificationManager
import android.content.ActivityNotFoundException
import android.content.ComponentName
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/// Upper bound for text passed in or out through the Share menu.
internal const val MAX_SHARED_CHARS = 20000

private const val NOTIFICATION_REQUEST_CODE = 7301

/// Cuts text to [MAX_SHARED_CHARS] without splitting a surrogate pair.
internal fun limitShared(text: String): String {
    if (text.length <= MAX_SHARED_CHARS) return text
    var end = MAX_SHARED_CHARS
    if (Character.isHighSurrogate(text[end - 1])) end--
    return text.substring(0, end)
}

/// Receives text shared from other apps (Share menu) and hands it to Dart, and opens the
/// system Share sheet for text the app wants to send out (the shopping list).
/// Dart checks the content itself; this class only passes plain text on.
class MainActivity : FlutterActivity() {
    private var channel: MethodChannel? = null
    private var backup: BackupChannel? = null

    // Text that arrived before Dart asked for it (app started from the Share menu).
    private var pendingText: String? = null

    // Until Dart asks for the initial text it has no listener for "shared".
    private var dartAskedForText = false

    // The app was opened by a tap on the home-screen widget and Dart has not asked yet.
    private var openShopping = false

    // Callbacks waiting for the answer of the notification permission dialog.
    private val permissionResults = mutableListOf<(Boolean) -> Unit>()

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // A recreated activity (saved state) gets the old intent again: it was handled already.
        if (savedInstanceState == null) {
            takeWidgetAction(intent)
            pendingText = sharedText(intent)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Cooking mode: keep the screen on while a recipe is followed step by step.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "orario/screen").setMethodCallHandler { call, result ->
            if (call.method == "keepOn") {
                val on = call.arguments as? Boolean ?: false
                runOnUiThread {
                    if (on) {
                        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    } else {
                        window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    }
                }
                result.success(null)
            } else {
                result.notImplemented()
            }
        }
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "orario/share").also {
            it.setMethodCallHandler { call, result ->
                when (call.method) {
                    "getInitialText" -> {
                        dartAskedForText = true
                        result.success(pendingText)
                        pendingText = null
                    }
                    "shareText" -> {
                        val text = call.arguments as? String
                        if (text.isNullOrBlank()) {
                            result.error("bad_args", "No text to share", null)
                        } else {
                            val send = Intent(Intent.ACTION_SEND).apply {
                                type = "text/plain"
                                putExtra(Intent.EXTRA_TEXT, text)
                            }
                            val chooser = Intent.createChooser(send, null)
                            // Orario takes shared text itself: do not offer to send the list back to it.
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                                chooser.putExtra(
                                    Intent.EXTRA_EXCLUDE_COMPONENTS,
                                    arrayOf(ComponentName(this, MainActivity::class.java)),
                                )
                            }
                            startActivity(chooser)
                            result.success(null)
                        }
                    }
                    "updateShoppingWidget" -> try {
                        ShoppingWidgetProvider.updateAll(this)
                        result.success(null)
                    } catch (e: Exception) {
                        result.error("widget_failed", e.message, null)
                    }
                    "takeOpenShopping" -> {
                        result.success(openShopping)
                        openShopping = false
                    }
                    else -> result.notImplemented()
                }
            }
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "orario/timer")
            .setMethodCallHandler { call, result -> onTimerCall(call, result) }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "orario/image")
            .setMethodCallHandler { call, result -> onImageCall(call, result) }
        backup = BackupChannel(this, flutterEngine.dartExecutor.binaryMessenger)
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (backup?.onActivityResult(requestCode, resultCode, data) == true) return
        super.onActivityResult(requestCode, resultCode, data)
    }

    private fun onTimerCall(call: MethodCall, result: MethodChannel.Result) {
        try {
            when (call.method) {
                "requestNotificationPermission" -> requestNotificationPermission(result)
                "notificationsAllowed" -> result.success(notificationsEnabled())
                "allowNotifications" -> allowNotifications(result)
                "bootCount" -> result.success(bootCount())
                "schedule" -> result.success(
                    TimerScheduler.schedule(
                        this,
                        call.argument<Number>("id")!!.toInt(),
                        call.argument<Number>("atMillis")!!.toLong(),
                        call.argument<String>("title")!!,
                        call.argument<String>("body")!!,
                    ),
                )
                "cancel" -> {
                    TimerScheduler.cancel(this, call.argument<Number>("id")!!.toInt())
                    result.success(null)
                }
                "canScheduleExact" -> result.success(TimerScheduler.canScheduleExact(this))
                "openExactAlarmSettings" -> {
                    TimerScheduler.openExactAlarmSettings(this)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        } catch (e: Exception) {
            result.error("timer_failed", e.message, null)
        }
    }

    private fun onImageCall(call: MethodCall, result: MethodChannel.Result) {
        // Saving goes to the shared Pictures folder, which needs no permission since Android 10.
        if (call.method == "canSave") return result.success(Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q)
        if (call.method != "share" && call.method != "save") {
            result.notImplemented()
            return
        }
        try {
            val bytes = call.argument<ByteArray>("bytes")!!
            val name = call.argument<String>("name")!!
            if (call.method == "share") {
                ImageShare.share(this, bytes, name, call.argument<String>("text"))
                result.success(true)
            } else {
                result.success(ImageShare.save(this, bytes, name))
            }
        } catch (e: Exception) {
            result.error("image_failed", e.message, null)
        }
    }

    private fun requestNotificationPermission(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
        ) {
            askNotificationPermission { granted -> result.success(granted) }
        } else {
            result.success(notificationsEnabled())
        }
    }

    /// Asks to let notifications through, by the system dialog or, when that cannot
    /// help, in the system settings. Replies whether they are allowed now.
    private fun allowNotifications(result: MethodChannel.Result) {
        if (notificationsEnabled()) {
            result.success(true)
            return
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
        ) {
            val rationaleBefore = shouldShowRequestPermissionRationale(Manifest.permission.POST_NOTIFICATIONS)
            askNotificationPermission { granted ->
                // No rationale before and after: the system does not show the dialog anymore.
                if (!granted && !rationaleBefore &&
                    !shouldShowRequestPermissionRationale(Manifest.permission.POST_NOTIFICATIONS)
                ) {
                    openNotificationSettings()
                }
                result.success(notificationsEnabled())
            }
        } else {
            openNotificationSettings()
            result.success(false)
        }
    }

    /// Call only on Android 13+ while the permission is not granted.
    private fun askNotificationPermission(onAnswer: (Boolean) -> Unit) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) return onAnswer(true)
        permissionResults.add(onAnswer)
        // Only one dialog at a time: a second request would be answered at once with
        // empty results and would fail every waiting call.
        if (permissionResults.size == 1) {
            requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), NOTIFICATION_REQUEST_CODE)
        }
    }

    private fun notificationsEnabled(): Boolean =
        getSystemService(NotificationManager::class.java).areNotificationsEnabled()

    private fun openNotificationSettings() {
        val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                .putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
        } else {
            Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName"))
        }
        try {
            startActivity(intent)
        } catch (e: ActivityNotFoundException) {
            // No such screen on this device: the caller still gets its answer.
        }
    }

    /// How many times the device has booted; null when the system does not tell.
    private fun bootCount(): Int? {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.N) return null
        return try {
            Settings.Global.getInt(contentResolver, Settings.Global.BOOT_COUNT)
        } catch (e: Exception) {
            null
        }
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != NOTIFICATION_REQUEST_CODE) return
        // Empty results mean the request was interrupted: treat as not granted.
        val granted = grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED
        val waiting = permissionResults.toList()
        permissionResults.clear()
        waiting.forEach { it(granted) }
    }

    // The app is already open (launchMode singleTask) and a new share or widget tap arrives.
    // After process death this also follows onCreate with saved state: the new intent
    // comes here, and the text waits until Dart asks for it.
    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        takeWidgetAction(intent)
        val text = sharedText(intent) ?: return
        // Before the first getInitialText the Dart side is not listening yet and a
        // "shared" call would be lost, so the text waits to be asked for.
        if (dartAskedForText) {
            channel?.invokeMethod("shared", text)
        } else {
            pendingText = text
        }
    }

    /// Remembers a tap on the widget. The activity is exported, so nothing but this
    /// yes/no is taken from the intent.
    private fun takeWidgetAction(intent: Intent?) {
        if (intent?.action != ShoppingWidgetProvider.ACTION_OPEN_SHOPPING) return
        // Reopened from Recents: the system replays the old intent.
        if (intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0) return
        // Removed so that the same intent is never handled twice.
        intent.action = null
        openShopping = true
    }

    /// Reads the shared text of an intent once; null when there is nothing new.
    private fun sharedText(intent: Intent?): String? {
        if (intent?.action != Intent.ACTION_SEND || intent.type != "text/plain") return null
        // Reopened from Recents: the system replays the old intent.
        if (intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0) return null
        // Some apps send styled text (Spanned), which getStringExtra would drop.
        val text = intent.getCharSequenceExtra(Intent.EXTRA_TEXT)?.toString()
        // Removed so that the same intent is never handled twice.
        intent.removeExtra(Intent.EXTRA_TEXT)
        if (text.isNullOrEmpty()) return null
        return limitShared(text)
    }
}
