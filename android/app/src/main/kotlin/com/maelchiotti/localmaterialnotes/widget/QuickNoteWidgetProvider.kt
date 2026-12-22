package com.maelchiotti.localmaterialnotes.widget

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.widget.RemoteViews
import com.maelchiotti.localmaterialnotes.R

class QuickNoteWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        for (appWidgetId in appWidgetIds) {
            updateWidget(context, appWidgetManager, appWidgetId)
        }
    }

    companion object {
        fun updateWidget(context: Context, appWidgetManager: AppWidgetManager, appWidgetId: Int) {
            val views = RemoteViews(context.packageName, R.layout.widget_quick_note)

            views.setOnClickPendingIntent(
                R.id.widget_quick_header,
                WidgetStore.buildLaunchPendingIntent(context, 1000),
            )
            views.setOnClickPendingIntent(
                R.id.widget_btn_plain,
                WidgetStore.buildLaunchPendingIntent(
                    context,
                    1001,
                    action = WidgetStore.ACTION_CREATE_NOTE,
                    noteType = "plainText",
                ),
            )
            views.setOnClickPendingIntent(
                R.id.widget_btn_markdown,
                WidgetStore.buildLaunchPendingIntent(
                    context,
                    1002,
                    action = WidgetStore.ACTION_CREATE_NOTE,
                    noteType = "markdown",
                ),
            )
            views.setOnClickPendingIntent(
                R.id.widget_btn_rich,
                WidgetStore.buildLaunchPendingIntent(
                    context,
                    1003,
                    action = WidgetStore.ACTION_CREATE_NOTE,
                    noteType = "richText",
                ),
            )
            views.setOnClickPendingIntent(
                R.id.widget_btn_checklist,
                WidgetStore.buildLaunchPendingIntent(
                    context,
                    1004,
                    action = WidgetStore.ACTION_CREATE_NOTE,
                    noteType = "checklist",
                ),
            )

            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }
}
