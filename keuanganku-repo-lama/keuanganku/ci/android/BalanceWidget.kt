package com.kyoweb.keuanganku

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

class BalanceWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) = draw(context, manager, ids)

    companion object {
        fun draw(context: Context, manager: AppWidgetManager, ids: IntArray) {
            val data = context.getSharedPreferences("widget", Context.MODE_PRIVATE)
            val today = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date())
            val spent = data.getString(if (data.getString("date", "") == today) "spent" else "zero", "-")
            fun open(add: Boolean): PendingIntent {
                val intent = Intent(context, MainActivity::class.java).putExtra("add", add)
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP)
                return PendingIntent.getActivity(context, if (add) 1 else 0, intent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
            }
            for (id in ids) {
                val views = RemoteViews(context.packageName, R.layout.balance_widget)
                views.setTextViewText(R.id.balance, data.getString("balance", "Buka aplikasi"))
                views.setTextViewText(R.id.spent, "Keluar hari ini: $spent")
                views.setOnClickPendingIntent(R.id.info, open(false))
                views.setOnClickPendingIntent(R.id.add, open(true))
                manager.updateAppWidget(id, views)
            }
        }
    }
}
