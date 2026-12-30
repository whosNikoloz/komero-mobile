package ge.komero.komero_mobile.widgets

import android.content.Context
import android.content.SharedPreferences
import android.content.res.Configuration
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import org.json.JSONObject
import java.io.File
import java.security.KeyStore
import java.util.Locale
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

/** Who is signed in. [domain] is the store open in the app. */
data class WidgetSession(val token: String, val domain: String, val api: String)

/** What the app leaves for the widgets, which run without Flutter. */
object WidgetStore {
    private const val KEY_ALIAS = "komero_widgets"

    fun prefs(context: Context): SharedPreferences =
        context.getSharedPreferences("komero_widgets", Context.MODE_PRIVATE)

    fun cacheDir(context: Context) = File(context.noBackupFilesDir, "widget-cache")

    fun lowStock(context: Context) = prefs(context).getInt("lowStock", 5).coerceAtLeast(1)

    fun save(context: Context, session: WidgetSession, locale: String?, lowStock: Int) {
        // Another operator: nothing the last one saw may stay on the screen.
        if (load(context)?.token?.equals(session.token) == false) {
            cacheDir(context).deleteRecursively()
        }

        val json = JSONObject()
            .put("token", session.token).put("domain", session.domain).put("api", session.api)

        prefs(context).edit()
            .putString("session", encrypt(json.toString()))
            .putString("locale", locale)
            .putInt("lowStock", lowStock)
            .apply()
    }

    fun load(context: Context): WidgetSession? = try {
        prefs(context).getString("session", null)?.let {
            val json = JSONObject(decrypt(it))
            WidgetSession(json.getString("token"), json.getString("domain"), json.getString("api"))
        }
    } catch (_: Exception) {
        // A restored backup: the text came along, its key did not.
        null
    }

    fun clear(context: Context) {
        prefs(context).edit().remove("session").remove("storeNames").apply()
        cacheDir(context).deleteRecursively()
    }

    // The token opens the whole store, so the file only ever holds it
    // encrypted, with a key that cannot leave the phone's keystore.
    private fun key(): SecretKey {
        val store = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }

        (store.getKey(KEY_ALIAS, null) as? SecretKey)?.let { return it }

        return KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore").run {
            init(
                KeyGenParameterSpec.Builder(
                    KEY_ALIAS, KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT,
                )
                    .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                    .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                    .build(),
            )
            generateKey()
        }
    }

    private fun encrypt(text: String): String {
        val cipher = Cipher.getInstance("AES/GCM/NoPadding").apply { init(Cipher.ENCRYPT_MODE, key()) }

        return Base64.encodeToString(cipher.iv + cipher.doFinal(text.toByteArray()), Base64.NO_WRAP)
    }

    private fun decrypt(text: String): String {
        val bytes = Base64.decode(text, Base64.NO_WRAP)
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.DECRYPT_MODE, key(), GCMParameterSpec(128, bytes, 0, 12))

        return String(cipher.doFinal(bytes, 12, bytes.size - 12))
    }

    // ── language

    /** The language picked in the app, which can differ from the phone's. */
    fun locale(context: Context): Locale =
        prefs(context).getString("locale", null)?.let { Locale.forLanguageTag(it) }
            ?: context.resources.configuration.locales[0]

    /** [context] speaking that language, in the light or the dark theme. */
    fun localized(context: Context, night: Boolean? = null): Context {
        val config = Configuration(context.resources.configuration)
        config.setLocale(locale(context))

        if (night != null) {
            config.uiMode = (config.uiMode and Configuration.UI_MODE_NIGHT_MASK.inv()) or
                if (night) Configuration.UI_MODE_NIGHT_YES else Configuration.UI_MODE_NIGHT_NO
        }

        return context.createConfigurationContext(config)
    }
}
