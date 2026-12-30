package com.jimytao.timeleft

import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.material3.Button
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        val settings = Settings(this)
        val widgets = AppWidgetManager.getInstance(this)

        setContent {
            var target by remember { mutableStateOf(settings.appTarget) }
            var extras by remember { mutableStateOf(settings.extras) }
            fun saveExtras(list: List<TimePoint>) {
                extras = list
                settings.extras = list
                CountdownWidget.updateAll(this)
            }

            Screen("Time Left") {
                Card { Summary(target, extras) }

                Section("Home screen")
                Card {
                    if (widgets.isRequestPinAppWidgetSupported) {
                        Button(
                            onClick = { widgets.requestPinAppWidget(ComponentName(this@MainActivity, CountdownWidget::class.java), null, CountdownWidget.tick(this@MainActivity)) },
                            modifier = Modifier.fillMaxWidth(),
                        ) { Text("Add the widget") }
                    } else {
                        Text("Touch and hold an empty spot on the home screen, choose Widgets, then Time Left.")
                    }
                    Hint("Tap a widget to give it a target of its own. Touch and hold it to resize it: larger widgets show more of your times.")
                }

                Section("Daily target")
                Card {
                    TargetFields(target) {
                        target = it
                        settings.appTarget = it
                        CountdownWidget.updateAll(this@MainActivity)
                    }
                }

                Section("Other times")
                Card {
                    extras.forEachIndexed { i, point ->
                        fun change(new: TimePoint) = saveExtras(extras.toMutableList().also { it[i] = new })
                        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(4.dp)) {
                            OutlinedTextField(point.name, { change(point.copy(name = it)) }, Modifier.weight(1f), singleLine = true, label = { Text("Name") })
                            TimeButton(point.minutes) { change(point.copy(minutes = it)) }
                            TextButton({ saveExtras(extras.filterIndexed { j, _ -> j != i }) }) { Text("Remove") }
                        }
                    }
                    Hint("Shown under your target. Larger widgets have room for more of them. Once a time has passed, it is hidden until the next day.")
                    TextButton({ saveExtras(extras + TimePoint()) }) { Text("Add a time") }
                }

                Text("Time Left ${BuildConfig.VERSION_NAME}", Modifier.fillMaxWidth(), MaterialTheme.colorScheme.onSurfaceVariant,
                    style = MaterialTheme.typography.bodySmall, textAlign = TextAlign.Center)
            }
        }
    }

    override fun onStop() {
        super.onStop()
        CountdownWidget.updateAll(this)
    }
}
