package ge.komero.komero_mobile.widgets

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.appwidget.AppWidgetProviderInfo
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.res.Configuration
import android.graphics.drawable.Icon
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.text.format.DateFormat
import android.util.Log
import android.view.View
import android.widget.RemoteViews
import ge.komero.komero_mobile.MainActivity
import ge.komero.komero_mobile.R
import ge.komero.komero_mobile.widgets.WidgetPainter.Align
import ge.komero.komero_mobile.widgets.WidgetPainter.Weight
import java.util.Date
import java.util.concurrent.Executors

/**
 * The three Home Screen widgets, the same ones as in `ios/KomeroWidgets`.
 * Android redraws them every half hour; the app does it on every order.
 */
abstract class KomeroWidget : AppWidgetProvider() {
    /** Runs off the main thread; may throw [ApiFailure]. */
    internal abstract fun draw(build: WidgetBuild)

    /** Made-up numbers for the widget picker. */
    internal abstract fun sample(build: WidgetBuild)

    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) =
        refresh(context, manager, ids)

    override fun onAppWidgetOptionsChanged(
        context: Context, manager: AppWidgetManager, id: Int, options: Bundle,
    ) = refresh(context, manager, intArrayOf(id))

    override fun onDeleted(context: Context, ids: IntArray) =
        ids.forEach { WidgetConfig.delete(context, it) }

    private fun refresh(context: Context, manager: AppWidgetManager, ids: IntArray) {
        val pending = goAsync()

        workers.execute {
            try {
                for (id in ids) {
                    // One widget that cannot be drawn must not take the rest along.
                    try {
                        manager.updateAppWidget(id, views(context, manager, id))
                    } catch (e: Exception) {
                        Log.e("KomeroWidget", "could not draw $id", e)
                    }
                }
            } finally {
                pending?.finish()
            }
        }
    }

    private fun views(context: Context, manager: AppWidgetManager, id: Int): RemoteViews {
        val options = manager.getAppWidgetOptions(id)
        val portrait =
            context.resources.configuration.orientation != Configuration.ORIENTATION_LANDSCAPE
        val width = options.getInt(
            if (portrait) AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH
            else AppWidgetManager.OPTION_APPWIDGET_MAX_WIDTH,
        )
        val height = options.getInt(
            if (portrait) AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT
            else AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT,
        )
        // Some launchers report nothing until the first resize.
        val build = WidgetBuild(
            context, WidgetConfig.load(context, id), javaClass, id,
            if (width > 0) width.toFloat() else 300f, if (height > 0) height.toFloat() else 150f,
        )

        try {
            draw(build)
        } catch (e: ApiFailure) {
            build.problem(e.problem)
        }

        return build.root
    }

    companion object {
        private val workers = Executors.newFixedThreadPool(2)
        internal val all =
            listOf(NumbersWidget::class.java, ListWidget::class.java, ShortcutsWidget::class.java)

        fun intent(context: Context, type: Class<out KomeroWidget>, ids: IntArray): Intent =
            Intent(context, type).setAction(AppWidgetManager.ACTION_APPWIDGET_UPDATE)
                .putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, ids)

        fun reload(context: Context) {
            val manager = AppWidgetManager.getInstance(context) ?: return

            for (type in all) {
                val ids = manager.getAppWidgetIds(ComponentName(context, type))
                if (ids.isNotEmpty()) context.sendBroadcast(intent(context, type, ids))
            }
        }

        /** The picker shows these instead of the app's icon (Android 15+). */
        fun publishPreviews(context: Context) {
            if (Build.VERSION.SDK_INT < 35) return

            workers.execute {
                val version = context.packageManager.getPackageInfo(context.packageName, 0)
                val key = "${version.longVersionCode} ${version.lastUpdateTime} ${WidgetStore.locale(context)}"
                val prefs = WidgetStore.prefs(context)
                if (prefs.getString("previews", null) == key) return@execute

                val manager = AppWidgetManager.getInstance(context)
                // About what the picker gives a widget four cells wide.
                val width = (context.resources.configuration.smallestScreenWidthDp * 0.9f).coerceIn(280f, 480f)
                // The system allows only a few of these an hour and says so
                // with false; the next start tries again.
                val done = all.map { type ->
                    runCatching {
                        val build = WidgetBuild(
                            context, WidgetConfig(), type, 0, width,
                            width * if (type == ShortcutsWidget::class.java) 0.26f else 0.56f,
                        )
                        type.getDeclaredConstructor().newInstance().sample(build)
                        manager.setWidgetPreview(
                            ComponentName(context, type),
                            AppWidgetProviderInfo.WIDGET_CATEGORY_HOME_SCREEN, build.root,
                        )
                    }.onFailure { Log.w("KomeroWidget", "no preview", it) }.getOrDefault(false)
                }
                if (done.all { it }) prefs.edit().putString("previews", key).apply()
            }
        }

        /** Opens a screen of the app; the names are in app_route.dart. */
        fun open(context: Context, screen: String, store: String? = null): Intent {
            val uri = Uri.Builder().scheme("komero").authority("open").encodedPath("/$screen")
            if (store != null) uri.appendQueryParameter("store", store)

            return Intent(Intent.ACTION_VIEW, uri.build(), context, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }

        fun openPending(context: Context, screen: String, store: String? = null): PendingIntent =
            PendingIntent.getActivity(
                context, 0, open(context, screen, store),
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
    }
}

/**
 * One widget being put together out of drawn pieces: each is an image, so it
 * looks the same on every launcher, and each can open its own screen.
 */
internal class WidgetBuild(
    private val base: Context, val config: WidgetConfig, private val type: Class<out KomeroWidget>,
    private val id: Int, outerWidth: Float, outerHeight: Float,
) {
    /** Speaks the operator's language. */
    val context: Context = WidgetStore.localized(base)
    private val light = WidgetStore.localized(base, night = false)
    private val dark = WidgetStore.localized(base, night = true)
    private val isDark = base.resources.configuration.uiMode and
        Configuration.UI_MODE_NIGHT_MASK == Configuration.UI_MODE_NIGHT_YES

    /** One cell high: no room for a header. */
    val isStrip = outerHeight < 100
    val pad = if (isStrip) 10f else 14f
    val width = (outerWidth - pad * 2).coerceAtLeast(40f)
    val height = (outerHeight - pad * 2).coerceAtLeast(30f)

    val root = RemoteViews(base.packageName, R.layout.widget_root).apply {
        val px = (pad * base.resources.displayMetrics.density).toInt()
        setViewPadding(R.id.widget_root, px, px, px, px)
        removeAllViews(R.id.widget_content)
        setViewVisibility(R.id.widget_header_row, View.GONE)
    }

    fun openOnTap(screen: String) =
        root.setOnClickPendingIntent(R.id.widget_root, KomeroWidget.openPending(base, screen, config.store))

    private fun image(
        views: RemoteViews, view: Int, width: Float, height: Float, description: String,
        draw: WidgetPainter.() -> Unit,
    ) {
        views.setContentDescription(view, description)

        // Both themes at once: the launcher does not ask again when it changes.
        if (Build.VERSION.SDK_INT >= 31) {
            views.setIcon(
                view, "setImageIcon",
                Icon.createWithBitmap(WidgetPainter.bitmap(light, width, height, draw)),
                Icon.createWithBitmap(WidgetPainter.bitmap(dark, width, height, draw)),
            )
        } else {
            views.setImageViewBitmap(
                view, WidgetPainter.bitmap(if (isDark) dark else light, width, height, draw),
            )
        }
    }

    /** Title, the time of the numbers and the refresh button. Returns its height. */
    fun header(title: String, at: Long): Float {
        val room = width - REFRESH
        val time = DateFormat.getTimeFormat(base).format(Date(at))

        root.setViewVisibility(R.id.widget_header_row, View.VISIBLE)
        image(root, R.id.widget_header, room, REFRESH, "$title, $time") {
            // The time is what tells a number from an hour ago from one of now.
            val taken = if (room < 150) 0f else
                text(time, 0f, REFRESH / 2, room - 4, 11f, color = R.color.wg_muted, align = Align.END) + 8
            text(title, 0f, REFRESH / 2, room - 4 - taken, 13f, Weight.SEMIBOLD, R.color.wg_muted)
        }
        image(root, R.id.widget_refresh, REFRESH, REFRESH, context.getString(R.string.wg_refresh)) {
            icon(R.drawable.wg_refresh_cw, REFRESH - 16, (REFRESH - 14) / 2, 14f, R.color.wg_primary)
        }
        root.setOnClickPendingIntent(
            R.id.widget_refresh,
            refreshIntent(),
        )

        return REFRESH
    }

    fun piece(
        height: Float, description: String, screen: String? = null, width: Float = this.width,
        layout: Int = R.layout.widget_piece, into: RemoteViews = root, draw: WidgetPainter.() -> Unit,
    ) {
        val views = RemoteViews(base.packageName, layout)

        image(views, R.id.widget_piece, width, height, description, draw)
        if (screen != null) {
            views.setOnClickPendingIntent(
                R.id.widget_piece, KomeroWidget.openPending(base, screen, config.store),
            )
        }
        into.addView(R.id.widget_content, views)
    }

    fun row(fill: (RemoteViews) -> Unit) {
        val views = RemoteViews(base.packageName, R.layout.widget_row)
        fill(views)
        root.addView(R.id.widget_content, views)
    }

    /** Asks for this widget's numbers again. */
    private fun refreshIntent() = PendingIntent.getBroadcast(
        base, id, KomeroWidget.intent(base, type, intArrayOf(id)),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )

    /**
     * Nothing to show, and what to do about it. Drawn edge to edge, so the
     * line can run off the side.
     */
    fun problem(problem: Problem) {
        val signedOut = problem == Problem.SIGNED_OUT
        val title = context.getString(problem.text)
        val about = if (signedOut) context.getString(R.string.wg_signed_out_about) else ""
        val button = problem.button?.let { context.getString(it) }
        val w = width + pad * 2
        val h = height + pad * 2
        val edge = if (w < 110) 10f else 18f

        root.setViewPadding(R.id.widget_root, 0, 0, 0, 0)
        if (problem == Problem.UNREACHABLE) {
            root.setOnClickPendingIntent(R.id.widget_root, refreshIntent())
        } else {
            openOnTap("home")
        }

        fun WidgetPainter.badge(left: Float, top: Float, size: Float) {
            if (signedOut) return mark(left, top, size)

            dot(left + size / 2, top + size / 2, size / 2, R.color.wg_tile)
            icon(problem.icon, left + size * 0.25f, top + size * 0.25f, size * 0.5f, R.color.wg_primary)
        }

        piece(h, listOf(title, about).filter { it.isNotEmpty() }.joinToString(), width = w) {
            when {
                // No room for the words; they are still read out.
                w < 110 -> badge(w / 2 - 20, h / 2 - 20, 40f)

                h < 160 -> {
                    val size = 36f
                    val right = if (button != null && w >= 260) {
                        w - edge - pill(button, edge, h / 2 - 17, w - edge, 34f, Align.END) - 10
                    } else w - edge
                    val left = edge + size + 10

                    badge(edge, h / 2 - size / 2, size)
                    if (about.isNotEmpty() && fits(about, right - left, 11.5f, 0.85f)) {
                        text(title, left, h / 2 - 9, right, 14f, Weight.BOLD, least = 0.8f)
                        text(about, left, h / 2 + 10, right, 11.5f, color = R.color.wg_muted, least = 0.85f)
                    } else {
                        text(title, left, h / 2, right, 14f, Weight.BOLD, least = 0.7f)
                    }
                }

                else -> {
                    val size = 38f
                    var bottom = h - edge

                    if (button != null) {
                        pill(button, edge, bottom - 36, w - edge, 36f)
                        bottom -= 36 + 12
                    }
                    if (about.isNotEmpty() && h >= 175 && fits(about, w - edge * 2, 12f, 0.85f)) {
                        text(about, edge, bottom - 7, w - edge, 12f, color = R.color.wg_muted, least = 0.85f)
                        bottom -= 14 + 4
                    }
                    val top = wrapped(title, edge, bottom, w - edge, if (w < 220) 16f else 19f, Weight.BOLD, R.color.wg_text)

                    // Not a figure of anyone's store: a hint of what will be here.
                    if (signedOut) {
                        val tall = top - edge - size > 110

                        faded(0.45f) {
                            trend(
                                HINT, if (tall) 0f else edge + size + 14,
                                if (tall) edge + size + 12 else edge, w + 2, top - 6,
                            )
                        }
                    }
                    badge(edge, edge, size)
                }
            }
        }
    }

    companion object {
        const val REFRESH = 24f
        private val HINT = listOf(3.0, 5.0, 4.0, 7.0, 6.0, 8.5, 10.0)
    }
}

class NumbersWidget : KomeroWidget() {
    override fun draw(build: WidgetBuild) =
        show(build, WidgetLoader.numbers(build.context, build.config))

    override fun sample(build: WidgetBuild) = show(
        build,
        Numbers(
            mapOf(
                Metric.REVENUE to 2480.0, Metric.ORDERS to 18.0, Metric.PENDING to 5.0,
                Metric.LOW_STOCK to 7.0,
            ),
            listOf(1200.0, 1850.0, 1400.0, 2300.0, 1950.0, 2700.0, 2480.0),
            System.currentTimeMillis(),
        ),
    )

    private fun show(build: WidgetBuild, numbers: Numbers) = with(build) {
        val first = config.metrics[0]
        val rest = config.metrics.drop(1)
        fun label(metric: Metric) = context.getString(metric.label)
        fun value(metric: Metric, compact: Boolean = false) =
            Format.metric(context, metric, numbers, config, compact)
        fun spoken(metrics: List<Metric>) = metrics.joinToString { "${label(it)}: ${value(it)}" }

        openOnTap(first.screen)

        if (isStrip) {
            // As many as fit side by side; the first always does.
            val shown = config.metrics.take((width / 85).toInt().coerceIn(1, 4))
            val cell = width / shown.size

            piece(height, spoken(shown)) {
                shown.forEachIndexed { i, metric ->
                    val right = cell * (i + 1) - 8
                    text(value(metric, cell < 100), cell * i, height / 2 - 9, right, if (i == 0) 22f else 18f, Weight.BOLD, least = 0.4f)
                    text(label(metric), cell * i, height / 2 + 12, right, 11f, color = R.color.wg_muted, least = 0.8f)
                }
            }

            return@with
        }

        val title = listOfNotNull(context.getString(config.period.label), config.storeName)
        val body = height - header(title.joinToString(" · "), numbers.at)

        fun WidgetPainter.headline(top: Float, right: Float, size: Float) {
            text(value(first, right < 90), 0f, top + size * 0.5f, right, size, Weight.BOLD, least = 0.4f)
            text(label(first), 0f, top + size + 11, right, 12f, color = R.color.wg_muted)
        }

        fun WidgetPainter.figure(metric: Metric, left: Float, right: Float, bottom: Float) {
            text(value(metric, right - left < 60), left, bottom - 26, right, 17f, Weight.SEMIBOLD, least = 0.4f)
            text(label(metric), left, bottom - 7, right, 11f, color = R.color.wg_muted, least = 0.8f)
        }

        fun WidgetPainter.line(metric: Metric, left: Float, middle: Float) {
            icon(metric.icon, left, middle - 8, 16f, metric.tint)
            val taken = text(value(metric), left + 60, middle, width, 14f, Weight.SEMIBOLD, align = Align.END)
            text(label(metric), left + 24, middle, width - taken - 8, 13f, least = 0.8f)
        }

        val chart = config.chart && !config.hideAmounts

        // The line is always revenue; beside another number it has to say so.
        fun WidgetPainter.trend(left: Float, top: Float, bottom: Float) {
            val captioned = first != Metric.REVENUE

            if (captioned) {
                text(label(Metric.REVENUE), left, top + 6, width, 11f, color = R.color.wg_muted, align = Align.END)
            }
            trend(numbers.days, left, if (captioned) top + 18 else top, width, bottom)
        }

        when {
            width < 190 -> piece(body, spoken(config.metrics.take(2))) {
                // Taller than a square: the chart fills what is left between.
                headline(4f, width, 30f)
                if (body > 170 && chart) trend(0f, 62f, body - 50)
                if (body > 90) figure(rest[0], 0f, width, body)
            }

            // Below 250 the rows of the tall layout leave the chart no room.
            body < (if (chart) 250 else 190) -> piece(body, spoken(config.metrics)) {
                val middle = if (chart) width * 0.56f else width * 0.44f

                headline(if (body > 100) 6f else 0f, middle, if (body > 100) 30f else 26f)
                if (chart) {
                    if (body > 80) {
                        figure(rest[0], 0f, middle / 2 - 6, body)
                        figure(rest[1], middle / 2, middle, body)
                    }
                    trend(middle + 12, 6f, body - 4)
                } else {
                    val step = body / rest.size
                    rest.forEachIndexed { i, metric ->
                        if (i > 0) hairline(middle + 12, step * i, width)
                        line(metric, middle + 12, step * (i + 0.5f))
                    }
                }
            }

            else -> {
                val row = 40f
                val top = body - row * rest.size

                piece(top, spoken(listOf(first))) {
                    headline(8f, width, 40f)
                    if (chart && top > 100) trend(0f, 72f, top - 8)
                }
                rest.forEach { metric ->
                    piece(row, spoken(listOf(metric)), metric.screen) {
                        hairline(0f, 0f, width)
                        line(metric, 0f, row / 2)
                    }
                }
            }
        }
    }
}

class ListWidget : KomeroWidget() {
    override fun draw(build: WidgetBuild) = show(build, WidgetLoader.rows(build.context, build.config))

    override fun sample(build: WidgetBuild) = with(build) {
        val rows = listOf(
            Triple("Nino B.", R.string.wg_status_pending, R.color.wg_warning),
            Triple("Giorgi K.", R.string.wg_status_paid, R.color.wg_success),
            Triple("Ana M.", R.string.wg_status_shipped, R.color.wg_primary),
        ).mapIndexed { i, (name, status, tone) ->
            ListRow(name, context.getString(status), Format.money(context, 149.0 - i * 20), true, tone, "orders")
        }

        show(this, Rows(rows, null, System.currentTimeMillis()))
    }

    private fun show(build: WidgetBuild, data: Rows) = with(build) {
        val kind = config.list
        val label = context.getString(kind.label)
        val counted = if (data.total == null) label else "$label · ${data.total}"
        fun amount(row: ListRow) =
            if (row.isMoney && config.hideAmounts) Format.HIDDEN else row.trailing

        openOnTap(kind.screen)

        if (isStrip) {
            val first = data.rows.firstOrNull()

            piece(height, listOfNotNull(counted, first?.title).joinToString()) {
                when {
                    width < 110 && data.total != null -> {
                        text("${data.total}", 0f, height / 2 - 9, width, 22f, Weight.BOLD, least = 0.4f)
                        text(label, 0f, height / 2 + 12, width, 11f, color = R.color.wg_muted, least = 0.8f)
                    }
                    first == null -> {
                        text(counted, 0f, height / 2 - 9, width, 12f, Weight.SEMIBOLD, R.color.wg_muted)
                        text(context.getString(R.string.wg_empty), 0f, height / 2 + 11, width, 14f)
                    }
                    else -> {
                        text(counted, 0f, height / 2 - 10, width, 12f, Weight.SEMIBOLD, R.color.wg_muted)
                        val taken = text(amount(first), 0f, height / 2 + 11, width, 14f, Weight.SEMIBOLD, align = Align.END)
                        text(first.title, 0f, height / 2 + 11, width - taken - 8, 14f)
                    }
                }
            }

            return@with
        }

        val title = listOfNotNull(counted, config.storeName).joinToString(" · ")
        val body = height - header(title, data.at)

        if (data.rows.isEmpty()) {
            val empty = context.getString(R.string.wg_empty)
            piece(body, empty) {
                text(empty, 0f, body / 2, width, 14f, color = R.color.wg_muted, align = Align.CENTER)
            }

            return@with
        }

        val narrow = width < 190
        // 32 is one line, 42 two. Never more than ten: a widget is one parcel
        // of images with a size limit.
        val fit = (body / (if (narrow) 30f else 40f)).toInt().coerceIn(1, 10)
        val shown = data.rows.take(fit)
        val row = (body / shown.size).coerceAtMost(if (narrow) 38f else 48f)

        shown.forEachIndexed { i, item ->
            val spoken = listOf(item.title, item.subtitle, amount(item)).filter { it.isNotEmpty() }

            piece(row, spoken.joinToString(), item.screen) {
                val left = if (narrow) 0f else 18f
                val two = !narrow && item.subtitle.isNotEmpty()

                if (i > 0) hairline(0f, 0f, width)
                if (!narrow) dot(4f, row / 2, 3.5f, item.tone)
                val taken = text(amount(item), left, row / 2, width, 14f, Weight.SEMIBOLD, align = Align.END)
                val right = width - taken - 8
                text(item.title, left, if (two) row / 2 - 8 else row / 2, right, 14f)
                if (two) text(item.subtitle, left, row / 2 + 9, right, 11.5f, color = R.color.wg_muted)
            }
        }
    }
}

class ShortcutsWidget : KomeroWidget() {
    override fun draw(build: WidgetBuild) = sample(build)

    override fun sample(build: WidgetBuild) = with(build) {
        val gap = 8f
        // Four across, two by two, or as many as one narrow row can take.
        val columns = when {
            width >= 230 -> if (height > 190) 2 else 4
            width >= 110 -> 2
            else -> 1
        }
        val rows = when {
            columns == 4 -> 1
            height >= 110 -> 4 / columns.coerceAtLeast(2)
            else -> 1
        }.coerceAtLeast(1)
        val shown = config.shortcuts.take(columns * rows)
        val tileWidth = (width - gap * (columns - 1)) / columns
        val tileHeight = (height - gap * (rows - 1)) / rows

        openOnTap(shown[0].screen)
        shown.chunked(columns).forEachIndexed { index, line ->
            row { into ->
                line.forEachIndexed { i, shortcut ->
                    val label = context.getString(shortcut.label)
                    // The gaps are part of the images, so tiles stay equal.
                    piece(
                        tileHeight + if (index < rows - 1) gap else 0f, label, shortcut.screen,
                        width = tileWidth + if (i < line.size - 1) gap else 0f, into = into,
                        layout = R.layout.widget_tile,
                    ) {
                        val labelled = tileHeight >= 56
                        val size = (tileHeight * 0.32f).coerceIn(20f, 34f)
                        val top = (tileHeight - size - if (labelled) 18 else 0) / 2

                        tile(tileWidth, tileHeight)
                        icon(shortcut.icon, (tileWidth - size) / 2, top, size, R.color.wg_primary)
                        if (labelled) {
                            text(label, 4f, top + size + 12, tileWidth - 4, 12f, Weight.SEMIBOLD, align = Align.CENTER, least = 0.4f)
                        }
                    }
                }
            }
        }
    }
}
