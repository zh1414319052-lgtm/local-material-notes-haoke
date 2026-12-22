package com.maelchiotti.localmaterialnotes

import android.content.Intent
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import com.maelchiotti.localmaterialnotes.updates.HaokeUpdateClient
import com.maelchiotti.localmaterialnotes.widget.WidgetStore
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

class MainActivity : FlutterFragmentActivity() {
    companion object {
        private const val WIDGET_CHANNEL = "com.maelchiotti.localmaterialnotes/widgets"
        private const val UPDATES_CHANNEL = "com.maelchiotti.localmaterialnotes/updates"
    }

    private var widgetChannel: MethodChannel? = null
    private var pendingWidgetAction: Map<String, String?>? = null
    private val updateExecutor = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())
    private lateinit var updateClient: HaokeUpdateClient

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        updateClient = HaokeUpdateClient(applicationContext)
        extractWidgetAction(intent)
    }

    override fun onDestroy() {
        updateExecutor.shutdownNow()
        super.onDestroy()
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val action = extractWidgetAction(intent)
        if (action != null && widgetChannel != null) {
            pendingWidgetAction = null
            widgetChannel?.invokeMethod("onWidgetAction", action)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        if (!::updateClient.isInitialized) {
            updateClient = HaokeUpdateClient(applicationContext)
        }

        val wChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, WIDGET_CHANNEL)
        wChannel.setMethodCallHandler { call, result ->
            when (call.method) {
                "syncNotes" -> {
                    val notesJson = call.argument<String>("notesJson") ?: "[]"
                    WidgetStore.saveNotes(applicationContext, notesJson)
                    result.success(true)
                }
                "consumePendingAction" -> {
                    val action = pendingWidgetAction
                    pendingWidgetAction = null
                    result.success(action)
                }
                else -> result.notImplemented()
            }
        }
        widgetChannel = wChannel

        val uChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, UPDATES_CHANNEL)
        uChannel.setMethodCallHandler { call, result ->
            when (call.method) {
                "checkForUpdates" -> {
                    val manual = call.argument<Boolean>("manual") ?: false
                    updateExecutor.execute {
                        val response = updateClient.checkForUpdates(manual = manual)
                        mainHandler.post { result.success(response) }
                    }
                }
                "acknowledgeVersion" -> {
                    val versionCode = (call.argument<Number>("versionCode") ?: 0).toLong()
                    if (versionCode > 0L) {
                        updateClient.acknowledgeVersion(versionCode)
                    }
                    result.success(true)
                }
                "snoozeVersion" -> {
                    val versionCode = (call.argument<Number>("versionCode") ?: 0).toLong()
                    if (versionCode > 0L) {
                        updateClient.snoozeVersion(versionCode)
                    }
                    result.success(true)
                }
                "ignoreVersion" -> {
                    val versionCode = (call.argument<Number>("versionCode") ?: 0).toLong()
                    if (versionCode > 0L) {
                        updateClient.ignoreVersion(versionCode)
                    }
                    result.success(true)
                }
                "getInstalledIdentity" -> {
                    val id = updateClient.readInstalledIdentity()
                    result.success(
                        mapOf(
                            "applicationId" to id.applicationId,
                            "channel" to id.channel,
                            "versionCode" to id.versionCode,
                            "versionName" to id.versionName,
                            "certificateSha256" to id.certificateSha256,
                            "sdkInt" to id.sdkInt,
                        ),
                    )
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun extractWidgetAction(intent: Intent?): Map<String, String?>? {
        if (intent == null) {
            return null
        }
        val action = intent.getStringExtra(WidgetStore.EXTRA_WIDGET_ACTION) ?: return null
        val payload = mapOf(
            "action" to action,
            "noteType" to intent.getStringExtra(WidgetStore.EXTRA_NOTE_TYPE),
            "noteId" to intent.getStringExtra(WidgetStore.EXTRA_NOTE_ID),
        )
        pendingWidgetAction = payload
        intent.removeExtra(WidgetStore.EXTRA_WIDGET_ACTION)
        intent.removeExtra(WidgetStore.EXTRA_NOTE_TYPE)
        intent.removeExtra(WidgetStore.EXTRA_NOTE_ID)
        return payload
    }
}
