package ge.komero.komero_mobile.widgets

import android.content.Context
import ge.komero.komero_mobile.R
import org.json.JSONArray
import org.json.JSONObject
import org.json.JSONTokener
import java.io.File
import java.io.IOException
import java.net.HttpURLConnection
import java.net.URL
import java.net.URLEncoder
import java.security.MessageDigest
import java.util.Calendar
import java.util.Locale

/** Why a widget has nothing to show. */
enum class Problem(val text: Int, val icon: Int, val button: Int? = null) {
    SIGNED_OUT(R.string.wg_signed_out, R.drawable.wg_user_round, R.string.wg_sign_in),
    DENIED(R.string.wg_denied, R.drawable.wg_lock),
    UNREACHABLE(R.string.wg_unreachable, R.drawable.wg_wifi_off, R.string.wg_refresh),
}

class ApiFailure(val problem: Problem) : Exception()

/** [at] is older than now when this is the copy kept for a dead signal. */
class Answer(val json: Any, val at: Long)

/**
 * The widgets ask the API themselves, so they stay current with the app
 * closed. Same routes and headers as `lib/src/core/net/api_client.dart`.
 */
class WidgetApi(private val context: Context, store: String?) {
    private val session = WidgetStore.load(context) ?: throw ApiFailure(Problem.SIGNED_OUT)
    val store = store ?: session.domain

    fun get(path: String, query: Map<String, Any> = emptyMap(), platform: Boolean = false): Answer {
        val url = session.api + path + query.entries.joinToString("&") {
            "${it.key}=${URLEncoder.encode("${it.value}", "UTF-8")}"
        }.let { if (it.isEmpty()) "" else "?$it" }
        val file = File(WidgetStore.cacheDir(context), sha("$store $url"))

        try {
            val http = URL(url).openConnection() as HttpURLConnection

            try {
                http.connectTimeout = 8_000
                http.readTimeout = 15_000
                http.setRequestProperty("Accept", "application/json")
                http.setRequestProperty("X-Komero-Client", "app")
                http.setRequestProperty("Authorization", "Bearer ${session.token}")
                // A platform call has no store; sending both answers 500.
                if (platform) http.setRequestProperty("MAIN", "1")
                else http.setRequestProperty("X-Client-Domain", store)

                when (http.responseCode) {
                    in 200..299 -> {
                        val body = http.inputStream.bufferedReader().readText()
                        val json = JSONTokener(body).nextValue()

                        // Signed out while this was in flight: do not write it back.
                        if (WidgetStore.load(context)?.token == session.token) keep(file, body)

                        return Answer(json, System.currentTimeMillis())
                    }
                    401 -> throw ApiFailure(Problem.SIGNED_OUT)
                    403 -> throw ApiFailure(Problem.DENIED)
                    else -> throw IOException("HTTP ${http.responseCode}")
                }
            } finally {
                http.disconnect()
            }
        } catch (e: ApiFailure) {
            throw e
        } catch (_: Exception) {
            val json = runCatching { JSONTokener(file.readText()).nextValue() }.getOrNull()
                ?: throw ApiFailure(Problem.UNREACHABLE)

            return Answer(json, file.lastModified())
        }
    }

    /** The stores this account can open, domain to name. */
    fun stores(): Map<String, String> {
        val rows = get("Tenant", platform = true).json as? JSONArray ?: return emptyMap()

        return rows.objects().associate { row ->
            val domain = row.text("domain").trim().lowercase()
                .removePrefix("https://").removePrefix("http://").substringBefore("/")

            domain to row.text("name").ifEmpty { domain }
        }.filterKeys { it.isNotEmpty() }
    }

    private fun keep(file: File, body: String) {
        runCatching {
            file.parentFile?.mkdirs()
            file.writeText(body)
            // The dates are part of the name, so every day leaves a file behind.
            val old = System.currentTimeMillis() - 2 * 86_400_000L
            file.parentFile?.listFiles()?.filter { it.lastModified() < old }?.forEach { it.delete() }
        }
    }

    private fun sha(text: String) = MessageDigest.getInstance("SHA-256")
        .digest(text.toByteArray()).joinToString("") { "%02x".format(it) }
}

// ── loose JSON. Some order routes answer in PascalCase, so a key is tried both
// ways.

private fun JSONObject.any(key: String): Any? =
    opt(key)?.takeIf { it != JSONObject.NULL }
        ?: opt(key.replaceFirstChar { it.uppercase() })?.takeIf { it != JSONObject.NULL }

fun JSONObject.number(key: String): Double = when (val v = any(key)) {
    is Number -> v.toDouble()
    is String -> v.toDoubleOrNull() ?: 0.0
    else -> 0.0
}

fun JSONObject.text(key: String): String = any(key)?.toString() ?: ""
fun JSONObject.child(key: String): JSONObject = any(key) as? JSONObject ?: JSONObject()
fun JSONObject.list(key: String): List<JSONObject> = (any(key) as? JSONArray)?.objects() ?: emptyList()
fun JSONArray.objects(): List<JSONObject> = (0 until length()).mapNotNull { optJSONObject(it) }

// ── what the widgets show

class Numbers(
    /** A metric that is missing could not be read; it shows as a dash. */
    val values: Map<Metric, Double>, val days: List<Double>, val at: Long,
)

class ListRow(
    val title: String, val subtitle: String, val trailing: String, val isMoney: Boolean,
    val tone: Int, val screen: String,
)

/** [total] is null where a count means nothing (recent orders, top products). */
class Rows(val rows: List<ListRow>, val total: Int?, val at: Long)

object WidgetLoader {
    private val open = setOf("pending", "paid", "processing")
    private val statuses =
        listOf("pending", "paid", "processing", "shipped", "delivered", "cancelled", "refunded")

    /** `2026-12-30`, in the phone's own time zone like the app sends it. */
    private fun day(back: Int = 0): String = Calendar.getInstance().run {
        add(Calendar.DAY_OF_MONTH, -back)
        // Locale.US: the API wants these digits whatever the phone speaks.
        String.format(
            Locale.US, "%04d-%02d-%02d",
            get(Calendar.YEAR), get(Calendar.MONTH) + 1, get(Calendar.DAY_OF_MONTH),
        )
    }

    fun numbers(context: Context, config: WidgetConfig): Numbers {
        val api = WidgetApi(context, config.store)
        val wanted = config.metrics.toSet()
        val values = mutableMapOf<Metric, Double>()
        val from = day(config.period.days - 1)
        var days = emptyList<Double>()
        var at = System.currentTimeMillis()
        var failure: ApiFailure? = null

        fun ask(needed: Boolean, path: String, query: Map<String, Any>, read: (JSONObject) -> Unit) {
            if (!needed) return

            try {
                val answer = api.get(path, query)
                (answer.json as? JSONObject)?.let(read)
                at = minOf(at, answer.at)
            } catch (e: ApiFailure) {
                if (e.problem == Problem.SIGNED_OUT) throw e
                failure = failure ?: e
            }
        }

        // Never fewer than 30 days: the chart needs a week, and "to fulfil" is
        // counted over the same 30 days the app's Home opens on.
        val back = maxOf(config.period.days, 30) - 1
        ask(true, "api/statistics/dashboard", mapOf("startDate" to day(back), "endDate" to day())) {
            val sales = it.list("salesOverTime").map { row -> row.text("date").take(10) to row }
            // Summed from the days: the API's own totals are over the store's life.
            val period = sales.filter { (date, _) -> date >= from }.map { (_, row) -> row }
            val revenue = period.sumOf { row -> row.number("revenue") }
            val orders = period.sumOf { row -> row.number("orderCount") }

            values[Metric.REVENUE] = revenue
            values[Metric.ORDERS] = orders
            values[Metric.AVERAGE_ORDER] = if (orders == 0.0) 0.0 else revenue / orders
            values[Metric.PENDING] = it.child("orders").list("statusBreakdown")
                .filter { s -> s.text("status").lowercase() in open }.sumOf { s -> s.number("count") }

            val stock = it.child("inventory")
            values[Metric.LOW_STOCK] =
                stock.number(if (stock.has("lowStockCount")) "lowStockCount" else "lowStockProducts")
            values[Metric.OUT_OF_STOCK] =
                stock.number(if (stock.has("outOfStockCount")) "outOfStockCount" else "outOfStockProducts")

            // By date: a day without sales may not be in the answer.
            val byDay = sales.groupBy({ (date, _) -> date }, { (_, row) -> row.number("revenue") })
            days = (maxOf(config.period.days, 7) - 1 downTo 0).map { i -> byDay[day(i)]?.sum() ?: 0.0 }
        }
        ask(
            wanted.any { it == Metric.VISITORS || it == Metric.SESSIONS || it == Metric.CONVERSION },
            "api/admin/behavior/overview", mapOf("from" to from, "to" to day()),
        ) {
            val sessions = it.number("sessions")

            values[Metric.VISITORS] = it.number("activeNow")
            values[Metric.SESSIONS] = sessions
            values[Metric.CONVERSION] =
                if (sessions == 0.0) 0.0 else it.number("purchaseSessions") / sessions * 100
        }
        ask(
            wanted.any { it == Metric.CUSTOMERS || it == Metric.PRODUCTS },
            "api/statistics/summary", emptyMap(),
        ) {
            values[Metric.CUSTOMERS] = it.child("totalCustomers").number("value")
            values[Metric.PRODUCTS] = it.child("totalProducts").number("value")
        }

        // One closed area is a dash; all of them has to say why.
        failure?.let { if (wanted.none(values::containsKey)) throw it }

        return Numbers(values, days, at)
    }

    /** [context] must already speak the operator's language. */
    fun rows(context: Context, config: WidgetConfig): Rows {
        val api = WidgetApi(context, config.store)
        val kind = config.list

        return when (kind) {
            // The endpoint cannot filter by status, so open orders are picked
            // out of the newest 50, as the app's list does with what it loaded.
            ListKind.RECENT_ORDERS, ListKind.PENDING_ORDERS -> {
                val pending = kind == ListKind.PENDING_ORDERS
                val answer =
                    api.get("Order/get-all-orders", mapOf("page" to 1, "pageSize" to if (pending) 50 else 12))
                val json = answer.json as? JSONObject ?: JSONObject()
                val all = json.list("items").ifEmpty { json.list("data") }
                val orders = if (pending) all.filter { status(it) in open } else all

                Rows(orders.map { order(context, it) }, if (pending) orders.size else null, answer.at)
            }
            ListKind.LOW_STOCK -> {
                val answer = api.get("Stock/low-stock/${WidgetStore.lowStock(context)}")
                val stock = (answer.json as? JSONArray)?.objects().orEmpty()
                    .filter { it.number("availableQuantity") > 0 }
                    .sortedBy { it.number("availableQuantity") }

                Rows(stock.map { product(context, it, R.color.wg_warning, kind.screen) }, stock.size, answer.at)
            }
            ListKind.OUT_OF_STOCK -> {
                val answer = api.get("Stock/out-of-stock")
                val stock = (answer.json as? JSONArray)?.objects().orEmpty()

                Rows(stock.map { product(context, it, R.color.wg_error, kind.screen) }, stock.size, answer.at)
            }
            ListKind.TOP_PRODUCTS -> {
                val answer = api.get(
                    "api/statistics/dashboard", mapOf("startDate" to day(29), "endDate" to day()),
                )
                val rows = (answer.json as? JSONObject ?: JSONObject()).list("topSellingProducts")

                Rows(
                    rows.map {
                        ListRow(
                            it.text("productName"),
                            "${Format.count(context, it.number("totalUnitsSold"))} " +
                                context.getString(R.string.wg_sold),
                            Format.money(context, it.number("totalRevenue")), true,
                            R.color.wg_primary, kind.screen,
                        )
                    },
                    null, answer.at,
                )
            }
        }
    }

    /** The wire carries the number or the name (see `OrderStatus.fromWire`). */
    private fun status(order: JSONObject): String {
        val raw = order.text("status").lowercase()

        return raw.toIntOrNull()?.let { statuses.getOrElse(it) { "pending" } } ?: raw
    }

    private fun order(context: Context, json: JSONObject): ListRow {
        val (label, tone) = when (status(json)) {
            "paid" -> R.string.wg_status_paid to R.color.wg_success
            "processing" -> R.string.wg_status_processing to R.color.wg_primary
            "shipped" -> R.string.wg_status_shipped to R.color.wg_primary
            "delivered" -> R.string.wg_status_delivered to R.color.wg_success
            "cancelled" -> R.string.wg_status_cancelled to R.color.wg_error
            "refunded" -> R.string.wg_status_refunded to R.color.wg_error
            else -> R.string.wg_status_pending to R.color.wg_warning
        }

        return ListRow(
            json.text("customerName").ifEmpty { context.getString(R.string.wg_guest) },
            context.getString(label), Format.money(context, json.number("total")), true, tone,
            "order/${json.text("id")}",
        )
    }

    private fun product(context: Context, json: JSONObject, tone: Int, screen: String) = ListRow(
        json.text("productName"), json.text("locationName"),
        Format.count(context, json.number("availableQuantity")), false, tone, screen,
    )
}
