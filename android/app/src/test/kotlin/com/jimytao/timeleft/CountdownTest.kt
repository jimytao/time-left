package com.jimytao.timeleft

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import java.time.Duration
import java.time.LocalDateTime
import java.time.ZoneId

class CountdownTest {
    private fun at(text: String) = LocalDateTime.parse(text).atZone(ZoneId.of("Australia/Melbourne"))

    private fun left(now: String, reset: Int, target: Int): String {
        val rest = Countdown.day(at(now), reset, target).remaining(at(now))
        return (if (rest.isNegative) "-" else "") + Countdown.text(rest, seconds = true)
    }

    @Test fun remaining() {
        assertEquals("9h 30m 00s", left("2026-06-10T14:00:00", 0, 1410))
        assertEquals("23h 29m 59s", left("2026-06-10T00:00:01", 0, 1410))
        assertEquals("30s", left("2026-06-10T23:29:30", 0, 1410))
        assertEquals("-15m 00s", left("2026-06-10T23:45:00", 0, 1410))
    }

    @Test fun midnightTargetCountsToEndOfDay() {
        assertEquals("1h 50m 00s", left("2026-06-10T22:10:00", 0, 0))
        assertEquals("24h 00m 00s", left("2026-06-10T00:00:00", 0, 0))
    }

    @Test fun targetAfterMidnight() {
        assertEquals("3h 00m 00s", left("2026-06-10T22:00:00", 300, 60))
        assertEquals("30m 00s", left("2026-06-11T00:30:00", 300, 60))
        assertEquals("-1h 00m 00s", left("2026-06-11T02:00:00", 300, 60))
        assertTrue(Countdown.needsLaterReset(0, 60))
        assertFalse(Countdown.needsLaterReset(300, 60))
    }

    @Test fun daylightSavingChangesRealTimeLeft() {
        // Melbourne skips 02:00-03:00 on 4 October 2026.
        assertEquals("21h 30m 00s", left("2026-10-04T01:00:00", 0, 1410))
    }

    @Test fun textWithoutSeconds() {
        assertEquals("5h 03m", Countdown.text(Duration.ofSeconds(5 * 3600 + 3 * 60 + 59)))
        assertEquals("47m", Countdown.text(Duration.ofSeconds(47 * 60 + 10)))
        assertEquals("<1m", Countdown.text(Duration.ofSeconds(59)))
    }

    @Test fun urgency() {
        assertEquals(Countdown.Urgency.CALM, Countdown.urgency(Duration.ofHours(2)))
        assertEquals(Countdown.Urgency.SOON, Countdown.urgency(Duration.ofHours(2).minusSeconds(1)))
        assertEquals(Countdown.Urgency.URGENT, Countdown.urgency(Duration.ofMinutes(30).minusSeconds(1)))
        assertEquals(Countdown.Urgency.URGENT, Countdown.urgency(Duration.ofSeconds(-5)))
    }

    @Test fun shareOfTheDay() {
        val day = Countdown.day(at("2026-06-10T12:00:00"), 0, 0)
        assertEquals(0.5, day.fraction(at("2026-06-10T12:00:00")), 0.0001)
        assertEquals(0.0, day.fraction(at("2026-06-11T00:05:00")), 0.0)
    }

    @Test fun hoursLeft() {
        val day = Countdown.day(at("2026-06-10T20:15:00"), 0, 1410)
        val hours = day.hours(at("2026-06-10T20:15:00"))
        assertEquals(24, hours.size)
        assertEquals(listOf(0.0, 0.25, 1.0, 1.0, 1.0), hours.takeLast(5))
        assertEquals(0.0, day.hours(at("2026-06-10T23:45:00")).sum(), 0.0)
    }

    @Test fun otherTimesAreHiddenOnceTheyHavePassed() {
        val points = listOf(TimePoint("Breakfast", 480), TimePoint("Gym", 1230), TimePoint("Lunch", 750), TimePoint("Dinner", 1080))
        val others = othersAt(at("2026-06-10T17:00:00"), 0, points)
        assertEquals(listOf("Dinner", "Gym"), others.map { it.name })
        assertEquals(listOf("1h 00m", "3h 30m"), others.map { it.text })

        fun names(now: String) = othersAt(at(now), 0, points).map { it.name }
        assertEquals(listOf("Dinner", "Gym"), names("2026-06-10T17:59:59"))
        assertEquals(listOf("Gym"), names("2026-06-10T18:00:00"))
        assertEquals(emptyList<String>(), names("2026-06-10T23:59:59"))
        assertEquals(listOf("Breakfast", "Lunch", "Dinner", "Gym"), names("2026-06-11T00:00:00"))
    }
}
