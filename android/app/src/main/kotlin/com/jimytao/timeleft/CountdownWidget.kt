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
import kotlin.math.roundToInt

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

    /** The size of a widget in dp, and what fits in it. */
    private class Room(width: Int, private val height: Int) {
        val low = height in 1..90
        val tall = height >= 260
        val wide = width >= 250 && !tall
        val sideRows = ((height - 24) / 27).coerceIn(1, 5)
        fun hasTallHours(others: Int) = height >= 280 + 38 * others
        fun rowsBelow(hours: Boolean) = if (tall) ((height - (if (hours) 210 else 150)) / 38).coerceIn(1, 8) else 1
    }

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
                val others = othersAt(now, target.resetMinutes, settings.othersFor(id))
                // In portrait, a widget is as narrow and as tall as these two say.
                val options = manager.getAppWidgetOptions(id)
                val width = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 0)
                val height = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT, 0)
                manager.updateAppWidget(id, render(context, id, target, others, now, Room(width, height)))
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

        /** Redraws every widget. In the foreground, so that a busy phone does not leave a new widget empty for long. */
        fun tick(context: Context): PendingIntent = PendingIntent.getBroadcast(
            context, 0, Intent(context, CountdownWidget::class.java).setAction(ACTION_TICK).addFlags(Intent.FLAG_RECEIVER_FOREGROUND),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )

        private fun render(context: Context, id: Int, target: Target, others: List<OtherTime>, now: ZonedDateTime, room: Room): RemoteViews {
            val day = target.day(now)
            val left = day.remaining(now)
            val over = left <= Duration.ZERO
            val urgency = Countdown.urgency(left)
            val views = RemoteViews(context.packageName, R.layout.widget)

            views.setTextViewText(R.id.label, Countdown.label(target.name, over))
            views.setTextViewText(R.id.time, clock(context, day.target))
            show(views, R.id.label, !room.low)

            val nothingBelow = room.wide || others.isEmpty()
            show(views, R.id.footer, !room.low && (room.tall || nothingBelow))
            show(views, R.id.share, room.tall || (room.wide && others.isEmpty()))
            views.setTextViewText(R.id.share, "${(day.fraction(now) * 100).roundToInt()}% of the day left")

            // Beside the target on a wide widget, under it on the others.
            views.removeAllViews(R.id.side)
            views.removeAllViews(R.id.below)
            show(views, R.id.side, room.wide && others.isNotEmpty())
            show(views, R.id.below, !nothingBelow && !room.low)
            val hours = room.tall && others.size <= 2
            if (room.wide) {
                val row = if (others.size <= 2 && !room.low) R.layout.other_block else R.layout.other_row
                others.take(room.sideRows).forEach { views.addView(R.id.side, otherRow(context, row, it)) }
            } else {
                val row = if (room.tall) R.layout.other_row_large else R.layout.other_row
                others.take(room.rowsBelow(hours)).forEach { views.addView(R.id.below, otherRow(context, row, it)) }
            }

            views.removeAllViews(R.id.hours)
            show(views, R.id.hours, hours)
            if (hours) addHours(context, views, day.hours(now), urgency, if (room.hasTallHours(others.size)) R.layout.hour_row_tall else R.layout.hour_row)

            // With seconds, the launcher does the ticking itself, so the app never has to run every second.
            views.setViewVisibility(R.id.number, if (target.showSeconds) View.GONE else View.VISIBLE)
            views.setViewVisibility(R.id.ticking, if (target.showSeconds) View.VISIBLE else View.GONE)
            views.setTextViewText(R.id.number, bigText(left))
            views.setContentDescription(R.id.number, Countdown.text(left))
            views.setChronometerCountDown(R.id.ticking, !over)
            views.setChronometer(R.id.ticking, SystemClock.elapsedRealtime() + left.toMillis(), null, target.showSeconds)

            for (view in intArrayOf(R.id.number, R.id.ticking)) setTextColor(context, views, view, numberColor(urgency))

            val bars = mapOf(Countdown.Urgency.CALM to R.id.bar_calm, Countdown.Urgency.SOON to R.id.bar_soon, Countdown.Urgency.URGENT to R.id.bar_urgent)
            for ((level, bar) in bars) {
                views.setViewVisibility(bar, if (level == urgency && !hours) View.VISIBLE else View.GONE)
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

        private fun otherRow(context: Context, layout: Int, other: OtherTime) = RemoteViews(context.packageName, layout).apply {
            setTextViewText(R.id.name, other.name)
            setTextViewText(R.id.value, other.text)
            setTextColor(context, this, R.id.value, if (other.over) R.color.dim else numberColor(Countdown.urgency(other.remaining)))
            if (layout != R.layout.other_block) setTextColor(context, this, R.id.name, if (other.over) R.color.dim else R.color.text)
            if (layout == R.layout.other_row_large) setTextViewText(R.id.clock, clock(context, other.at))
        }

        /** The day as blocks of one hour, twelve in a row. Hours that are gone are empty. */
        private fun addHours(context: Context, views: RemoteViews, hours: List<Double>, urgency: Countdown.Urgency, rowLayout: Int) {
            val block = when (urgency) {
                Countdown.Urgency.CALM -> R.layout.hour_calm
                Countdown.Urgency.SOON -> R.layout.hour_soon
                Countdown.Urgency.URGENT -> R.layout.hour_urgent
            }
            for (part in hours.chunked(12)) {
                val row = RemoteViews(context.packageName, rowLayout)
                for (i in 0 until 12) {
                    val hour = RemoteViews(context.packageName, block)
                    if (i < part.size) hour.setProgressBar(R.id.hour, 100, (part[i] * 100).roundToInt(), false)
                    else hour.setViewVisibility(R.id.hour, View.INVISIBLE)
                    row.addView(R.id.hour_row, hour)
                }
                views.addView(R.id.hours, row)
            }
        }

        private fun numberColor(urgency: Countdown.Urgency) = when (urgency) {
            Countdown.Urgency.CALM -> R.color.text
            Countdown.Urgency.SOON -> R.color.soon
            Countdown.Urgency.URGENT -> R.color.urgent
        }

        private fun setTextColor(context: Context, views: RemoteViews, view: Int, color: Int) {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) views.setColor(view, "setTextColor", color)
            else views.setTextColor(view, context.getColor(color))
        }

        private fun show(views: RemoteViews, view: Int, visible: Boolean) =
            views.setViewVisibility(view, if (visible) View.VISIBLE else View.GONE)

        private fun clock(context: Context, at: ZonedDateTime): String =
            DateFormat.getTimeFormat(context).format(Date.from(at.toInstant()))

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
