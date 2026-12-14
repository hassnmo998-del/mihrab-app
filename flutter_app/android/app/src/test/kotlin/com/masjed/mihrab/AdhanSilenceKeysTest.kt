package com.masjed.mihrab

import android.content.Context
import android.content.Intent
import android.media.AudioManager
import android.os.SystemClock
import android.view.KeyEvent
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34])
class AdhanSilenceKeysTest {
    private val context: Context get() = RuntimeEnvironment.getApplication()
    private var fakeNow = 10_000L

    @Before
    fun setUp() {
        fakeNow = 10_000L
        AdhanSilenceKeys.clock = { fakeNow }
        AdhanSilenceKeys.disarm()
    }

    @After
    fun tearDown() {
        AdhanSilenceKeys.disarm()
        AdhanSilenceKeys.clock = SystemClock::elapsedRealtime
    }

    @Test
    fun activityHardwareKey_silencesOnFirstPress() {
        var count = 0
        AdhanSilenceKeys.arm(context) { count++ }
        assertTrue(AdhanSilenceKeys.isArmed)

        val consumed = AdhanSilenceKeys.handleActivityKeyEvent(
            KeyEvent(KeyEvent.ACTION_DOWN, KeyEvent.KEYCODE_VOLUME_UP)
        )
        assertTrue(consumed)
        assertEquals(1, count)
        assertFalse(AdhanSilenceKeys.isArmed)

        // Subsequent press when disarmed is not consumed and does not re-fire
        assertFalse(
            AdhanSilenceKeys.handleActivityKeyEvent(
                KeyEvent(KeyEvent.ACTION_DOWN, KeyEvent.KEYCODE_VOLUME_DOWN)
            )
        )
        assertEquals(1, count)
    }

    @Test
    fun volumeBroadcast_whenVolumeAlreadyAtMax_silencesOnFirstPress() {
        var count = 0
        AdhanSilenceKeys.arm(context) { count++ }

        // User presses Vol+ when ALARM volume is already at max (7 -> 7) after 500 ms
        fakeNow += 500L
        context.sendBroadcast(
            Intent(AdhanSilenceKeys.VOLUME_CHANGED)
                .putExtra(AdhanSilenceKeys.EXTRA_STREAM, AudioManager.STREAM_ALARM)
                .putExtra(AdhanSilenceKeys.EXTRA_VALUE, 7)
                .putExtra(AdhanSilenceKeys.EXTRA_PREVIOUS, 7)
        )

        assertEquals(1, count)
        assertFalse(AdhanSilenceKeys.isArmed)
    }

    @Test
    fun volumeBroadcast_stepChange_silencesImmediatelyAfterBriefGuard() {
        var count = 0
        AdhanSilenceKeys.arm(context) { count++ }

        // After 200 ms, pressing Vol- lowers ALARM volume (7 -> 6): silences immediately on first press
        fakeNow += 200L
        context.sendBroadcast(
            Intent(AdhanSilenceKeys.VOLUME_CHANGED)
                .putExtra(AdhanSilenceKeys.EXTRA_STREAM, AudioManager.STREAM_ALARM)
                .putExtra(AdhanSilenceKeys.EXTRA_VALUE, 6)
                .putExtra(AdhanSilenceKeys.EXTRA_PREVIOUS, 7)
        )

        assertEquals(1, count)
    }

    @Test
    fun streamMuteBroadcast_silencesOnFirstPress() {
        var count = 0
        AdhanSilenceKeys.arm(context) { count++ }

        fakeNow += 200L
        context.sendBroadcast(Intent(AdhanSilenceKeys.STREAM_MUTE_CHANGED))

        assertEquals(1, count)
    }

    @Test
    fun powerScreenOff_silencesImmediatelyOnFirstPress() {
        var count = 0
        AdhanSilenceKeys.arm(context) { count++ }

        context.sendBroadcast(Intent(Intent.ACTION_SCREEN_OFF))
        assertEquals(1, count)
    }

    @Test
    fun notificationScreenWake_doesNotSilence_butLaterPowerScreenOnSilences() {
        var count = 0
        AdhanSilenceKeys.arm(context) { count++ }

        // Initial notification wake at 400 ms must NOT silence the adhan
        fakeNow += 400L
        context.sendBroadcast(Intent(Intent.ACTION_SCREEN_ON))
        assertEquals(0, count)
        assertTrue(AdhanSilenceKeys.isArmed)

        // User pressing power button to turn screen on at 1600 ms silences immediately
        fakeNow += 1200L
        context.sendBroadcast(Intent(Intent.ACTION_SCREEN_ON))
        assertEquals(1, count)
        assertFalse(AdhanSilenceKeys.isArmed)
    }
}
