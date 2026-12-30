package com.jimytao.timeleft

import android.content.Context
import androidx.core.content.edit
import org.json.JSONArray
import org.json.JSONException
import org.json.JSONObject
import java.time.Duration
import java.time.ZonedDateTime

data class Target(
    val name: String = "bedtime",
    val targetMinutes: Int = 23 * 60 + 30,
    val resetMinutes: Int = 0,
    val showSeconds: Boolean = false,
) {
    fun day(now: ZonedDateTime) = Countdown.day(now, resetMinutes, targetMinutes)
}

data class TimePoint(val name: String = "Dinner", val minutes: Int = 18 * 60)

/** One of the smaller times under the main target. */
data class OtherTime(val name: String, val at: ZonedDateTime, val remaining: Duration) {
    val over get() = remaining <= Duration.ZERO
    val text get() = Countdown.text(remaining) + if (over) " ago" else ""
}

/** What is coming next goes first, then what has passed, latest first. A widget shows as many as it has room for. */
fun othersAt(now: ZonedDateTime, resetMinutes: Int, points: List<TimePoint>): List<OtherTime> {
    val (past, coming) = points.map {
        val day = Countdown.day(now, resetMinutes, it.minutes)
        OtherTime(it.name, day.target, day.remaining(now))
    }.partition { it.over }
    return coming.sortedBy { it.remaining } + past.sortedByDescending { it.remaining }
}

/** Widgets follow the app's target until they are given one of their own. */
class Settings(context: Context) {
    private val prefs = context.applicationContext.getSharedPreferences("settings", Context.MODE_PRIVATE)

    var appTarget: Target
        get() = readTarget("app") ?: Target()
        set(value) = writeTarget("app", value)

    var extras: List<TimePoint>
        get() = try {
            val list = JSONArray(prefs.getString("extras", "[]"))
            List(list.length()) { i -> list.getJSONObject(i).let { TimePoint(it.getString("name"), minutes(it, "minutes")) } }
        } catch (_: JSONException) { emptyList() }
        set(value) = prefs.edit {
            putString("extras", JSONArray(value.map { JSONObject().put("name", it.name).put("minutes", it.minutes) }).toString())
        }

    fun ownTarget(widgetId: Int): Target? = readTarget("widget_$widgetId")

    fun setOwnTarget(widgetId: Int, target: Target?) {
        if (target == null) prefs.edit { remove("widget_$widgetId") } else writeTarget("widget_$widgetId", target)
    }

    /** A widget that counts to its own time shows the app's main target among the others. */
    fun othersFor(widgetId: Int): List<TimePoint> {
        val own = ownTarget(widgetId) ?: return extras
        return (listOf(TimePoint(appTarget.name, appTarget.targetMinutes)) + extras).filter { it.minutes != own.targetMinutes }
    }

    private fun writeTarget(key: String, target: Target) = prefs.edit {
        putString(key, JSONObject().put("name", target.name).put("target", target.targetMinutes)
            .put("reset", target.resetMinutes).put("seconds", target.showSeconds).toString())
    }

    private fun readTarget(key: String): Target? = try {
        prefs.getString(key, null)?.let { JSONObject(it) }?.let {
            Target(it.getString("name"), minutes(it, "target"), minutes(it, "reset"), it.getBoolean("seconds"))
        }
    } catch (_: JSONException) { null }

    private fun minutes(json: JSONObject, key: String) = json.getInt(key).coerceIn(0, 24 * 60 - 1)
}
