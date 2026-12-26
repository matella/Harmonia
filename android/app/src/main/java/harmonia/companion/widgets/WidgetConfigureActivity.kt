package harmonia.companion.widgets

import android.appwidget.AppWidgetManager
import android.content.Intent
import android.content.res.ColorStateList
import android.content.res.Configuration
import android.os.Bundle
import android.view.View
import android.widget.Button
import android.widget.RadioButton
import android.widget.RadioGroup
import android.widget.ScrollView
import android.widget.TextView
import androidx.appcompat.app.AppCompatActivity
import androidx.appcompat.widget.SwitchCompat
import androidx.core.content.ContextCompat
import androidx.core.view.ViewCompat
import androidx.core.view.WindowCompat
import androidx.core.view.WindowInsetsCompat
import harmonia.companion.R
import harmonia.core.Accent
import harmonia.core.PrivacyMode

/**
 * Per-widget options: counter style and whether the name/next date may appear. These
 * can only make a widget more discreet than the app-wide privacy setting.
 * Launched when a widget is added (before Android 12) or reconfigured.
 */
class WidgetConfigureActivity : AppCompatActivity() {
    private var widgetId = AppWidgetManager.INVALID_APPWIDGET_ID

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setResult(RESULT_CANCELED)
        widgetId = intent?.extras?.getInt(AppWidgetManager.EXTRA_APPWIDGET_ID, AppWidgetManager.INVALID_APPWIDGET_ID)
            ?: AppWidgetManager.INVALID_APPWIDGET_ID
        if (widgetId == AppWidgetManager.INVALID_APPWIDGET_ID) {
            finish()
            return
        }

        WindowCompat.setDecorFitsSystemWindows(window, false)
        val nightMode = (resources.configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK) == Configuration.UI_MODE_NIGHT_YES
        WindowCompat.getInsetsController(window, window.decorView).apply {
            isAppearanceLightStatusBars = !nightMode
            isAppearanceLightNavigationBars = !nightMode
        }

        setContentView(R.layout.widget_configure)

        val scroll = findViewById<ScrollView>(R.id.config_scroll)
        ViewCompat.setOnApplyWindowInsetsListener(scroll) { view, insets ->
            val bars = insets.getInsets(WindowInsetsCompat.Type.systemBars())
            view.setPadding(bars.left, bars.top, bars.right, bars.bottom)
            insets
        }

        val snapshot = SnapshotStore.read(this)
        val localized = WidgetRenderer.localizedContext(this, snapshot?.language)
        val widgetSize = WidgetUpdater.sizeFor(this, widgetId) ?: WidgetSize.MEDIUM
        val accent = snapshot?.accent ?: Accent.BERRY
        val privacy = snapshot?.privacy ?: PrivacyMode.DISCREET

        val accentColor = ContextCompat.getColor(this, if (accent == Accent.SAGE) R.color.hm_sage_primary else R.color.hm_berry)
        val onAccentColor = ContextCompat.getColor(this, if (accent == Accent.SAGE) R.color.hm_on_sage else R.color.hm_on_berry)
        val mutedColor = ContextCompat.getColor(this, R.color.hm_ink_muted)
        val lineColor = ContextCompat.getColor(this, R.color.hm_line)

        findViewById<TextView>(R.id.config_title).text = localized.getString(R.string.config_title)

        val privacyNote = findViewById<TextView>(R.id.config_privacy_note)
        val counterSection = findViewById<View>(R.id.config_counter_section)
        val detailsSection = findViewById<View>(R.id.config_details_section)
        val counter = findViewById<RadioGroup>(R.id.config_counter)
        val details = findViewById<SwitchCompat>(R.id.config_details)
        val detailsHint = findViewById<TextView>(R.id.config_details_hint)
        val save = findViewById<Button>(R.id.config_save)

        val radioTint = ColorStateList(
            arrayOf(intArrayOf(android.R.attr.state_checked), intArrayOf()),
            intArrayOf(accentColor, mutedColor),
        )
        listOf(R.id.config_counter_app, R.id.config_counter_days, R.id.config_counter_calendar).forEach { id ->
            val rb = findViewById<RadioButton>(id)
            rb.buttonTintList = radioTint
        }
        findViewById<RadioButton>(R.id.config_counter_app).text = localized.getString(R.string.config_counter_app)
        findViewById<RadioButton>(R.id.config_counter_days).text = localized.getString(R.string.config_counter_days)
        findViewById<RadioButton>(R.id.config_counter_calendar).text = localized.getString(R.string.config_counter_calendar)

        details.thumbTintList = ColorStateList(
            arrayOf(intArrayOf(android.R.attr.state_checked), intArrayOf()),
            intArrayOf(accentColor, ContextCompat.getColor(this, R.color.hm_surface)),
        )
        details.trackTintList = ColorStateList(
            arrayOf(intArrayOf(android.R.attr.state_checked), intArrayOf()),
            intArrayOf(
                ContextCompat.getColor(this, if (accent == Accent.SAGE) R.color.hm_sage_secondary else R.color.hm_rose),
                lineColor,
            ),
        )
        details.text = localized.getString(
            if (widgetSize == WidgetSize.COUNTDOWN) R.string.config_details_countdown else R.string.config_details,
        )
        detailsHint.text = localized.getString(R.string.config_details_hint)
        save.text = localized.getString(R.string.config_save)
        save.backgroundTintList = ColorStateList.valueOf(accentColor)
        save.setTextColor(onAccentColor)

        // Show only options that apply to this widget type.
        if (widgetSize == WidgetSize.SMALL) detailsSection.visibility = View.GONE
        if (widgetSize == WidgetSize.COUNTDOWN) counterSection.visibility = View.GONE

        // Reflect app-wide privacy restrictions honestly instead of leaving inert controls active.
        when (privacy) {
            PrivacyMode.MINIMAL -> {
                privacyNote.visibility = View.VISIBLE
                privacyNote.text = localized.getString(R.string.config_privacy_minimal_note)
                setGroupEnabled(counter, false)
                details.isEnabled = false
            }
            PrivacyMode.DISCREET -> {
                if (widgetSize != WidgetSize.SMALL) {
                    privacyNote.visibility = View.VISIBLE
                    privacyNote.text = localized.getString(R.string.config_privacy_discreet_note)
                    details.isEnabled = false
                }
            }
            PrivacyMode.NORMAL -> Unit
        }

        counter.check(
            when (WidgetConfigStore.counterMode(this, widgetId)) {
                "days" -> R.id.config_counter_days
                "calendar" -> R.id.config_counter_calendar
                else -> R.id.config_counter_app
            },
        )
        details.isChecked = WidgetConfigStore.showDetails(this, widgetId)

        save.setOnClickListener {
            val mode = when (counter.checkedRadioButtonId) {
                R.id.config_counter_days -> "days"
                R.id.config_counter_calendar -> "calendar"
                else -> null
            }
            WidgetConfigStore.save(this, widgetId, mode, details.isChecked)
            WidgetUpdater.update(this, widgetId)
            setResult(RESULT_OK, Intent().putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, widgetId))
            finish()
        }
    }

    private fun setGroupEnabled(group: RadioGroup, enabled: Boolean) {
        for (i in 0 until group.childCount) {
            group.getChildAt(i).isEnabled = enabled
        }
    }
}
