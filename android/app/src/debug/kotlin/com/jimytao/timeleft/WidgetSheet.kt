package com.jimytao.timeleft

import android.app.Activity
import android.appwidget.AppWidgetHost
import android.appwidget.AppWidgetHostView
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.graphics.Color
import android.os.Bundle
import android.view.View
import android.view.ViewGroup
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.TextView

/** Hosts real widgets in every size, for tests. Debug builds only. */
class WidgetSheet : Activity() {
    val widgets = mutableMapOf<Pair<Int, Int>, AppWidgetHostView>()
    private lateinit var host: AppWidgetHost
    private lateinit var column: LinearLayout

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        host = AppWidgetHost(this, 1)
        column = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL; setBackgroundColor(Color.GRAY); setPadding(dp(12), dp(48), 0, 0) }
        setContentView(column)
    }

    fun showAll() {
        host.deleteHost()
        host.startListening() // Deleting the host also stops its updates.
        widgets.clear()
        column.removeAllViews()
        for (row in listOf(listOf(170 to 160, 170 to 64), listOf(360 to 160), listOf(360 to 340))) {
            val line = LinearLayout(this)
            column.addView(line)
            for (size in row) addWidget(size, line)
        }
        CountdownWidget.updateAll(this)
    }

    private fun addWidget(size: Pair<Int, Int>, line: ViewGroup) {
        val manager = AppWidgetManager.getInstance(this)
        val id = host.allocateAppWidgetId()
        val provider = ComponentName(this, CountdownWidget::class.java)
        val options = Bundle().apply {
            putInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, size.first)
            putInt(AppWidgetManager.OPTION_APPWIDGET_MAX_WIDTH, size.first)
            putInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, size.second)
            putInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT, size.second)
        }
        check(manager.bindAppWidgetIdIfAllowed(id, provider, options)) { "Not allowed to bind a widget" }
        val view = host.createView(applicationContext, id, manager.getAppWidgetInfo(id))
        view.setPadding(0, 0, 0, 0)
        line.addView(view, FrameLayout.LayoutParams(dp(size.first), dp(size.second)).let { LinearLayout.LayoutParams(it).apply { setMargins(0, 0, dp(10), dp(10)) } })
        widgets[size] = view
    }

    override fun onDestroy() { host.deleteHost(); super.onDestroy() }

    private fun dp(value: Int) = (value * resources.displayMetrics.density).toInt()
}

/** Every text that is visible inside a view. */
fun View.texts(): List<String> = when {
    visibility != View.VISIBLE -> emptyList()
    this is TextView -> listOf(text.toString())
    this is ViewGroup -> (0 until childCount).flatMap { getChildAt(it).texts() }
    else -> emptyList()
}
