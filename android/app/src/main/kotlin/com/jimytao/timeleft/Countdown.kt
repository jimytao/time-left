package com.jimytao.timeleft

import java.time.Duration
import java.time.LocalDate
import java.time.ZonedDateTime
import java.util.Locale
import kotlin.math.ceil

/** Pure time arithmetic, no UI. Same rules as the Windows and iOS versions. */
object Countdown {
    /** The current "day" and when its target falls. */
    data class Day(val start: ZonedDateTime, val target: ZonedDateTime) {
        fun remaining(now: ZonedDateTime): Duration = Duration.between(now, target)

        /** Share of the day that is left, 0 to 1. */
        fun fraction(now: ZonedDateTime): Double {
            val total = Duration.between(start, target).toMillis()
            return if (total <= 0) 0.0 else (remaining(now).toMillis().toDouble() / total).coerceIn(0.0, 1.0)
        }

        /** One value per hour of the day, first hour first: how much of that hour is left, 0 to 1. */
        fun hours(now: ZonedDateTime): List<Double> {
            val count = ceil(Duration.between(start, target).toMillis() / 3_600_000.0).toInt().coerceAtLeast(1)
            val left = remaining(now).toMillis() / 3_600_000.0
            return List(count) { (left - (count - 1 - it)).coerceIn(0.0, 1.0) }
        }
    }

    enum class Urgency { CALM, SOON, URGENT }

    data class Part(val number: String, val unit: String)

    /** If target and reset are the same time (e.g. both 0:00), the target is the end of the day. */
    fun day(now: ZonedDateTime, resetMinutes: Int, targetMinutes: Int): Day {
        fun moment(date: LocalDate, minutes: Int) = date.atTime(minutes / 60, minutes % 60).atZone(now.zone)
        var date = now.toLocalDate()
        if (moment(date, resetMinutes).isAfter(now)) date = date.minusDays(1)
        val start = moment(date, resetMinutes)
        var target = moment(date, targetMinutes)
        if (!target.isAfter(start)) target = moment(date.plusDays(1), targetMinutes)
        return Day(start, target)
    }

    fun urgency(remaining: Duration): Urgency = when {
        remaining < Duration.ofMinutes(30) -> Urgency.URGENT
        remaining < Duration.ofHours(2) -> Urgency.SOON
        else -> Urgency.CALM
    }

    fun parts(interval: Duration, seconds: Boolean = false): List<Part> {
        val total = interval.abs().seconds
        val h = total / 3600
        val m = total / 60 % 60
        val s = total % 60
        if (total < 60) return listOf(if (seconds) Part("$s", "s") else Part("<1", "m"))
        return buildList {
            if (h > 0) add(Part("$h", "h"))
            add(Part(if (h > 0) twoDigits(m) else "$m", "m"))
            if (seconds) add(Part(twoDigits(s), "s"))
        }
    }

    fun text(interval: Duration, seconds: Boolean = false): String =
        parts(interval, seconds).joinToString(" ") { it.number + it.unit }

    fun label(name: String, over: Boolean): String =
        (if (over) "Past " else "Until ") + name.trim().ifEmpty { "target" }

    /** A target shortly after midnight with an earlier reset would read as overdue all day. */
    fun needsLaterReset(resetMinutes: Int, targetMinutes: Int) = targetMinutes > resetMinutes && targetMinutes <= 6 * 60

    private fun twoDigits(value: Long) = String.format(Locale.ROOT, "%02d", value)
}
