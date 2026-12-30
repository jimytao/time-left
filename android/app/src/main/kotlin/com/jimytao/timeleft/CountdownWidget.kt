package com.jimytao.timeleft

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.SystemClock
import android.text.SpannableStringBuilder
import android.text.Spanned
import android.text.format.DateFormat
import android.text.style.RelativeSizeSpan
import android.view.View
import android.widget.RemoteViews
import java.time.Duration
import java.time.ZonedDateTime
import java.util.Date

class CountdownWidget : AppWidgetProvider() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            ACTION_TICK, Intent.ACTION_TIME_CHANGED, Intent.ACTION_TIMEZONE_CHANGED, Intent.ACTION_MY_PACKAGE_REPLACED -> updateAll(context)
            else -> super.onReceive(context, intent)
        }
    }

    // Also called after a reboot, which clears alarms.
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) = updateAll(context)

    override fun onAppWidgetOptionsChanged(context: Context, manager: AppWidgetManager, id: Int, options: Bundle) = updateAll(context)

    override fun onDeleted(context: Context, ids: IntArray) {
        val settings = Settings(context)
        ids.forEach { settings.setOwnTarget(it, null) }
    }

    override fun onDisabled(context: Context) = context.getSystemService(AlarmManager::class.java).cancel(tick(context))

    companion object {
        private const val ACTION_TICK = "com.jimytao.timeleft.TICK"

        fun updateAll(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(ComponentName(context, CountdownWidget::class.java))
            if (ids.isEmpty()) return
            val settings = Settings(context)
            val now = ZonedDateTime.now()
            for (id in ids) {
                val target = settings.ownTarget(id) ?: settings.appTarget
                val height = manager.getAppWidgetOptions(id).getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT, 0)
                manager.updateAppWidget(id, render(context, id, target, now, compact = height in 1..90))
            }
            scheduleNextMinute(context)
        }

        /** RTC without WAKEUP: a sleeping phone stays asleep, and the widget catches up as soon as it wakes. */
        private fun scheduleNextMinute(context: Context) {
            val alarms = context.getSystemService(AlarmManager::class.java)
            val at = (System.currentTimeMillis() / 60_000 + 1) * 60_000 + 50
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S || alarms.canScheduleExactAlarms()) {
                alarms.setExact(AlarmManager.RTC, at, tick(context))
            } else {
                alarms.set(AlarmManager.RTC, at, tick(context))
            }
        }

        private fun tick(context: Context) = PendingIntent.getBroadcast(
            context, 0, Intent(context, CountdownWidget::class.java).setAction(ACTION_TICK),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )

        private fun render(context: Context, id: Int, target: Target, now: ZonedDateTime, compact: Boolean): RemoteViews {
            val day = target.day(now)
            val left = day.remaining(now)
            val over = left <= Duration.ZERO
            val urgency = Countdown.urgency(left)
            val views = RemoteViews(context.packageName, R.layout.widget)

            views.setTextViewText(R.id.label, Countdown.label(target.name, over))
            views.setTextViewText(R.id.time, DateFormat.getTimeFormat(context).format(Date.from(day.target.toInstant())))
            views.setViewVisibility(R.id.label, if (compact) View.GONE else View.VISIBLE)
            views.setViewVisibility(R.id.time, if (compact) View.GONE else View.VISIBLE)

            // With seconds, the launcher does the ticking itself, so the app never has to run every second.
            views.setViewVisibility(R.id.number, if (target.showSeconds) View.GONE else View.VISIBLE)
            views.setViewVisibility(R.id.ticking, if (target.showSeconds) View.VISIBLE else View.GONE)
            views.setTextViewText(R.id.number, bigText(left))
            views.setContentDescription(R.id.number, Countdown.text(left))
            views.setChronometerCountDown(R.id.ticking, !over)
            views.setChronometer(R.id.ticking, SystemClock.elapsedRealtime() + left.toMillis(), null, target.showSeconds)

            val color = when (urgency) {
                Countdown.Urgency.CALM -> R.color.text
                Countdown.Urgency.SOON -> R.color.soon
                Countdown.Urgency.URGENT -> R.color.urgent
            }
            for (view in intArrayOf(R.id.number, R.id.ticking)) {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) views.setColor(view, "setTextColor", color)
                else views.setTextColor(view, context.getColor(color))
            }

            val bars = mapOf(Countdown.Urgency.CALM to R.id.bar_calm, Countdown.Urgency.SOON to R.id.bar_soon, Countdown.Urgency.URGENT to R.id.bar_urgent)
            for ((level, bar) in bars) {
                views.setViewVisibility(bar, if (level == urgency) View.VISIBLE else View.GONE)
                views.setProgressBar(bar, 1000, (day.fraction(now) * 1000).toInt(), false)
            }

            val open = Intent(context, WidgetSettingsActivity::class.java)
                .setData(Uri.parse("timeleft://widget/$id"))
                .putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, id)
            views.setOnClickPendingIntent(
                android.R.id.background,
                PendingIntent.getActivity(context, id, open, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT),
            )
            return views
        }

        /** "9h 21m" with large digits and small units. */
        private fun bigText(left: Duration): CharSequence = SpannableStringBuilder().apply {
            Countdown.parts(left).forEachIndexed { i, part ->
                if (i > 0) append(" ")
                append(part.number)
                val from = length
                append(part.unit)
                setSpan(RelativeSizeSpan(0.5f), from, length, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
            }
        }
    }
}
