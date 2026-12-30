package ge.komero.komero_mobile.widgets

import android.content.Context
import ge.komero.komero_mobile.R
import org.json.JSONObject

// What the operator can set on a widget. `screen` is a name out of
// lib/src/features/shell/app_route.dart.

interface Choice {
    val label: Int
}

enum class Metric(
    override val label: Int, val icon: Int, val screen: String, val tint: Int = R.color.wg_primary,
) : Choice {
    REVENUE(R.string.wg_revenue, R.drawable.wg_banknote, "home"),
    ORDERS(R.string.wg_orders, R.drawable.wg_receipt_text, "orders"),
    AVERAGE_ORDER(R.string.wg_average_order, R.drawable.wg_banknote, "home"),
    PENDING(R.string.wg_pending, R.drawable.wg_receipt_text, "pending"),
    LOW_STOCK(
        R.string.wg_low_stock, R.drawable.wg_triangle_exclamation_point, "low-stock",
        R.color.wg_warning,
    ),
    OUT_OF_STOCK(
        R.string.wg_out_of_stock, R.drawable.wg_shopping_cart, "out-of-stock", R.color.wg_error,
    ),
    VISITORS(R.string.wg_visitors, R.drawable.wg_radio, "visitors", R.color.wg_success),
    SESSIONS(R.string.wg_sessions, R.drawable.wg_users, "visitors"),
    CONVERSION(R.string.wg_conversion, R.drawable.wg_percent, "visitors"),
    CUSTOMERS(R.string.wg_customers, R.drawable.wg_user_round, "home"),
    PRODUCTS(R.string.wg_products, R.drawable.wg_package, "products");

    val isMoney get() = this == REVENUE || this == AVERAGE_ORDER
}

/** Today included, as in the app. */
enum class Period(override val label: Int, val days: Int) : Choice {
    TODAY(R.string.wg_today, 1),
    DAYS7(R.string.wg_days7, 7),
    DAYS30(R.string.wg_days30, 30),
    DAYS90(R.string.wg_days90, 90),
}

enum class ListKind(override val label: Int, val icon: Int, val screen: String) : Choice {
    RECENT_ORDERS(R.string.wg_recent_orders, R.drawable.wg_receipt_text, "orders"),
    PENDING_ORDERS(R.string.wg_pending_orders, R.drawable.wg_receipt_text, "pending"),
    LOW_STOCK(R.string.wg_low_stock, R.drawable.wg_triangle_exclamation_point, "low-stock"),
    OUT_OF_STOCK(R.string.wg_out_of_stock, R.drawable.wg_shopping_cart, "out-of-stock"),
    TOP_PRODUCTS(R.string.wg_top_products, R.drawable.wg_star, "home"),
}

enum class Shortcut(override val label: Int, val icon: Int, val screen: String) : Choice {
    SCANNER(R.string.wg_scanner, R.drawable.wg_scan_barcode, "scanner"),
    SEARCH(R.string.wg_search, R.drawable.wg_search, "search"),
    COUNTS(R.string.wg_counts, R.drawable.wg_clipboard_list, "counts"),
    TRANSFERS(R.string.wg_transfers, R.drawable.wg_arrow_left_right, "transfers"),
    ORDERS(R.string.wg_orders, R.drawable.wg_receipt_text, "orders"),
    PENDING(R.string.wg_pending, R.drawable.wg_receipt_text, "pending"),
    INVENTORY(R.string.wg_inventory, R.drawable.wg_warehouse, "inventory"),
    PRODUCTS(R.string.wg_products, R.drawable.wg_package, "products"),
}

/** One widget's settings; every kind of widget reads only its own part. */
data class WidgetConfig(
    /** Null = whichever store is open in the app. */
    val store: String? = null,
    val storeName: String? = null,
    val period: Period = Period.TODAY,
    val metrics: List<Metric> =
        listOf(Metric.REVENUE, Metric.ORDERS, Metric.PENDING, Metric.LOW_STOCK),
    val chart: Boolean = true,
    val hideAmounts: Boolean = false,
    val list: ListKind = ListKind.RECENT_ORDERS,
    val shortcuts: List<Shortcut> =
        listOf(Shortcut.SCANNER, Shortcut.SEARCH, Shortcut.COUNTS, Shortcut.ORDERS),
) {
    fun save(context: Context, id: Int) {
        val json = JSONObject()
            .putOpt("store", store).putOpt("storeName", storeName)
            .put("period", period.name).put("metrics", metrics.joinToString(",") { it.name })
            .put("chart", chart).put("hideAmounts", hideAmounts)
            .put("list", list.name).put("shortcuts", shortcuts.joinToString(",") { it.name })

        WidgetStore.prefs(context).edit().putString("widget.$id", json.toString()).apply()
    }

    companion object {
        fun load(context: Context, id: Int): WidgetConfig {
            val standard = WidgetConfig()
            val json = WidgetStore.prefs(context).getString("widget.$id", null)
                ?.let { runCatching { JSONObject(it) }.getOrNull() } ?: return standard

            return WidgetConfig(
                store = json.optString("store").ifEmpty { null },
                storeName = json.optString("storeName").ifEmpty { null },
                period = pick(json.optString("period"), standard.period),
                metrics = picks(json.optString("metrics"), standard.metrics),
                chart = json.optBoolean("chart", true),
                hideAmounts = json.optBoolean("hideAmounts"),
                list = pick(json.optString("list"), standard.list),
                shortcuts = picks(json.optString("shortcuts"), standard.shortcuts),
            )
        }

        fun delete(context: Context, id: Int) =
            WidgetStore.prefs(context).edit().remove("widget.$id").apply()

        private inline fun <reified T : Enum<T>> pick(name: String, standard: T): T =
            enumValues<T>().firstOrNull { it.name == name } ?: standard

        private inline fun <reified T : Enum<T>> picks(names: String, standard: List<T>): List<T> {
            val saved = names.split(",")

            return standard.mapIndexed { i, one -> pick(saved.getOrElse(i) { "" }, one) }
        }
    }
}
