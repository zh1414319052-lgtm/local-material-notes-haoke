package com.maelchiotti.localmaterialnotes.widget

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import com.maelchiotti.localmaterialnotes.MainActivity
import org.json.JSONArray
import org.json.JSONObject

data class WidgetNoteItem(
    val id: String,
    val title: String,
    val preview: String,
    val locked: Boolean,
    val pinned: Boolean,
)

object WidgetStore {
    private const val PREFS_NAME = "haoke_widget_prefs"
    private const val KEY_NOTES_JSON = "recent_notes_json"

    const val EXTRA_WIDGET_ACTION = "haoke_widget_action"
    const val EXTRA_NOTE_TYPE = "haoke_widget_note_type"
    const val EXTRA_NOTE_ID = "haoke_widget_note_id"

    const val ACTION_CREATE_NOTE = "create_note"
    const val ACTION_OPEN_NOTE = "open_note"

    fun saveNotes(context: Context, notesJson: String) {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        prefs.edit().putString(KEY_NOTES_JSON, notesJson).apply()
        refreshAllWidgets(context)
    }

    fun loadNotes(context: Context): List<WidgetNoteItem> {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val raw = prefs.getString(KEY_NOTES_JSON, null) ?: return emptyList()
        return try {
            val array = JSONArray(raw)
            val result = mutableListOf<WidgetNoteItem>()
            for (i in 0 until array.length()) {
                val obj: JSONObject = array.optJSONObject(i) ?: continue
                result.add(
                    WidgetNoteItem(
                        id = obj.optString("id", ""),
                        title = obj.optString("title", ""),
                        preview = obj.optString("preview", ""),
                        locked = obj.optBoolean("locked", false),
                        pinned = obj.optBoolean("pinned", false),
                    )
                )
            }
            result
        } catch (_: Exception) {
            emptyList()
        }
    }

    fun refreshAllWidgets(context: Context) {
        val manager = AppWidgetManager.getInstance(context)

        val quickIds = manager.getAppWidgetIds(ComponentName(context, QuickNoteWidgetProvider::class.java))
        for (id in quickIds) {
            QuickNoteWidgetProvider.updateWidget(context, manager, id)
        }

        val recentIds = manager.getAppWidgetIds(ComponentName(context, RecentNotesWidgetProvider::class.java))
        for (id in recentIds) {
            RecentNotesWidgetProvider.updateWidget(context, manager, id)
        }
    }

    fun buildLaunchPendingIntent(
        context: Context,
        requestCode: Int,
        action: String? = null,
        noteType: String? = null,
        noteId: String? = null,
    ): PendingIntent {
        val intent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP
            if (action != null) {
                putExtra(EXTRA_WIDGET_ACTION, action)
            }
            if (noteType != null) {
                putExtra(EXTRA_NOTE_TYPE, noteType)
            }
            if (noteId != null) {
                putExtra(EXTRA_NOTE_ID, noteId)
            }
        }

        return PendingIntent.getActivity(
            context,
            requestCode,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }
}
