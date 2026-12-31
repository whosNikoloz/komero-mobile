package ge.komero.komero_mobile.widgets

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.BitmapShader
import android.graphics.Canvas
import android.graphics.LinearGradient
import android.graphics.Matrix
import android.graphics.Paint
import android.graphics.Path
import android.graphics.Shader
import android.graphics.Typeface
import android.graphics.fonts.Font
import android.graphics.fonts.FontFamily
import android.icu.text.CompactDecimalFormat
import android.os.Build
import android.text.TextPaint
import android.text.TextUtils
import ge.komero.komero_mobile.R
import java.text.NumberFormat

object Format {
    const val HIDDEN = "••••"

    fun count(context: Context, value: Double, compact: Boolean = false): String {
        val locale = context.resources.configuration.locales[0]

        if (compact && value >= 10_000) {
            return CompactDecimalFormat
                .getInstance(locale, CompactDecimalFormat.CompactStyle.SHORT).format(value)
        }

        return NumberFormat.getInstance(locale).apply { maximumFractionDigits = 0 }.format(value)
    }

    // ponytail: always ₾, as on the app's Home; statistics carry no currency.
    fun money(context: Context, value: Double, compact: Boolean = false): String {
        val locale = context.resources.configuration.locales[0]
        val digits = if (value % 1.0 == 0.0) 0 else 2
        val number = if (compact && value >= 10_000) count(context, value, true) else
            NumberFormat.getInstance(locale).apply {
                minimumFractionDigits = digits
                maximumFractionDigits = digits
            }.format(value)

        return if (locale.language == "en") "₾$number" else "$number ₾"
    }

    fun metric(context: Context, metric: Metric, numbers: Numbers, config: WidgetConfig, compact: Boolean = false): String {
        val value = numbers.values[metric] ?: return "—"

        return when {
            metric.isMoney && config.hideAmounts -> HIDDEN
            metric.isMoney -> money(context, value, compact)
            metric == Metric.CONVERSION ->
                NumberFormat.getInstance(context.resources.configuration.locales[0])
                    .apply { maximumFractionDigits = 1 }.format(value) + "%"
            else -> count(context, value, compact)
        }
    }
}

/**
 * Draws with the app's own fonts, which a launcher will not load for a widget's
 * TextViews. All sizes are in dp; [context] carries the theme and the language.
 */
class WidgetPainter(val context: Context, private val canvas: Canvas) {
    private val density = context.resources.displayMetrics.density
    // The phone's text size, up to the app's own limit (kMaxTextScale).
    private val textScale = context.resources.configuration.fontScale.coerceAtMost(1.3f)

    enum class Weight(val file: String) {
        MEDIUM("Medium"), SEMIBOLD("SemiBold"), BOLD("Bold")
    }

    enum class Align { START, END, CENTER }

    private fun paint(size: Float, weight: Weight, color: Int) = TextPaint(Paint.ANTI_ALIAS_FLAG).apply {
        typeface = typeface(context, weight)
        // Named: TextPaint has a `density` of its own, and it is 1.
        textSize = size * this@WidgetPainter.density * textScale
        this.color = context.getColor(color)
        fontFeatureSettings = "tnum"
        if (size >= 24) letterSpacing = -0.03f
    }

    /**
     * One line of text whose capitals are centred on [middle], between [left]
     * and [right]. Too long, it gets smaller, down to [least] of its size, and is
     * only then cut: half a number is a wrong number.
     * Returns its width.
     */
    fun text(
        text: String, left: Float, middle: Float, right: Float, size: Float,
        weight: Weight = Weight.MEDIUM, color: Int = R.color.wg_text,
        align: Align = Align.START, least: Float = 1f,
    ): Float {
        val paint = paint(size, weight, color)
        val room = ((right - left) * density).coerceAtLeast(0f)

        val full = paint.measureText(text)
        // A hair under: rounding must not bring the dots back.
        if (full > room) paint.textSize *= (room / full * 0.98f).coerceIn(least, 1f)

        val shown = TextUtils.ellipsize(text, paint, room, TextUtils.TruncateAt.END).toString()
        val width = paint.measureText(shown)
        val x = when (align) {
            Align.START -> left * density
            Align.END -> right * density - width
            Align.CENTER -> (left + right) / 2 * density - width / 2
        }

        canvas.drawText(shown, x, middle * density + paint.textSize * 0.36f, paint)

        return width / density
    }

    fun icon(res: Int, left: Float, top: Float, size: Float, color: Int) {
        val drawable = context.getDrawable(res)?.mutate() ?: return

        drawable.setTint(context.getColor(color))
        drawable.setBounds(
            (left * density).toInt(), (top * density).toInt(),
            ((left + size) * density).toInt(), ((top + size) * density).toInt(),
        )
        drawable.draw(canvas)
    }

    private fun fill(color: Int) = Paint(Paint.ANTI_ALIAS_FLAG).apply { this.color = context.getColor(color) }

    fun hairline(left: Float, y: Float, right: Float) =
        canvas.drawRect(left * density, y * density, right * density, y * density + maxOf(1f, density * 0.75f), fill(R.color.wg_border))

    fun dot(x: Float, y: Float, radius: Float, color: Int) =
        canvas.drawCircle(x * density, y * density, radius * density, fill(color))

    fun tile(width: Float, height: Float) =
        canvas.drawRoundRect(0f, 0f, width * density, height * density, 12 * density, 12 * density, fill(R.color.wg_tile))

    /** The round Komero mark. */
    fun mark(left: Float, top: Float, size: Float) {
        val bitmap = BitmapFactory.decodeResource(context.resources, R.drawable.komero_mark) ?: return

        val scale = size * density / bitmap.width
        val shader = BitmapShader(bitmap, Shader.TileMode.CLAMP, Shader.TileMode.CLAMP).apply {
            setLocalMatrix(Matrix().apply {
                setScale(scale, scale)
                postTranslate(left * density, top * density)
            })
        }

        // The file is square; the app shows it round.
        canvas.drawCircle(
            (left + size / 2) * density, (top + size / 2) * density, size / 2 * density,
            Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG).apply { this.shader = shader },
        )
    }

    /** The app's filled button. Returns its width. */
    fun pill(label: String, left: Float, top: Float, right: Float, height: Float, align: Align = Align.START): Float {
        val width = (paint(13f, Weight.SEMIBOLD, R.color.wg_on_primary).measureText(label) / density + 32)
            .coerceAtMost(right - left)
        val start = if (align == Align.END) right - width else left

        canvas.drawRoundRect(
            start * density, top * density, (start + width) * density, (top + height) * density,
            10 * density, 10 * density, fill(R.color.wg_primary),
        )
        text(label, start + 8, top + height / 2, start + width - 8, 13f, Weight.SEMIBOLD, R.color.wg_on_primary, Align.CENTER, 0.7f)

        return width
    }

    /** Whether [text] shows whole in [width], made no smaller than [least]. */
    fun fits(text: String, width: Float, size: Float, least: Float = 1f): Boolean =
        paint(size, Weight.MEDIUM, R.color.wg_text).measureText(text) * least <= width * density

    /** Up to two lines, the last one ending at [bottom]. Returns their top. */
    fun wrapped(text: String, left: Float, bottom: Float, right: Float, size: Float, weight: Weight, color: Int): Float {
        val paint = paint(size, weight, color)
        val room = (right - left) * density
        val words = text.split(" ")
        // As much as fits on the first line, the rest on the second.
        val fit = (words.size downTo 1).firstOrNull { paint.measureText(words.take(it).joinToString(" ")) <= room } ?: 1
        val lines = listOf(words.take(fit), words.drop(fit)).filter { it.isNotEmpty() }.map { it.joinToString(" ") }
        // Both lines shrink together, for the longer one.
        val shown = size * (room / lines.maxOf { paint.measureText(it) } * 0.98f).coerceIn(0.6f, 1f)
        val line = shown * 1.25f * textScale

        lines.forEachIndexed { i, one ->
            text(one, left, bottom - line * (lines.size - i - 0.5f), right, shown, weight, color)
        }

        return bottom - line * lines.size
    }

    /** Whatever [draw] paints, see-through. */
    fun faded(alpha: Float, draw: WidgetPainter.() -> Unit) {
        val layer = canvas.saveLayerAlpha(null, (alpha * 255).toInt())
        draw()
        canvas.restoreToCount(layer)
    }

    /** `trendPath` of lib/src/widgets/figures.dart: the line never dips past a day. */
    fun trend(values: List<Double>, left: Float, top: Float, right: Float, bottom: Float) {
        if (values.size < 2) return

        val inset = 1.5f
        val height = (bottom - top - inset * 2) * density
        val max = values.max().coerceAtLeast(1.0)
        val step = (right - left - inset * 2) * density / (values.size - 1)
        val x0 = (left + inset) * density
        val base = (bottom - inset) * density
        val ys = values.map { base - (height * it / max).toFloat() }
        val rise = ys.zipWithNext { a, b -> b - a }

        fun slope(i: Int): Float = when (i) {
            0 -> rise.first()
            rise.size -> rise.last()
            else -> {
                val a = rise[i - 1]
                val b = rise[i]
                if (a * b <= 0) 0f else 2 * a * b / (a + b)
            }
        }

        val line = Path().apply { moveTo(x0, ys[0]) }
        for (i in 1 until ys.size) {
            val from = x0 + step * (i - 1)
            line.cubicTo(
                from + step / 3, ys[i - 1] + slope(i - 1) / 3,
                from + step * 2 / 3, ys[i] - slope(i) / 3, from + step, ys[i],
            )
        }

        val color = context.getColor(R.color.wg_primary)
        val area = Path(line).apply {
            lineTo(x0 + step * (ys.size - 1), base)
            lineTo(x0, base)
            close()
        }

        canvas.drawPath(area, Paint(Paint.ANTI_ALIAS_FLAG).apply {
            shader = LinearGradient(
                0f, top * density, 0f, base,
                (color and 0xFFFFFF) or (0x29 shl 24), color and 0xFFFFFF, Shader.TileMode.CLAMP,
            )
        })
        canvas.drawPath(line, Paint(Paint.ANTI_ALIAS_FLAG).apply {
            this.color = color
            style = Paint.Style.STROKE
            strokeWidth = 2.5f * density
            strokeCap = Paint.Cap.ROUND
            strokeJoin = Paint.Join.ROUND
        })
    }

    companion object {
        private val faces = mutableMapOf<Weight, Typeface>()

        /** Inter, and FiraGO for Georgian: the files Flutter already ships. */
        @Synchronized
        fun typeface(context: Context, weight: Weight): Typeface = faces.getOrPut(weight) {
            val assets = context.applicationContext?.assets ?: context.assets
            val inter = "flutter_assets/assets/fonts/Inter-${weight.file}.ttf"
            val georgian = "flutter_assets/assets/fonts/FiraGO-Georgian-${weight.file}.ttf"

            runCatching {
                // Before 10 there is no fallback to name; Georgian is the phone's.
                if (Build.VERSION.SDK_INT < 29) Typeface.createFromAsset(assets, inter)
                else Typeface.CustomFallbackBuilder(FontFamily.Builder(Font.Builder(assets, inter).build()).build())
                    .addCustomFallback(FontFamily.Builder(Font.Builder(assets, georgian).build()).build())
                    .setSystemFallback("sans-serif")
                    .build()
            }.getOrDefault(Typeface.DEFAULT)
        }

        fun bitmap(context: Context, width: Float, height: Float, draw: WidgetPainter.() -> Unit): Bitmap {
            val metrics = context.resources.displayMetrics
            val bitmap = Bitmap.createBitmap(
                metrics, (width * metrics.density).toInt().coerceAtLeast(1),
                (height * metrics.density).toInt().coerceAtLeast(1), Bitmap.Config.ARGB_8888,
            )
            WidgetPainter(context, Canvas(bitmap)).draw()

            return bitmap
        }
    }
}
