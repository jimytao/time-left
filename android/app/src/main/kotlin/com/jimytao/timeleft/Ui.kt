package com.jimytao.timeleft

import android.app.TimePickerDialog
import android.text.format.DateFormat
import androidx.compose.foundation.background
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawingPadding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.toggleable
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.FilledTonalButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Surface
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.produceState
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.colorResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlinx.coroutines.delay
import java.time.Duration
import java.time.ZonedDateTime
import java.util.Calendar
import java.util.Date

@Composable
fun Screen(title: String, content: @Composable ColumnScope.() -> Unit) {
    val dark = isSystemInDarkTheme()
    val accent = colorResource(R.color.calm)
    val colors = if (dark) {
        darkColorScheme(primary = accent, onPrimary = Color(0xFF06251F), background = Color(0xFF101216), surface = colorResource(R.color.surface),
            onSurface = colorResource(R.color.text), onBackground = colorResource(R.color.text), onSurfaceVariant = colorResource(R.color.dim),
            secondaryContainer = Color(0xFF2C313A), onSecondaryContainer = colorResource(R.color.text), error = colorResource(R.color.urgent))
    } else {
        lightColorScheme(primary = Color(0xFF1F7A6C), background = Color(0xFFF3F4F6), surface = colorResource(R.color.surface),
            onSurface = colorResource(R.color.text), onBackground = colorResource(R.color.text), onSurfaceVariant = colorResource(R.color.dim),
            secondaryContainer = Color(0xFFE6F1EF), onSecondaryContainer = Color(0xFF14524A), error = colorResource(R.color.urgent))
    }
    MaterialTheme(colors) {
        Surface(Modifier.fillMaxSize(), color = MaterialTheme.colorScheme.background) {
            Column(
                Modifier.safeDrawingPadding().imePadding().verticalScroll(rememberScrollState()).padding(horizontal = 20.dp, vertical = 16.dp),
                verticalArrangement = Arrangement.spacedBy(12.dp),
            ) {
                Text(title, Modifier.semantics { heading() }, style = MaterialTheme.typography.headlineSmall)
                content()
            }
        }
    }
}

@Composable
fun Card(content: @Composable ColumnScope.() -> Unit) {
    Surface(Modifier.fillMaxWidth(), shape = RoundedCornerShape(20.dp)) {
        Column(Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(10.dp), content = content)
    }
}

@Composable
fun Section(title: String) =
    Text(title, Modifier.padding(start = 4.dp, top = 8.dp).semantics { heading() }, style = MaterialTheme.typography.titleSmall)

@Composable
fun Hint(text: String, error: Boolean = false) = Text(
    text, color = if (error) MaterialTheme.colorScheme.error else MaterialTheme.colorScheme.onSurfaceVariant,
    style = MaterialTheme.typography.bodyMedium,
)

@Composable
fun Summary(target: Target, extras: List<TimePoint>) {
    val now by produceState(ZonedDateTime.now()) {
        while (true) { delay(1000L - System.currentTimeMillis() % 1000); value = ZonedDateTime.now() }
    }
    val day = target.day(now)
    val left = day.remaining(now)
    val urgency = Countdown.urgency(left)
    val color = colorResource(when (urgency) {
        Countdown.Urgency.CALM -> R.color.calm
        Countdown.Urgency.SOON -> R.color.soon
        Countdown.Urgency.URGENT -> R.color.urgent
    })

    Hint(Countdown.label(target.name, left <= Duration.ZERO))
    Text(
        buildAnnotatedString {
            Countdown.parts(left, seconds = true).forEachIndexed { i, part ->
                if (i > 0) append(" ")
                append(part.number)
                withStyle(SpanStyle(fontSize = 22.sp)) { append(part.unit) }
            }
        },
        color = if (urgency == Countdown.Urgency.CALM) MaterialTheme.colorScheme.onSurface else color,
        fontSize = 46.sp, lineHeight = 52.sp, fontWeight = FontWeight.Medium, maxLines = 1,
        style = MaterialTheme.typography.displayMedium.copy(fontFeatureSettings = "tnum"),
    )
    Box(Modifier.fillMaxWidth().height(8.dp).clip(CircleShape).background(colorResource(R.color.track))) {
        Box(Modifier.fillMaxWidth(day.fraction(now).toFloat()).fillMaxHeight().clip(CircleShape).background(color))
    }
    val context = LocalContext.current
    for (other in othersAt(now, target.resetMinutes, extras)) {
        val rowColor = if (other.over) MaterialTheme.colorScheme.onSurfaceVariant else MaterialTheme.colorScheme.onSurface
        Row(horizontalArrangement = Arrangement.spacedBy(12.dp), verticalAlignment = Alignment.CenterVertically) {
            Text(other.name, Modifier.weight(1f), rowColor, maxLines = 1)
            Hint(DateFormat.getTimeFormat(context).format(Date.from(other.at.toInstant())))
            Text(other.text, color = rowColor, fontWeight = FontWeight.SemiBold)
        }
    }
}

@Composable
fun TargetFields(target: Target, onChange: (Target) -> Unit) {
    OutlinedTextField(target.name, { onChange(target.copy(name = it.take(30))) }, Modifier.fillMaxWidth(), singleLine = true, label = { Text("Until") })
    TimeRow("Time", target.targetMinutes) { onChange(target.copy(targetMinutes = it)) }
    TimeRow("A new day starts at", target.resetMinutes) { onChange(target.copy(resetMinutes = it)) }
    if (Countdown.needsLaterReset(target.resetMinutes, target.targetMinutes)) {
        Hint("Your target is after midnight. Start the new day at about 6:00, or this will read as overdue all day.", error = true)
    }
    SwitchRow("Seconds on the widget", target.showSeconds) { onChange(target.copy(showSeconds = it)) }
}

@Composable
private fun TimeRow(label: String, minutes: Int, onChange: (Int) -> Unit) {
    Row(verticalAlignment = Alignment.CenterVertically) {
        Text(label, Modifier.weight(1f))
        TimeButton(minutes, onChange)
    }
}

@Composable
fun TimeButton(minutes: Int, onChange: (Int) -> Unit) {
    val context = LocalContext.current
    val time = Calendar.getInstance().apply { set(Calendar.HOUR_OF_DAY, minutes / 60); set(Calendar.MINUTE, minutes % 60) }.time
    FilledTonalButton({
        TimePickerDialog(context, { _, h, m -> onChange(h * 60 + m) }, minutes / 60, minutes % 60, DateFormat.is24HourFormat(context)).show()
    }) { Text(DateFormat.getTimeFormat(context).format(time)) }
}

@Composable
fun SwitchRow(label: String, checked: Boolean, onChange: (Boolean) -> Unit) {
    Row(
        Modifier.fillMaxWidth().heightIn(min = 48.dp).toggleable(checked, role = Role.Switch, onValueChange = onChange),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Text(label, Modifier.weight(1f))
        Switch(checked, onCheckedChange = null)
    }
}
