package com.maelchiotti.localmaterialnotes.widget

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.view.View
import android.widget.RemoteViews
import com.maelchiotti.localmaterialnotes.R

class RecentNotesWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        for (appWidgetId in appWidgetIds) {
            updateWidget(context, appWidgetManager, appWidgetId)
        }
    }

    companion object {
        private val ROW_IDS = intArrayOf(
            R.id.widget_note_row_0,
            R.id.widget_note_row_1,
            R.id.widget_note_row_2,
            R.id.widget_note_row_3,
        )
        private val TITLE_IDS = intArrayOf(
            R.id.widget_note_title_0,
            R.id.widget_note_title_1,
            R.id.widget_note_title_2,
            R.id.widget_note_title_3,
        )
        private val PREVIEW_IDS = intArrayOf(
            R.id.widget_note_preview_0,
            R.id.widget_note_preview_1,
            R.id.widget_note_preview_2,
            R.id.widget_note_preview_3,
        )

        fun updateWidget(context: Context, appWidgetManager: AppWidgetManager, appWidgetId: Int) {
            val views = RemoteViews(context.packageName, R.layout.widget_recent_notes)
            val notes = WidgetStore.loadNotes(context)

            views.setOnClickPendingIntent(
                R.id.widget_recent_header_title,
                WidgetStore.buildLaunchPendingIntent(context, 2000),
            )
            views.setOnClickPendingIntent(
                R.id.widget_btn_add,
                WidgetStore.buildLaunchPendingIntent(
                    context,
                    2001,
                    action = WidgetStore.ACTION_CREATE_NOTE,
                    noteType = "plainText",
                ),
            )

            if (notes.isEmpty()) {
                views.setViewVisibility(R.id.widget_empty_view, View.VISIBLE)
                for (rowId in ROW_IDS) {
                    views.setViewVisibility(rowId, View.GONE)
                }
            } else {
                views.setViewVisibility(R.id.widget_empty_view, View.GONE)
                val untitled = context.getString(R.string.widget_note_untitled)
                val lockedLabel = context.getString(R.string.widget_note_locked)

                for (i in ROW_IDS.indices) {
                    if (i < notes.size) {
                        val note = notes[i]
                        val displayTitle = if (note.title.isNotBlank()) note.title else untitled
                        val titlePrefix = if (note.pinned) "📌 " else ""
                        val displayPreview = if (note.locked) "🔒 $lockedLabel" else note.preview

                        views.setViewVisibility(ROW_IDS[i], View.VISIBLE)
                        views.setTextViewText(TITLE_IDS[i], "$titlePrefix$displayTitle")
                        if (displayPreview.isNotBlank()) {
                            views.setViewVisibility(PREVIEW_IDS[i], View.VISIBLE)
                            views.setTextViewText(PREVIEW_IDS[i], displayPreview)
                        } else {
                            views.setViewVisibility(PREVIEW_IDS[i], View.GONE)
                        }

                        views.setOnClickPendingIntent(
                            ROW_IDS[i],
                            WidgetStore.buildLaunchPendingIntent(
                                context,
                                2100 + i,
                                action = WidgetStore.ACTION_OPEN_NOTE,
                                noteId = note.id,
                            ),
                        )
                    } else {
                        views.setViewVisibility(ROW_IDS[i], View.GONE)
                    }
                }
            }

            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }
}
