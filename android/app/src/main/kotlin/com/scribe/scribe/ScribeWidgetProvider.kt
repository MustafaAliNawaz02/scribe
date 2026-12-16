package com.scribe.scribe

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.net.Uri
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

/** Home-screen widget: weekly summary, latest transcript, Record / Import buttons.
 *  Data is pushed from Flutter by WidgetSyncService via home_widget. */
class ScribeWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        for (id in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.scribe_widget).apply {
                widgetData.getString("week", null)?.let { setTextViewText(R.id.w_week, it) }
                widgetData.getString("label", null)?.let { setTextViewText(R.id.w_label, it) }
                widgetData.getString("title", null)?.let { setTextViewText(R.id.w_title, it) }
                widgetData.getString("sub", null)?.let { setTextViewText(R.id.w_sub, it) }

                val latest = widgetData.getString("route", null) ?: "/library"
                setOnClickPendingIntent(R.id.widget_root, open(context, "/home"))
                setOnClickPendingIntent(R.id.w_latest, open(context, latest))
                setOnClickPendingIntent(R.id.w_record, open(context, "/record"))
                setOnClickPendingIntent(R.id.w_import, open(context, "/new"))
            }
            appWidgetManager.updateAppWidget(id, views)
        }
    }

    private fun open(context: Context, route: String) = HomeWidgetLaunchIntent.getActivity(
        context,
        MainActivity::class.java,
        Uri.parse("scribe://widget?route=" + Uri.encode(route)),
    )
}
