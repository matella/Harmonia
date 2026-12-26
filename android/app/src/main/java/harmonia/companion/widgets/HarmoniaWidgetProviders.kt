package harmonia.companion.widgets

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.os.Bundle

/** Shared behaviour for all Harmonia widget providers. */
abstract class HarmoniaWidgetProvider(private val size: WidgetSize) : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, widgetIds: IntArray) {
        for (id in widgetIds) manager.updateAppWidget(id, WidgetRenderer.render(context, id, size))
        DayBoundaryScheduler.schedule(context)
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        manager: AppWidgetManager,
        widgetId: Int,
        newOptions: Bundle,
    ) {
        manager.updateAppWidget(widgetId, WidgetRenderer.render(context, widgetId, size))
    }

    override fun onEnabled(context: Context) {
        DayBoundaryScheduler.schedule(context)
    }

    override fun onDeleted(context: Context, widgetIds: IntArray) {
        WidgetConfigStore.delete(context, widgetIds)
    }

    override fun onDisabled(context: Context) {
        if (!WidgetUpdater.hasAnyWidget(context)) DayBoundaryScheduler.cancel(context)
    }
}

/** 2×2: day count and brand mark. */
class HarmoniaSmallWidget : HarmoniaWidgetProvider(WidgetSize.SMALL)

/** 4×2: counter plus the next date (privacy permitting). */
class HarmoniaMediumWidget : HarmoniaWidgetProvider(WidgetSize.MEDIUM)

/** 2×2: countdown to the next upcoming date (falls back safely when discreet/minimal). */
class HarmoniaCountdownWidget : HarmoniaWidgetProvider(WidgetSize.COUNTDOWN)

object WidgetUpdater {
    private val providers = listOf(
        HarmoniaSmallWidget::class.java to WidgetSize.SMALL,
        HarmoniaMediumWidget::class.java to WidgetSize.MEDIUM,
        HarmoniaCountdownWidget::class.java to WidgetSize.COUNTDOWN,
    )

    fun providerFor(kind: String): Class<out HarmoniaWidgetProvider>? = when (kind) {
        "small" -> HarmoniaSmallWidget::class.java
        "medium" -> HarmoniaMediumWidget::class.java
        "countdown" -> HarmoniaCountdownWidget::class.java
        else -> null
    }

    fun sizeFor(context: Context, widgetId: Int): WidgetSize? {
        val manager = AppWidgetManager.getInstance(context) ?: return null
        val className = manager.getAppWidgetInfo(widgetId)?.provider?.className
        if (className != null) {
            providers.firstOrNull { (provider, _) -> provider.name == className }?.let { return it.second }
        }
        return providers.firstOrNull { (provider, _) ->
            manager.getAppWidgetIds(ComponentName(context, provider)).contains(widgetId)
        }?.second
    }

    /** Re-renders every placed widget from the current snapshot. */
    fun updateAll(context: Context) {
        val manager = AppWidgetManager.getInstance(context) ?: return
        for ((provider, size) in providers) {
            for (id in manager.getAppWidgetIds(ComponentName(context, provider))) {
                manager.updateAppWidget(id, WidgetRenderer.render(context, id, size))
            }
        }
        if (hasAnyWidget(context)) DayBoundaryScheduler.schedule(context)
    }

    fun update(context: Context, widgetId: Int) {
        val manager = AppWidgetManager.getInstance(context) ?: return
        val size = sizeFor(context, widgetId) ?: return
        manager.updateAppWidget(widgetId, WidgetRenderer.render(context, widgetId, size))
        DayBoundaryScheduler.schedule(context)
    }

    fun hasAnyWidget(context: Context): Boolean {
        val manager = AppWidgetManager.getInstance(context) ?: return false
        return providers.any { (provider, _) -> manager.getAppWidgetIds(ComponentName(context, provider)).isNotEmpty() }
    }
}
