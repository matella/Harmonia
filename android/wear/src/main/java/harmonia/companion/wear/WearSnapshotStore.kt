package harmonia.companion.wear

import android.content.Context
import android.content.SharedPreferences
import harmonia.core.WidgetSnapshot

/** Cached copy of the phone's snapshot. A disposable cache; the phone is the source of truth. */
object WearSnapshotStore {
    private const val PREFS = "harmonia_watch"
    private const val KEY = "snapshot"
    private const val KEY_RECEIVED = "received_at"

    fun write(context: Context, json: String) {
        prefs(context).edit()
            .putString(KEY, json)
            .putLong(KEY_RECEIVED, System.currentTimeMillis())
            .commit()
    }

    fun read(context: Context): WidgetSnapshot? =
        WidgetSnapshot.parse(prefs(context).getString(KEY, null))

    fun registerListener(context: Context, listener: SharedPreferences.OnSharedPreferenceChangeListener) {
        prefs(context).registerOnSharedPreferenceChangeListener(listener)
    }

    fun unregisterListener(context: Context, listener: SharedPreferences.OnSharedPreferenceChangeListener) {
        prefs(context).unregisterOnSharedPreferenceChangeListener(listener)
    }

    private fun prefs(context: Context): SharedPreferences =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
}
