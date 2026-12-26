package harmonia.companion.widgets

import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.pm.ApplicationInfo
import com.getcapacitor.JSObject
import com.getcapacitor.Plugin
import com.getcapacitor.PluginCall
import com.getcapacitor.PluginMethod
import com.getcapacitor.annotation.CapacitorPlugin
import harmonia.core.WidgetSnapshot

/**
 * Bridge used by src/app/core/platform/widget-bridge.ts. Validates and stores the
 * snapshot, re-renders widgets, forwards the snapshot to Wear OS, and supports
 * one-tap widget pinning on launchers that allow it.
 */
@CapacitorPlugin(name = "HarmoniaWidgets")
class HarmoniaWidgetsPlugin : Plugin() {
    @PluginMethod
    fun writeSnapshot(call: PluginCall) {
        val json = call.getString("json")
        val parsed = WidgetSnapshot.parse(json)
        if (json.isNullOrEmpty() || parsed == null) {
            call.reject("Invalid or unsupported widget snapshot")
            return
        }
        val unchanged = parsed.hasSameContent(SnapshotStore.read(context))
        SnapshotStore.write(context, json)
        if (!unchanged) {
            WidgetUpdater.updateAll(context)
            WearSync.send(context, json)
        }
        call.resolve()
    }

    @PluginMethod
    fun reloadAll(call: PluginCall) {
        WidgetUpdater.updateAll(context)
        call.resolve()
    }

    @PluginMethod
    fun canPinWidgets(call: PluginCall) {
        val manager = AppWidgetManager.getInstance(context)
        val supported = manager != null && manager.isRequestPinAppWidgetSupported
        call.resolve(JSObject().put("supported", supported))
    }

    @PluginMethod
    fun pinWidget(call: PluginCall) {
        val kind = call.getString("kind") ?: ""
        val provider = WidgetUpdater.providerFor(kind)
        if (provider == null) {
            call.reject("Unknown widget kind")
            return
        }
        val manager = AppWidgetManager.getInstance(context)
        if (manager == null || !manager.isRequestPinAppWidgetSupported) {
            call.resolve(JSObject().put("pinned", false))
            return
        }
        val pinned = manager.requestPinAppWidget(ComponentName(context, provider), null, null)
        call.resolve(JSObject().put("pinned", pinned))
    }

    /** Whether this is a debuggable build, so usage events from test builds are flagged. */
    @PluginMethod
    fun buildInfo(call: PluginCall) {
        val debuggable = (context.applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE) != 0
        call.resolve(JSObject().put("debuggable", debuggable))
    }
}
