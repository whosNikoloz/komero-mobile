package ge.komero.komero_mobile.widgets

import android.app.Activity
import android.app.AlertDialog
import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.os.Bundle
import android.view.Gravity
import android.view.View
import android.view.ViewGroup.LayoutParams.MATCH_PARENT
import android.view.ViewGroup.LayoutParams.WRAP_CONTENT
import android.view.WindowInsets
import android.widget.Button
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.Switch
import android.widget.TextView
import ge.komero.komero_mobile.R
import ge.komero.komero_mobile.widgets.WidgetPainter.Weight
import kotlin.concurrent.thread

/** Long press → the pencil: what one widget shows. */
class WidgetConfigActivity : Activity() {
    private var id = AppWidgetManager.INVALID_APPWIDGET_ID
    private lateinit var config: WidgetConfig
    private lateinit var provider: Class<out KomeroWidget>
    private lateinit var form: LinearLayout
    private var stores = emptyMap<String, String>()

    override fun attachBaseContext(base: Context) = super.attachBaseContext(WidgetStore.localized(base))

    override fun onCreate(state: Bundle?) {
        super.onCreate(state)

        id = intent.getIntExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, id)
        // Backing out of a new widget leaves none behind.
        setResult(RESULT_CANCELED, result())

        val name = AppWidgetManager.getInstance(this).getAppWidgetInfo(id)?.provider?.className
        val type = KomeroWidget.all.firstOrNull { it.name == name }

        if (type == null) {
            finish()

            return
        }

        provider = type
        config = WidgetConfig.load(this, id)
        title = getString(
            when (type) {
                NumbersWidget::class.java -> R.string.wg_numbers_title
                ListWidget::class.java -> R.string.wg_list_title
                else -> R.string.wg_shortcuts_title
            },
        )
        form = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(20), dp(8), dp(20), dp(24))
        }
        setContentView(
            ScrollView(this).apply {
                setBackgroundColor(getColor(R.color.wg_card))
                addView(form)
                setOnApplyWindowInsetsListener { view, insets ->
                    if (android.os.Build.VERSION.SDK_INT >= 30) {
                        val bars = insets.getInsets(
                            WindowInsets.Type.systemBars() or WindowInsets.Type.displayCutout(),
                        )
                        view.setPadding(bars.left, bars.top, bars.right, bars.bottom)
                    }
                    insets
                }
            },
        )
        show()

        if (type != ShortcutsWidget::class.java) {
            thread {
                val found = runCatching { WidgetApi(applicationContext, null).stores() }.getOrNull()

                runOnUiThread {
                    if (!isDestroyed && found != null && found.size > 1) {
                        stores = found
                        show()
                    }
                }
            }
        }
    }

    private fun result() = Intent().putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, id)

    private fun set(next: WidgetConfig) {
        config = next
        show()
    }

    private fun show() {
        form.removeAllViews()
        form.addView(label(title.toString(), 24f, R.color.wg_text, Weight.BOLD).apply { setPadding(0, dp(12), 0, dp(12)) })

        // Only worth asking an account with more than one store.
        if (stores.isNotEmpty()) {
            val domains = listOf<String?>(null) + stores.keys
            choice(
                R.string.wg_store, domains.map { stores[it] ?: getString(R.string.wg_store_current) },
                domains.indexOf(config.store).coerceAtLeast(0),
            ) { set(config.copy(store = domains[it], storeName = stores[domains[it]])) }
        }

        when (provider) {
            NumbersWidget::class.java -> {
                choice(R.string.wg_period, Period.entries, config.period) { set(config.copy(period = it)) }
                listOf(R.string.wg_number1, R.string.wg_number2, R.string.wg_number3, R.string.wg_number4)
                    .forEachIndexed { i, label ->
                        choice(label, Metric.entries, config.metrics[i]) {
                            set(config.copy(metrics = config.metrics.replaced(i, it)))
                        }
                    }
                toggle(R.string.wg_show_chart, config.chart) { config = config.copy(chart = it) }
                toggle(R.string.wg_hide_amounts, config.hideAmounts) { config = config.copy(hideAmounts = it) }
            }
            ListWidget::class.java -> {
                choice(R.string.wg_list, ListKind.entries, config.list) { set(config.copy(list = it)) }
                toggle(R.string.wg_hide_amounts, config.hideAmounts) { config = config.copy(hideAmounts = it) }
            }
            else ->
                listOf(R.string.wg_button1, R.string.wg_button2, R.string.wg_button3, R.string.wg_button4)
                    .forEachIndexed { i, label ->
                        choice(label, Shortcut.entries, config.shortcuts[i]) {
                            set(config.copy(shortcuts = config.shortcuts.replaced(i, it)))
                        }
                    }
        }

        form.addView(
            Button(this).apply {
                text = getString(R.string.wg_save)
                typeface = WidgetPainter.typeface(context, Weight.SEMIBOLD)
                isAllCaps = false
                textSize = 16f
                setTextColor(getColor(R.color.wg_on_primary))
                setBackgroundResource(R.drawable.widget_button)
                stateListAnimator = null
                setOnClickListener { save() }
            },
            LinearLayout.LayoutParams(MATCH_PARENT, dp(50)).apply { topMargin = dp(24) },
        )
    }

    private fun save() {
        config.save(this, id)
        sendBroadcast(KomeroWidget.intent(this, provider, intArrayOf(id)))
        setResult(RESULT_OK, result())
        finish()
    }

    private fun <T> List<T>.replaced(index: Int, value: T) = mapIndexed { i, old -> if (i == index) value else old }

    // ── rows

    private fun dp(value: Int) = (value * resources.displayMetrics.density).toInt()

    private fun label(text: String, size: Float, color: Int, weight: Weight = Weight.MEDIUM) = TextView(this).apply {
        this.text = text
        typeface = WidgetPainter.typeface(context, weight)
        textSize = size
        setTextColor(getColor(color))
    }

    private fun <T : Choice> choice(label: Int, options: List<T>, selected: T, onPick: (T) -> Unit) =
        choice(label, options.map { getString(it.label) }, options.indexOf(selected)) { onPick(options[it]) }

    private fun choice(label: Int, options: List<String>, selected: Int, onPick: (Int) -> Unit) {
        val row = LinearLayout(this).apply {
            gravity = Gravity.CENTER_VERTICAL
            minimumHeight = dp(56)
            addView(label(getString(label), 16f, R.color.wg_text), LinearLayout.LayoutParams(0, WRAP_CONTENT, 1f))
            addView(
                label(options[selected], 16f, R.color.wg_primary).apply { gravity = Gravity.END },
                LinearLayout.LayoutParams(0, WRAP_CONTENT, 1f),
            )
            isClickable = true
            isFocusable = true
            setOnClickListener {
                AlertDialog.Builder(this@WidgetConfigActivity)
                    .setTitle(label)
                    .setSingleChoiceItems(options.toTypedArray(), selected) { dialog, index ->
                        dialog.dismiss()
                        onPick(index)
                    }
                    .show()
            }
        }
        add(row)
    }

    private fun toggle(label: Int, on: Boolean, onChange: (Boolean) -> Unit) = add(
        Switch(this).apply {
            text = getString(label)
            typeface = WidgetPainter.typeface(context, Weight.MEDIUM)
            textSize = 16f
            setTextColor(getColor(R.color.wg_text))
            minimumHeight = dp(56)
            isChecked = on
            setOnCheckedChangeListener { _, value -> onChange(value) }
        },
    )

    private fun add(row: View) {
        form.addView(row, LinearLayout.LayoutParams(MATCH_PARENT, WRAP_CONTENT))
        form.addView(
            View(this).apply { setBackgroundColor(getColor(R.color.wg_border)) },
            LinearLayout.LayoutParams(MATCH_PARENT, dp(1)),
        )
    }
}
