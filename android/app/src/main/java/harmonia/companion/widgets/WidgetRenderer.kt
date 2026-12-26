package harmonia.companion.widgets

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.content.res.Configuration
import android.net.Uri
import android.text.format.DateFormat
import android.util.TypedValue
import android.view.View
import android.widget.RemoteViews
import androidx.core.content.ContextCompat
import harmonia.companion.R
import harmonia.core.Accent
import harmonia.core.CalendarDuration
import harmonia.core.CounterMode
import harmonia.core.Glance
import harmonia.core.GlanceConfig
import harmonia.core.GlanceContent
import harmonia.core.PrivacyMode
import harmonia.core.WidgetSnapshot
import java.text.NumberFormat
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId
import java.time.format.DateTimeFormatter
import java.util.Locale

enum class WidgetSize { SMALL, MEDIUM, COUNTDOWN }

/** Builds RemoteViews from the snapshot; recomputes the day count at render time. */
object WidgetRenderer {
    fun render(context: Context, widgetId: Int, size: WidgetSize, now: Instant = Instant.now()): RemoteViews {
        val snapshot = SnapshotStore.read(context)
        val config = GlanceConfig(
            counterMode = when (WidgetConfigStore.counterMode(context, widgetId)) {
                "days" -> CounterMode.DAYS
                "calendar" -> CounterMode.CALENDAR
                else -> null
            },
            showDetails = WidgetConfigStore.showDetails(context, widgetId),
        )
        val content = runCatching {
            Glance.resolve(snapshot, now, ZoneId.systemDefault(), config)
        }.getOrDefault(GlanceContent.Placeholder)

        val localized = localizedContext(context, (content as? GlanceContent.Counter)?.language ?: snapshot?.language)
        val layout = when (size) {
            WidgetSize.SMALL -> R.layout.widget_small
            WidgetSize.MEDIUM -> R.layout.widget_medium
            WidgetSize.COUNTDOWN -> R.layout.widget_countdown
        }
        val views = RemoteViews(context.packageName, layout)
        views.setOnClickPendingIntent(R.id.widget_root, openApp(context, "harmonia://home", widgetId * 2))

        val options = runCatching { AppWidgetManager.getInstance(context)?.getAppWidgetOptions(widgetId) }.getOrNull()
        val minWidthDp = options?.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 0) ?: 0

        when (content) {
            GlanceContent.Placeholder -> renderPlaceholder(localized, views, size, snapshot?.accent ?: Accent.BERRY)
            is GlanceContent.Counter -> when (size) {
                WidgetSize.COUNTDOWN -> renderCountdown(context, localized, views, content, snapshot, config, widgetId, minWidthDp)
                WidgetSize.SMALL, WidgetSize.MEDIUM -> renderCounter(context, localized, views, size, content, widgetId, minWidthDp)
            }
        }
        return views
    }

    fun localizedContext(context: Context, language: String?): Context {
        if (language.isNullOrBlank()) return context
        val currentLocale = context.resources.configuration.locales[0] ?: Locale.getDefault()
        val target = Locale.Builder()
            .setLanguage(language)
            .apply { if (currentLocale.country.isNotEmpty()) setRegion(currentLocale.country) }
            .build()
        val configuration = Configuration(context.resources.configuration).apply { setLocale(target) }
        return context.createConfigurationContext(configuration)
    }

    private fun renderPlaceholder(localized: Context, views: RemoteViews, size: WidgetSize, accent: Accent) {
        views.setImageViewResource(R.id.widget_mark, markDrawable(accent))
        views.setViewVisibility(R.id.widget_mark, View.VISIBLE)
        views.setViewVisibility(R.id.widget_primary, View.GONE)
        views.setTextViewText(R.id.widget_secondary, localized.getString(R.string.widget_placeholder))
        when (size) {
            WidgetSize.MEDIUM -> {
                views.setViewVisibility(R.id.widget_header, View.VISIBLE)
                views.setViewVisibility(R.id.widget_label, View.VISIBLE)
                views.setTextViewText(R.id.widget_label, localized.getString(R.string.app_name))
                views.setViewVisibility(R.id.widget_next_group, View.GONE)
            }
            WidgetSize.COUNTDOWN -> {
                views.setViewVisibility(R.id.widget_header, View.VISIBLE)
                views.setViewVisibility(R.id.widget_label, View.VISIBLE)
                views.setTextViewText(R.id.widget_label, localized.getString(R.string.widget_countdown_name))
                views.setViewVisibility(R.id.widget_countdown_date, View.GONE)
            }
            WidgetSize.SMALL -> Unit
        }
        views.setContentDescription(R.id.widget_root, localized.getString(R.string.widget_placeholder))
    }

    private fun renderCounter(
        appContext: Context,
        localized: Context,
        views: RemoteViews,
        size: WidgetSize,
        c: GlanceContent.Counter,
        widgetId: Int,
        minWidthDp: Int,
    ) {
        val res = localized.resources
        val locale = res.configuration.locales[0] ?: Locale.getDefault()
        val days = NumberFormat.getIntegerInstance(locale).format(c.totalDays)
        val daysPlural = c.totalDays.coerceAtMost(Int.MAX_VALUE.toLong()).toInt()
        val accentColor = accentColor(localized, c.accent)
        val pillBg = pillDrawable(c.accent)

        val isCalendar = c.counterMode == CounterMode.CALENDAR && (c.calendar.years > 0 || c.calendar.months > 0)
        val primary: String
        val secondary: String
        if (isCalendar) {
            primary = shortDuration(localized, c.calendar)
            secondary = res.getQuantityString(R.plurals.widget_days_together, daysPlural, days)
        } else {
            primary = days
            secondary = res.getQuantityString(R.plurals.widget_days_label, daysPlural)
        }

        views.setImageViewResource(R.id.widget_mark, markDrawable(c.accent))
        views.setViewVisibility(R.id.widget_mark, if (c.showBrand) View.VISIBLE else View.GONE)
        views.setViewVisibility(R.id.widget_primary, View.VISIBLE)
        views.setTextViewText(R.id.widget_primary, primary)
        views.setTextColor(R.id.widget_primary, accentColor)
        views.setTextViewTextSize(
            R.id.widget_primary,
            TypedValue.COMPLEX_UNIT_SP,
            primaryTextSizeSp(primary, isCalendar, size, minWidthDp),
        )
        views.setTextViewText(R.id.widget_secondary, secondary)

        val baseDescription = if (c.showBrand) {
            res.getQuantityString(R.plurals.widget_days_together, daysPlural, days)
        } else {
            localized.getString(R.string.widget_days_count, days, res.getQuantityString(R.plurals.widget_days_label, daysPlural))
        }
        val description = StringBuilder(baseDescription)

        if (size == WidgetSize.MEDIUM) {
            val label = c.name?.let { localized.getString(R.string.widget_with_name, it) }
                ?: if (c.showBrand) localized.getString(R.string.app_name) else null
            views.setViewVisibility(R.id.widget_header, if (c.showBrand || label != null) View.VISIBLE else View.GONE)
            views.setViewVisibility(R.id.widget_label, if (label != null) View.VISIBLE else View.GONE)
            views.setTextViewText(R.id.widget_label, label ?: "")

            val next = c.next
            if (next != null) {
                val inDays = next.daysUntil.coerceAtMost(Int.MAX_VALUE.toLong()).toInt()
                val nextTitle = next.title ?: localized.getString(R.string.widget_next_untitled)
                val formattedDate = monthDay(next.date, locale)
                views.setViewVisibility(R.id.widget_next_group, View.VISIBLE)
                views.setTextViewText(R.id.widget_next_title, nextTitle)
                views.setTextViewText(R.id.widget_next_date, formattedDate)
                views.setTextViewText(
                    R.id.widget_next_in,
                    if (inDays == 0) localized.getString(R.string.widget_today)
                    else res.getQuantityString(R.plurals.widget_in_days, inDays, NumberFormat.getIntegerInstance(locale).format(inDays)),
                )
                views.setTextColor(R.id.widget_next_in, accentColor)
                views.setInt(R.id.widget_next_in, "setBackgroundResource", pillBg)
                views.setOnClickPendingIntent(R.id.widget_next_group, openApp(appContext, "harmonia://dates", widgetId * 2 + 1))
                description.append(". ").append(nextTitle).append(", ").append(formattedDate)
            } else {
                views.setViewVisibility(R.id.widget_next_group, View.GONE)
            }
        }
        views.setContentDescription(R.id.widget_root, description.toString())
    }

    private fun renderCountdown(
        appContext: Context,
        localized: Context,
        views: RemoteViews,
        c: GlanceContent.Counter,
        snapshot: WidgetSnapshot?,
        config: GlanceConfig,
        widgetId: Int,
        minWidthDp: Int,
    ) {
        val res = localized.resources
        val locale = res.configuration.locales[0] ?: Locale.getDefault()
        val accentColor = accentColor(localized, c.accent)
        val pillBg = pillDrawable(c.accent)
        views.setImageViewResource(R.id.widget_mark, markDrawable(c.accent))

        val next = c.next
        if (next != null) {
            val inDays = next.daysUntil.coerceAtMost(Int.MAX_VALUE.toLong()).toInt()
            val nextTitle = next.title ?: localized.getString(R.string.widget_next_untitled)
            val formattedDate = monthDay(next.date, locale)
            views.setViewVisibility(R.id.widget_header, View.VISIBLE)
            views.setViewVisibility(R.id.widget_mark, View.VISIBLE)
            views.setViewVisibility(R.id.widget_label, View.VISIBLE)
            views.setTextViewText(R.id.widget_label, nextTitle)
            views.setViewVisibility(R.id.widget_primary, View.VISIBLE)
            views.setTextColor(R.id.widget_primary, accentColor)

            if (inDays == 0) {
                views.setTextViewText(R.id.widget_primary, localized.getString(R.string.widget_today))
                views.setTextViewTextSize(R.id.widget_primary, TypedValue.COMPLEX_UNIT_SP, 24f)
                views.setTextViewText(R.id.widget_secondary, formattedDate)
                views.setViewVisibility(R.id.widget_countdown_date, View.GONE)
                views.setContentDescription(R.id.widget_root, "$nextTitle, ${localized.getString(R.string.widget_today)}")
            } else {
                val countText = NumberFormat.getIntegerInstance(locale).format(inDays)
                val unit = res.getQuantityString(R.plurals.widget_days_label, inDays)
                views.setTextViewText(R.id.widget_primary, countText)
                views.setTextViewTextSize(
                    R.id.widget_primary,
                    TypedValue.COMPLEX_UNIT_SP,
                    primaryTextSizeSp(countText, isCalendar = false, WidgetSize.COUNTDOWN, minWidthDp),
                )
                views.setTextViewText(R.id.widget_secondary, unit)
                views.setViewVisibility(R.id.widget_countdown_date, View.VISIBLE)
                views.setTextViewText(R.id.widget_countdown_date, formattedDate)
                views.setTextColor(R.id.widget_countdown_date, accentColor)
                views.setInt(R.id.widget_countdown_date, "setBackgroundResource", pillBg)
                views.setContentDescription(
                    R.id.widget_root,
                    "$nextTitle, $formattedDate, ${res.getQuantityString(R.plurals.widget_in_days, inDays, countText)}",
                )
            }
            views.setOnClickPendingIntent(R.id.widget_root, openApp(appContext, "harmonia://dates", widgetId * 2 + 1))
            return
        }

        val detailsAllowed = snapshot?.privacy == PrivacyMode.NORMAL && config.showDetails
        if (detailsAllowed) {
            views.setViewVisibility(R.id.widget_header, View.VISIBLE)
            views.setViewVisibility(R.id.widget_mark, View.VISIBLE)
            views.setViewVisibility(R.id.widget_label, View.VISIBLE)
            views.setTextViewText(R.id.widget_label, localized.getString(R.string.widget_countdown_name))
            views.setViewVisibility(R.id.widget_primary, View.GONE)
            views.setTextViewText(R.id.widget_secondary, localized.getString(R.string.widget_no_upcoming))
            views.setViewVisibility(R.id.widget_countdown_date, View.VISIBLE)
            views.setTextViewText(R.id.widget_countdown_date, localized.getString(R.string.widget_open_dates))
            views.setTextColor(R.id.widget_countdown_date, accentColor)
            views.setInt(R.id.widget_countdown_date, "setBackgroundResource", pillBg)
            views.setOnClickPendingIntent(R.id.widget_root, openApp(appContext, "harmonia://dates", widgetId * 2 + 1))
            views.setContentDescription(R.id.widget_root, localized.getString(R.string.widget_no_upcoming))
            return
        }

        // Privacy is Discreet or Minimal (or details hidden on this instance): render the counter safely.
        val days = NumberFormat.getIntegerInstance(locale).format(c.totalDays)
        val daysPlural = c.totalDays.coerceAtMost(Int.MAX_VALUE.toLong()).toInt()
        val unit = res.getQuantityString(R.plurals.widget_days_label, daysPlural)
        views.setViewVisibility(R.id.widget_header, if (c.showBrand) View.VISIBLE else View.GONE)
        views.setViewVisibility(R.id.widget_mark, if (c.showBrand) View.VISIBLE else View.GONE)
        views.setViewVisibility(R.id.widget_label, View.GONE)
        views.setViewVisibility(R.id.widget_primary, View.VISIBLE)
        views.setTextViewText(R.id.widget_primary, days)
        views.setTextColor(R.id.widget_primary, accentColor)
        views.setTextViewTextSize(
            R.id.widget_primary,
            TypedValue.COMPLEX_UNIT_SP,
            primaryTextSizeSp(days, isCalendar = false, WidgetSize.COUNTDOWN, minWidthDp),
        )
        views.setTextViewText(R.id.widget_secondary, unit)
        views.setViewVisibility(R.id.widget_countdown_date, View.GONE)
        views.setContentDescription(
            R.id.widget_root,
            if (c.showBrand) res.getQuantityString(R.plurals.widget_days_together, daysPlural, days)
            else localized.getString(R.string.widget_days_count, days, unit),
        )
    }

    private fun primaryTextSizeSp(primary: String, isCalendar: Boolean, size: WidgetSize, minWidthDp: Int): Float {
        if (isCalendar) {
            return when {
                primary.length > 16 -> 18f
                size == WidgetSize.SMALL -> 20f
                else -> 22f
            }
        }
        val narrow = minWidthDp in 1..130
        return when {
            primary.length >= 6 -> if (narrow) 24f else 26f
            primary.length >= 5 -> if (narrow) 26f else 28f
            size == WidgetSize.MEDIUM -> 32f
            else -> 34f
        }
    }

    private fun accentColor(context: Context, accent: Accent): Int =
        ContextCompat.getColor(context, if (accent == Accent.SAGE) R.color.hm_sage_primary else R.color.hm_berry)

    private fun markDrawable(accent: Accent): Int =
        if (accent == Accent.SAGE) R.drawable.ic_harmonia_mark_sage else R.drawable.ic_harmonia_mark

    private fun pillDrawable(accent: Accent): Int =
        if (accent == Accent.SAGE) R.drawable.widget_pill_sage else R.drawable.widget_pill_berry

    private fun shortDuration(context: Context, d: CalendarDuration): String {
        val res = context.resources
        val years = if (d.years > 0) res.getQuantityString(R.plurals.widget_years, d.years, d.years) else null
        val months = if (d.months > 0) res.getQuantityString(R.plurals.widget_months, d.months, d.months) else null
        return when {
            years != null && months != null -> context.getString(R.string.widget_years_months, years, months)
            years != null -> years
            months != null -> months
            else -> NumberFormat.getIntegerInstance(res.configuration.locales[0] ?: Locale.getDefault()).format(d.days)
        }
    }

    private fun monthDay(date: LocalDate, locale: Locale): String {
        return runCatching {
            val pattern = DateFormat.getBestDateTimePattern(locale, "dMMMM")
            DateTimeFormatter.ofPattern(pattern, locale).format(date)
        }.getOrElse {
            DateTimeFormatter.ofPattern("d MMMM", locale).format(date)
        }
    }

    fun openApp(context: Context, link: String, requestCode: Int): PendingIntent {
        val intent = Intent(Intent.ACTION_VIEW, Uri.parse(link))
            .setPackage(context.packageName)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        return PendingIntent.getActivity(
            context,
            requestCode,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }
}
