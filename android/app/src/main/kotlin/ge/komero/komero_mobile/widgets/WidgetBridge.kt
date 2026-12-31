package ge.komero.komero_mobile.widgets

import android.content.Context
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/** The native end of `lib/src/core/home_widgets.dart`. */
class WidgetBridge(private val context: Context, messenger: BinaryMessenger) {
    init {
        MethodChannel(messenger, "komero/widgets").setMethodCallHandler(::handle)
        // Signed in or not: the picker is open to anyone who has the app.
        KomeroWidget.publishPreviews(context)
    }

    private fun handle(call: MethodCall, result: MethodChannel.Result) {
        val args = call.arguments as? Map<*, *> ?: emptyMap<String, Any>()
        val id = args["id"] as? String ?: ""

        try {
            when (call.method) {
                "sync" -> {
                    WidgetStore.save(
                        context,
                        WidgetSession(args["token"] as String, args["domain"] as String, args["api"] as String),
                        args["locale"] as? String, args["lowStock"] as? Int ?: 5,
                    )
                    KomeroWidget.reload(context)
                    KomeroWidget.publishPreviews(context)
                    result.success(null)
                }
                "clear" -> {
                    WidgetStore.clear(context)
                    LiveNotification.clear(context)
                    KomeroWidget.reload(context)
                    result.success(null)
                }
                "reload" -> {
                    KomeroWidget.reload(context)
                    result.success(null)
                }
                // Tiles open a link here, so there is never one waiting.
                "takeRoute" -> result.success(null)
                "liveSupported" -> result.success(LiveNotification.supported(context))
                "liveIds" -> result.success(LiveNotification.ids(context))
                "liveStart" -> result.success(
                    LiveNotification.start(
                        context, id, args["title"] as? String ?: "", args["url"] as? String ?: "", args,
                    ),
                )
                "liveUpdate" -> result.success(LiveNotification.update(context, id, args))
                "liveEnd" -> result.success(LiveNotification.end(context, id, args))
                else -> result.notImplemented()
            }
        } catch (e: Exception) {
            // A keystore that is out of order costs the widgets, not the app.
            result.error("widgets", e.message, null)
        }
    }
}
