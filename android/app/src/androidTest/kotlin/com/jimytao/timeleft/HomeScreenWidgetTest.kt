package com.jimytao.timeleft

import android.content.Intent
import androidx.test.core.app.ActivityScenario
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import androidx.test.uiautomator.By
import androidx.test.uiautomator.BySelector
import androidx.test.uiautomator.UiDevice
import androidx.test.uiautomator.UiObject2
import androidx.test.uiautomator.Until
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Test
import org.junit.runner.RunWith
import java.io.File
import java.time.LocalTime
import java.util.regex.Pattern

/** Adds the widget to a real home screen, the way a person would. */
@RunWith(AndroidJUnit4::class)
class HomeScreenWidgetTest {
    private val context = InstrumentationRegistry.getInstrumentation().targetContext
    private val device = UiDevice.getInstance(InstrumentationRegistry.getInstrumentation())
    private val number = By.res(context.packageName, "number")

    @Test fun addWatchAndEditWidget() {
        val app = Intent(context, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TASK)
        context.startActivity(app)
        find(By.text("Add the widget"))
        for (i in 1..5) { if (device.hasObject(By.text("Add a time"))) break; swipeUp() }
        find(By.text("Add a time")).click()
        find(By.text("Remove"))
        context.startActivity(app)
        find(By.text("Add the widget"))
        snap("1-app")
        find(By.text("Add the widget")).click()
        // The dialog's title may say the same as the button.
        find(By.text(Pattern.compile("add (to home screen|automatically)", Pattern.CASE_INSENSITIVE)).clickable(true)).click()
        Thread.sleep(3000)
        snap("1-added")
        goHome()

        val before = find(number).text
        assertNotNull(device.findObject(By.textContains("bedtime")))
        assertNotNull("The second time is missing", device.findObject(By.text("Dinner")))
        snap("2-home")

        // The alarm must redraw the widget when the next minute starts, with the app in the background.
        // By then a time that was one minute away has passed, and makes room for the next one.
        device.waitForIdle()
        while (LocalTime.now().second > 30) Thread.sleep(500)
        val settings = Settings(context)
        settings.extras += TimePoint("Tea", LocalTime.now().let { it.hour * 60 + it.minute + 1 })
        CountdownWidget.updateAll(context)
        find(By.text("Tea"))
        Thread.sleep(63_000)
        assertNull("A time that has passed is still shown", device.findObject(By.text("Tea")))
        assertNotNull("The next time did not take its place", device.findObject(By.text("Dinner")))
        assertNotEquals("The widget did not move on after a minute", before, find(number).text)

        find(number).click()
        find(By.text("Same target as the app")).click()
        find(By.text("Seconds on the widget")).click()
        find(By.text("bedtime")).text = "sleep"
        device.waitForIdle()
        snap("3-widget-settings")
        goHome()
        val ticking = find(By.res(context.packageName, "ticking"))
        find(By.textContains("sleep"))
        val second = ticking.text
        Thread.sleep(2500)
        assertNotEquals("The seconds do not tick", second, ticking.text)
        snap("4-home-seconds")
    }

    /** The sizes a person gets by resizing, drawn by the system's own widget host. */
    @Test fun everySize() {
        val names = listOf("Lunch" to 750, "Dinner" to 1080, "Gym" to 1230, "Read" to 1335)
        val settings = Settings(context)
        InstrumentationRegistry.getInstrumentation().uiAutomation.adoptShellPermissionIdentity(android.Manifest.permission.BIND_APPWIDGET)
        ActivityScenario.launch(WidgetSheet::class.java).use { sheet ->
            for (count in listOf(0, 1, 2, 4)) {
                settings.extras = listOf(TimePoint("Breakfast", 1)) + names.take(count).map { TimePoint(it.first, it.second) }
                sheet.onActivity { it.showAll() }
                Thread.sleep(2500)
                snap("sizes-$count-others")
                sheet.onActivity { activity ->
                    for ((size, widget) in activity.widgets) {
                        val shown = names.count { (name, _) -> widget.texts().contains(name) }
                        val expected = when (size.second) { 160 -> if (size.first > 200) minOf(count, 5) else minOf(count, 1); 64 -> 0; else -> count }
                        assertEquals("$size with $count other times", expected, shown)
                        assertFalse("A time that has passed is still shown", widget.texts().contains("Breakfast"))
                    }
                }
            }
        }
        settings.extras = emptyList()
    }

    /** The system may put a new widget on the second page. */
    private fun goHome() {
        device.pressHome()
        if (device.wait(Until.hasObject(By.pkg(context.packageName)), 5_000) == true) return
        val y = device.displayHeight / 2
        device.swipe(device.displayWidth * 9 / 10, y, device.displayWidth / 10, y, 20)
        device.waitForIdle()
    }

    private fun swipeUp() = device.swipe(device.displayWidth / 2, device.displayHeight * 3 / 4, device.displayWidth / 2, device.displayHeight / 4, 30)

    private fun find(what: BySelector): UiObject2 = device.wait(Until.findObject(what), 15_000) ?: run {
        snap("missing")
        device.dumpWindowHierarchy(File(context.getExternalFilesDir(null), "missing.xml"))
        File(context.getExternalFilesDir(null), "appwidgets.txt").writeText(device.executeShellCommand("dumpsys appwidget"))
        throw AssertionError("Not on screen: $what")
    }

    private fun snap(name: String) {
        device.takeScreenshot(File(context.getExternalFilesDir(null), "$name.png"))
    }
}
