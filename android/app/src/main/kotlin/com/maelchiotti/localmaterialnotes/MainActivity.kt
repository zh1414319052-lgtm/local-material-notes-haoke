package com.maelchiotti.localmaterialnotes

import android.content.Intent
import android.os.Bundle
import com.maelchiotti.localmaterialnotes.widget.WidgetStore
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    companion object {
        private const val WIDGET_CHANNEL = "com.maelchiotti.localmaterialnotes/widgets"
    }

    private var widgetChannel: MethodChannel? = null
    private var pendingWidgetAction: Map<String, String?>? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        extractWidgetAction(intent)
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
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, WIDGET_CHANNEL)
        channel.setMethodCallHandler { call, result ->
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
        widgetChannel = channel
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
