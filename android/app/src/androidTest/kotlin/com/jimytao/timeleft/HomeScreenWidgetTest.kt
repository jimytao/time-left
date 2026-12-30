package com.jimytao.timeleft

import android.content.Intent
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import androidx.test.uiautomator.By
import androidx.test.uiautomator.BySelector
import androidx.test.uiautomator.UiDevice
import androidx.test.uiautomator.UiObject2
import androidx.test.uiautomator.Until
import org.junit.Assert.assertNotEquals
import org.junit.Assert.assertNotNull
import org.junit.Test
import org.junit.runner.RunWith
import java.io.File
import java.util.regex.Pattern

/** Adds the widget to a real home screen, the way a person would. */
@RunWith(AndroidJUnit4::class)
class HomeScreenWidgetTest {
    private val context = InstrumentationRegistry.getInstrumentation().targetContext
    private val device = UiDevice.getInstance(InstrumentationRegistry.getInstrumentation())
    private val number = By.res(context.packageName, "number")

    @Test fun addWatchAndEditWidget() {
        context.startActivity(Intent(context, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TASK))
        find(By.text("Add the widget"))
        snap("1-app")
        find(By.text("Add the widget")).click()
        find(By.text(Pattern.compile("add (to home screen|automatically)", Pattern.CASE_INSENSITIVE))).click()
        Thread.sleep(2000)
        device.pressHome()

        val before = find(number).text
        assertNotNull(device.findObject(By.textContains("bedtime")))
        snap("2-home")

        // The alarm must redraw the widget when the next minute starts, with the app in the background.
        Thread.sleep(63_000)
        assertNotEquals("The widget did not move on after a minute", before, find(number).text)

        find(number).click()
        find(By.text("Same target as the app")).click()
        find(By.text("Seconds on the widget")).click()
        find(By.text("bedtime")).text = "dinner"
        device.waitForIdle()
        snap("3-widget-settings")
        device.pressHome()
        val ticking = find(By.res(context.packageName, "ticking"))
        find(By.textContains("dinner"))
        val second = ticking.text
        Thread.sleep(2500)
        assertNotEquals("The seconds do not tick", second, ticking.text)
        snap("4-home-seconds")
    }

    private fun find(what: BySelector): UiObject2 = device.wait(Until.findObject(what), 15_000) ?: run {
        snap("missing")
        device.dumpWindowHierarchy(File(context.getExternalFilesDir(null), "missing.xml"))
        throw AssertionError("Not on screen: $what")
    }

    private fun snap(name: String) {
        device.takeScreenshot(File(context.getExternalFilesDir(null), "$name.png"))
    }
}
