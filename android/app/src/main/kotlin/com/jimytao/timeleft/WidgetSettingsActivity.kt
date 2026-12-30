package com.jimytao.timeleft

import android.appwidget.AppWidgetManager
import android.content.Intent
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.material3.Button
import androidx.compose.material3.Text
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier

/** Settings of one widget. Opens when the widget is tapped, or from "Reconfigure" on the home screen. */
class WidgetSettingsActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val id = intent.getIntExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, AppWidgetManager.INVALID_APPWIDGET_ID)
        if (id == AppWidgetManager.INVALID_APPWIDGET_ID) { finish(); return }
        // The defaults are usable, so leaving with Back still adds the widget.
        setResult(RESULT_OK, Intent().putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, id))
        enableEdgeToEdge()
        val settings = Settings(this)

        setContent {
            var own by remember { mutableStateOf(settings.ownTarget(id)) }
            fun save(target: Target?) {
                own = target
                settings.setOwnTarget(id, target)
                CountdownWidget.updateAll(this)
            }

            Screen("Widget settings") {
                Card { Summary(own ?: settings.appTarget, settings.othersFor(id)) }
                Card {
                    SwitchRow("Same target as the app", own == null) { save(if (it) null else settings.appTarget) }
                    own?.let { TargetFields(it, ::save) }
                    Hint("Your other times come from the app.")
                }
                Button({ finish() }, Modifier.fillMaxWidth()) { Text("Done") }
            }
        }
    }

    override fun onStop() {
        super.onStop()
        CountdownWidget.updateAll(this)
    }
}
