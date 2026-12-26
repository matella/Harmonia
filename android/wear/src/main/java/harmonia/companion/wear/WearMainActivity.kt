package harmonia.companion.wear

import android.content.Intent
import android.content.SharedPreferences
import android.net.Uri
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.wear.compose.foundation.lazy.ScalingLazyColumn
import androidx.wear.compose.foundation.lazy.rememberScalingLazyListState
import androidx.wear.compose.material3.Button
import androidx.wear.compose.material3.ButtonDefaults
import androidx.wear.compose.material3.MaterialTheme
import androidx.wear.compose.material3.Text
import androidx.wear.remote.interactions.RemoteActivityHelper
import harmonia.core.Accent
import harmonia.core.CounterMode
import harmonia.core.Glance
import harmonia.core.GlanceContent
import java.time.Instant
import java.time.ZoneId

private val Berry = Color(0xFFD18A9A)
private val Sage = Color(0xFFA7B49F)
private val Ink = Color(0xFFF5EEEC)
private val InkMuted = Color(0xFFC0B0B3)
private val OnAccent = Color(0xFF1D1518)

/**
 * Glanceable watch screen: duration, total days and the next date (privacy permitting).
 * Editing stays on the phone; a button opens the phone app.
 */
class WearMainActivity : ComponentActivity() {
    private var content by mutableStateOf<GlanceContent>(GlanceContent.Placeholder)
    private val snapshotListener = SharedPreferences.OnSharedPreferenceChangeListener { _, _ ->
        reload()
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContent { MaterialTheme { WatchScreen(content, onOpenPhone = ::openOnPhone) } }
    }

    override fun onStart() {
        super.onStart()
        reload()
        WearSnapshotStore.registerListener(this, snapshotListener)
    }

    override fun onStop() {
        WearSnapshotStore.unregisterListener(this, snapshotListener)
        super.onStop()
    }

    private fun reload() {
        content = Glance.resolve(WearSnapshotStore.read(this), Instant.now(), ZoneId.systemDefault())
    }

    private fun openOnPhone() {
        val intent = Intent(Intent.ACTION_VIEW, Uri.parse("harmonia://home")).addCategory(Intent.CATEGORY_BROWSABLE)
        runCatching { RemoteActivityHelper(this).startRemoteActivity(intent) }
    }
}

@Composable
private fun WatchScreen(content: GlanceContent, onOpenPhone: () -> Unit) {
    val listState = rememberScalingLazyListState()
    val context = LocalContext.current
    val showBrand = content !is GlanceContent.Counter || content.showBrand
    val accent = if (content is GlanceContent.Counter && content.accent == Accent.SAGE) Sage else Berry
    val headerText = when {
        content is GlanceContent.Counter && content.name != null -> stringResource(R.string.with_name, content.name!!)
        else -> stringResource(R.string.app_name)
    }

    ScalingLazyColumn(
        state = listState,
        modifier = Modifier.fillMaxWidth(),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(6.dp),
    ) {
        if (showBrand) {
            item {
                Text(
                    text = headerText,
                    color = InkMuted,
                    fontFamily = FontFamily.Serif,
                    fontSize = 13.sp,
                    textAlign = TextAlign.Center,
                    modifier = Modifier.semantics { heading() },
                )
            }
        }
        when (content) {
            GlanceContent.Placeholder -> item {
                Text(
                    text = stringResource(R.string.watch_placeholder),
                    color = Ink,
                    textAlign = TextAlign.Center,
                    modifier = Modifier.padding(horizontal = 16.dp),
                )
            }
            is GlanceContent.Counter -> {
                val texts = WatchTexts(context, content)
                val showCalendar = content.counterMode == CounterMode.CALENDAR &&
                    (content.calendar.years > 0 || content.calendar.months > 0)
                item {
                    Text(
                        text = if (showCalendar) texts.duration else texts.daysNumber,
                        color = accent,
                        fontFamily = FontFamily.Serif,
                        fontSize = if (showCalendar) 20.sp else 28.sp,
                        textAlign = TextAlign.Center,
                        modifier = Modifier.padding(horizontal = 12.dp),
                    )
                }
                item {
                    Text(
                        text = if (showCalendar) texts.daysTogether else texts.daysLabel,
                        color = Ink,
                        fontSize = 14.sp,
                        textAlign = TextAlign.Center,
                    )
                }
                texts.nextLine?.let { line ->
                    item {
                        Text(
                            text = line,
                            color = InkMuted,
                            fontSize = 13.sp,
                            textAlign = TextAlign.Center,
                            modifier = Modifier.padding(horizontal = 16.dp, vertical = 4.dp),
                        )
                    }
                }
            }
        }
        item {
            Button(
                onClick = onOpenPhone,
                colors = ButtonDefaults.buttonColors(containerColor = accent, contentColor = OnAccent),
                modifier = Modifier.padding(top = 8.dp),
            ) {
                Text(
                    text = stringResource(R.string.open_on_phone),
                    textAlign = TextAlign.Center,
                )
            }
        }
    }
}
