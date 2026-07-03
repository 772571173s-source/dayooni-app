package com.dayooni.dayooni_app

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.view.View
import android.widget.RemoteViews

class DayooniWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        for (id in appWidgetIds) {
            val views = WidgetData.buildRemoteViews(context)
            appWidgetManager.updateAppWidget(id, views)
        }
    }
}

object WidgetData {
    private const val PREFS_NAME = "dayooni_widget_prefs"

    fun save(context: Context, key: String, value: String) {
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .putString(key, value)
            .apply()
    }

    fun buildRemoteViews(context: Context): RemoteViews {
        val prefs =
            context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val totalDebt = prefs.getString("total_debt", "") ?: ""
        val debtorCount = prefs.getString("debtor_count", "") ?: ""
        val lastUpdated = prefs.getString("last_updated", "") ?: ""
        val hasDebts = prefs.getString("has_debts", "false") == "true"

        val views = RemoteViews(context.packageName, R.layout.dayooni_widget)

        if (hasDebts && totalDebt.isNotEmpty()) {
            views.setViewVisibility(R.id.debt_currency, View.VISIBLE)
            views.setTextViewText(R.id.debt_amount, totalDebt)
            views.setTextViewText(
                R.id.debt_label,
                "\u0625\u062C\u0645\u0627\u0644\u064A \u0627\u0644\u062F\u064A\u0648\u0646"
            )
            views.setTextViewText(
                R.id.debtor_count,
                if (debtorCount.isNotEmpty()) debtorCount else "0"
            )
            views.setTextViewText(R.id.bottom_total, totalDebt)
            views.setTextViewText(
                R.id.last_updated,
                if (lastUpdated.isNotEmpty()) lastUpdated else "\u2014"
            )
        } else {
            views.setViewVisibility(R.id.debt_currency, View.GONE)
            views.setTextViewText(R.id.debt_amount, "\u2014")
            views.setTextViewText(
                R.id.debt_label,
                "\u0623\u0645\u0648\u0631\u0643 \u062A\u0645\u0627\u0645 \u2705"
            )
            views.setTextViewText(R.id.debtor_count, "0")
            views.setTextViewText(R.id.bottom_total, "0")
            views.setTextViewText(
                R.id.last_updated,
                if (lastUpdated.isNotEmpty()) lastUpdated else "\u2014"
            )
        }

        val intent =
            context.packageManager.getLaunchIntentForPackage(context.packageName)
        val pendingIntent = PendingIntent.getActivity(
            context, 0, intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        views.setOnClickPendingIntent(R.id.widget_root, pendingIntent)

        return views
    }

    fun updateWidget(context: Context) {
        val manager = AppWidgetManager.getInstance(context)
        val component =
            ComponentName(context, DayooniWidgetProvider::class.java)
        val ids = manager.getAppWidgetIds(component)
        if (ids.isNotEmpty()) {
            val views = buildRemoteViews(context)
            for (id in ids) {
                manager.updateAppWidget(id, views)
            }
        }
    }
}
