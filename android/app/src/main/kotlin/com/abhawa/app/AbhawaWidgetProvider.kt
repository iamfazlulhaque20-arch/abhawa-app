package com.abhawa.app

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetProvider

class AbhawaWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences
    ) {
        appWidgetIds.forEach { widgetId ->
            val views = RemoteViews(context.packageName, R.layout.abhawa_widget).apply {
                val loc = widgetData.getString("widget_location", "ঢাকা")
                val temp = widgetData.getString("widget_temp", "--°C")
                val prayer = widgetData.getString("widget_next_prayer", "নামাজ: --")
                setTextViewText(R.id.widget_location, loc)
                setTextViewText(R.id.widget_temp, temp)
                setTextViewText(R.id.widget_prayer, prayer)
            }
            appWidgetManager.updateAppWidget(widgetId, views)
        }
    }
}
