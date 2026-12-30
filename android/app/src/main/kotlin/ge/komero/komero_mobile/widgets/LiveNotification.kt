package ge.komero.komero_mobile.widgets

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import ge.komero.komero_mobile.MainActivity
import ge.komero.komero_mobile.R

/**
 * Android's answer to a live activity: one ongoing notification per stock
 * count or followed order. On Android 16+ it asks to be a Live Update, which
 * puts it in the status bar as a chip and at the top of the Lock Screen;
 * before that it is a notification with a progress bar.
 */
object LiveNotification {
    private const val CHANNEL = "komero_live"
    private const val ID = 7301
    private const val TITLE = "komero.title"
    private const val URL = "komero.url"

    private fun manager(context: Context) = context.getSystemService(NotificationManager::class.java)

    fun supported(context: Context) = manager(context).areNotificationsEnabled()

    private fun running(context: Context) =
        manager(context).activeNotifications.filter { it.id == ID && it.tag != null }

    fun ids(context: Context): List<String> = running(context).map { it.tag }

    fun start(context: Context, id: String, title: String, url: String, state: Map<*, *>): Boolean {
        if (!supported(context)) return false

        post(context, id, title, url, state, ongoing = true)

        return true
    }

    /** Swiped away stays away: only what is still there is updated. */
    fun update(context: Context, id: String, state: Map<*, *>, ongoing: Boolean = true): Boolean {
        val extras = running(context).firstOrNull { it.tag == id }?.notification?.extras ?: return false

        post(context, id, extras.getString(TITLE).orEmpty(), extras.getString(URL).orEmpty(), state, ongoing)

        return true
    }

    /** With a last [state] it stays, no longer pinned, until it is swiped away. */
    fun end(context: Context, id: String, state: Map<*, *>): Boolean {
        if (state["headline"] != null) return update(context, id, state, ongoing = false)

        manager(context).cancel(id, ID)

        return true
    }

    fun clear(context: Context) = ids(context).forEach { manager(context).cancel(it, ID) }

    private fun post(
        context: Context, id: String, title: String, url: String, state: Map<*, *>, ongoing: Boolean,
    ) {
        val texts = WidgetStore.localized(context)
        val headline = state["headline"] as? String ?: ""
        val detail = state["detail"] as? String ?: ""
        val total = (state["total"] as? Int ?: 0).coerceAtLeast(1)
        val done = (state["done"] as? Int ?: 0).coerceIn(0, total)
        val color = context.getColor(R.color.notification_accent)

        val builder = if (Build.VERSION.SDK_INT >= 26) {
            manager(context).createNotificationChannel(
                // Not LOW, which the Lock Screen folds away; no sound, as it
                // moves with every scan.
                NotificationChannel(
                    CHANNEL, texts.getString(R.string.wg_live_channel), NotificationManager.IMPORTANCE_DEFAULT,
                ).apply {
                    description = texts.getString(R.string.wg_live_channel_about)
                    setSound(null, null)
                    enableVibration(false)
                },
            )
            Notification.Builder(context, CHANNEL)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context).setPriority(Notification.PRIORITY_LOW)
        }

        builder
            .setSmallIcon(R.drawable.ic_notification)
            .setColor(color)
            .setContentTitle("$title · $headline")
            .setContentText(detail.ifEmpty { null })
            .setOngoing(ongoing)
            .setOnlyAlertOnce(true)
            // The operator pinned it there to read it without unlocking.
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            // The time of the last update: nothing moves it while the app is closed.
            .setShowWhen(true)
            .setWhen(System.currentTimeMillis())
            .setContentIntent(
                PendingIntent.getActivity(
                    context, 0,
                    Intent(Intent.ACTION_VIEW, Uri.parse(url), context, MainActivity::class.java)
                        .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
                ),
            )
            .addExtras(
                Bundle().apply {
                    putString(TITLE, title)
                    putString(URL, url)
                    // Notification.EXTRA_REQUEST_PROMOTED_ONGOING, named only
                    // since SDK 36.1; older systems ignore it.
                    putBoolean("android.requestPromotedOngoing", ongoing)
                },
            )

        if (Build.VERSION.SDK_INT >= 36) {
            // Up to twelve steps are drawn as steps (an order has four), more
            // as one bar.
            val style = Notification.ProgressStyle().setStyledByProgress(true).setProgress(done)
            if (total <= 12) {
                repeat(total) { style.addProgressSegment(Notification.ProgressStyle.Segment(1).setColor(color)) }
            } else {
                style.addProgressSegment(Notification.ProgressStyle.Segment(total).setColor(color))
            }
            builder.setStyle(style).setShortCriticalText("$done/$total")
        } else {
            builder.setProgress(total, done, false)
        }

        manager(context).notify(id, ID, builder.build())
    }
}
