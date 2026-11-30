package com.digitalsaathi.demo_phone

import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * One Flutter activity per demo app. Each runs its own Dart entrypoint and
 * hands the link it was opened with (sms:, tel:, saathimessages://, ...) to Dart.
 */
abstract class DemoActivity : FlutterActivity() {
    abstract val entrypoint: String
    private var channel: MethodChannel? = null

    override fun getDartEntrypointFunctionName(): String = entrypoint

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).also {
            it.setMethodCallHandler { call, result ->
                when (call.method) {
                    "getLaunchData" -> result.success(describe(intent))
                    else -> result.notImplemented()
                }
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        channel?.invokeMethod("onNewLaunch", describe(intent))
    }

    private fun describe(i: Intent?): Map<String, String?> = mapOf(
        "action" to i?.action,
        "data" to i?.dataString,
        "body" to (i?.getStringExtra("sms_body") ?: i?.getStringExtra(Intent.EXTRA_TEXT)),
        "referrer" to referrer?.host,
    )

    companion object {
        const val CHANNEL = "saathi_demo/launch"
    }
}

class MessagesActivity : DemoActivity() {
    override val entrypoint = "messagesMain"
}

class DialerActivity : DemoActivity() {
    override val entrypoint = "dialerMain"
}
