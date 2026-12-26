package net.yuandev.onexray.widget

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import es.antonborri.home_widget.HomeWidgetProvider

/** The button alone. [TrafficWidgetProvider] owns the state and draws both. */
class SmallWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) = TrafficWidgetProvider.renderSmall(context, appWidgetManager, appWidgetIds)
}
