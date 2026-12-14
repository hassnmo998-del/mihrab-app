package com.masjed.mihrab

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.database.ContentObserver
import android.media.AudioManager
import android.media.VolumeProvider
import android.media.session.MediaSession
import android.media.session.PlaybackState
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.os.SystemClock
import android.provider.Settings
import android.util.Log
import android.view.KeyEvent
import androidx.core.content.ContextCompat

/**
 * While the adhan sounds, pressing ANY hardware button (volume up, volume down, mute,
 * power, headset/media buttons, etc.) silences it on the VERY FIRST press — with the app
 * open, closed, or the screen locked.
 *
 * Why multiple complementary layers are used together:
 * 1. [handleActivityKeyEvent]: when the app (or full-screen intent) is visible, intercepts
 *    hardware keys on the first [KeyEvent.ACTION_DOWN] in 0 ms before the volume HUD opens.
 * 2. [MediaSession] with full [MediaSession.Callback] + [VolumeProvider]: catches volume and
 *    headset/media keys from background/lockscreen on devices that route keys to the session.
 * 3. System [ContentObserver] on [Settings.System.CONTENT_URI]: detects volume changes
 *    immediately without broadcast queue lag (even in Doze / aggressive OEM ROMs).
 * 4. Volume/Mute/Ringer broadcast receiver (exported on API 33+): catches `VOLUME_CHANGED_ACTION`
 *    EVEN when `value == previous` (volume already at max or min, or OEM first-press HUD wake!),
 *    plus `STREAM_MUTE_CHANGED_ACTION` and `RINGER_MODE_CHANGED_ACTION`.
 * 5. Power key via screen on/off:
 *    - Screen on: kept on (dim) while the adhan plays so it cannot time out and screen-off is
 *      strictly the user's power press.
 *    - Screen off: screen-on is the user's power press — except in the initial notification wake
 *      window ([SYSTEM_WAKE_WINDOW_MS]), where the screen is instead kept on so the adhan never
 *      silences itself.
 */
internal object AdhanSilenceKeys {
    private const val TAG = "AdhanSilenceKeys"
    internal const val VOLUME_CHANGED = "android.media.VOLUME_CHANGED_ACTION"
    internal const val STREAM_MUTE_CHANGED = "android.media.STREAM_MUTE_CHANGED_ACTION"
    internal const val EXTRA_STREAM = "android.media.EXTRA_VOLUME_STREAM_TYPE"
    internal const val EXTRA_VALUE = "android.media.EXTRA_VOLUME_STREAM_VALUE"
    internal const val EXTRA_PREVIOUS = "android.media.EXTRA_PREV_VOLUME_STREAM_VALUE"

    /** A screen-on this soon after the adhan starts may be its own notification waking the phone. */
    internal const val SYSTEM_WAKE_WINDOW_MS = 1500L

    /** Ignore only immediate startup noise (< 150 ms) for genuine volume/mute changes. */
    internal const val VOLUME_CHANGE_MIN_MS = 150L

    /**
     * When volume is already at max or min (or an OEM wakes the volume HUD on the first click),
     * Android sends `VOLUME_CHANGED_ACTION` with `value == previous`. After a brief 450 ms guard
     * against any sticky/audio-init sync broadcast, treat that first press as an immediate silence.
     */
    internal const val VOLUME_EDGE_MIN_MS = 450L

    private val userStreams = intArrayOf(
        AudioManager.STREAM_ALARM,
        AudioManager.STREAM_MUSIC,
        AudioManager.STREAM_RING,
        AudioManager.STREAM_NOTIFICATION,
        AudioManager.STREAM_VOICE_CALL,
    )

    private val activitySilenceKeyCodes = setOf(
        KeyEvent.KEYCODE_VOLUME_UP,
        KeyEvent.KEYCODE_VOLUME_DOWN,
        KeyEvent.KEYCODE_VOLUME_MUTE,
        KeyEvent.KEYCODE_MUTE,
        KeyEvent.KEYCODE_HEADSETHOOK,
        KeyEvent.KEYCODE_MEDIA_PLAY_PAUSE,
        KeyEvent.KEYCODE_MEDIA_PAUSE,
        KeyEvent.KEYCODE_MEDIA_STOP,
        KeyEvent.KEYCODE_CAMERA,
        KeyEvent.KEYCODE_FOCUS,
        KeyEvent.KEYCODE_ASSIST,
        KeyEvent.KEYCODE_VOICE_ASSIST,
        KeyEvent.KEYCODE_POWER,
        KeyEvent.KEYCODE_SLEEP,
        KeyEvent.KEYCODE_WAKEUP,
    )

    internal var clock: () -> Long = SystemClock::elapsedRealtime

    private var appContext: Context? = null
    private var session: MediaSession? = null
    private var screenReceiver: BroadcastReceiver? = null
    private var volumeReceiver: BroadcastReceiver? = null
    private var volumeObserver: ContentObserver? = null
    private var screenLock: PowerManager.WakeLock? = null
    @Volatile
    private var onSilence: (() -> Unit)? = null
    private var armedAt = 0L
    private var initialVolumes = HashMap<Int, Int>()
    private var initialRingerMode = AudioManager.RINGER_MODE_NORMAL

    /** True while actively armed for an ongoing live adhan. */
    val isArmed: Boolean
        get() = onSilence != null

    /**
     * Called from [MainActivity.dispatchKeyEvent]. If an adhan is playing and the user presses
     * any supported hardware key, silences immediately on the first [KeyEvent.ACTION_DOWN].
     */
    fun handleActivityKeyEvent(event: KeyEvent?): Boolean {
        if (!isArmed || event == null) return false
        if (event.keyCode !in activitySilenceKeyCodes) return false
        if (event.action == KeyEvent.ACTION_DOWN) {
            fire("activity hardware key ${event.keyCode}")
        }
        return true
    }

    /** Starts listening. [silence] runs once, on the first key, after listening has stopped. */
    fun arm(context: Context, silence: () -> Unit) {
        disarm()
        val app = context.applicationContext
        appContext = app
        onSilence = silence
        armedAt = clock()

        val power = app.getSystemService(Context.POWER_SERVICE) as PowerManager
        if (power.isInteractive) keepScreenOn(power)

        val audioManager = app.getSystemService(Context.AUDIO_SERVICE) as? AudioManager
        initialVolumes = HashMap()
        if (audioManager != null) {
            for (stream in userStreams) {
                try {
                    initialVolumes[stream] = audioManager.getStreamVolume(stream)
                } catch (_: Exception) {
                }
            }
            initialRingerMode = try {
                audioManager.ringerMode
            } catch (_: Exception) {
                AudioManager.RINGER_MODE_NORMAL
            }
        }

        // Layer 2: Active MediaSession with Callback + Remote VolumeProvider
        try {
            session = MediaSession(app, "MihrabAdhan").apply {
                setCallback(object : MediaSession.Callback() {
                    override fun onMediaButtonEvent(mediaButtonIntent: Intent): Boolean {
                        fire("media session button")
                        return true
                    }

                    override fun onPause() = fire("media session pause")
                    override fun onStop() = fire("media session stop")
                })
                setPlaybackState(
                    PlaybackState.Builder()
                        .setActions(
                            PlaybackState.ACTION_STOP or
                                PlaybackState.ACTION_PAUSE or
                                PlaybackState.ACTION_PLAY_PAUSE
                        )
                        .setState(PlaybackState.STATE_PLAYING, 0L, 1f)
                        .build()
                )
                setPlaybackToRemote(object : VolumeProvider(VOLUME_CONTROL_RELATIVE, 100, 50) {
                    // 0 is the key being released; any non-zero direction is an immediate press
                    override fun onAdjustVolume(direction: Int) {
                        if (direction != 0) fire("media session volume key ($direction)")
                    }

                    override fun onSetVolumeTo(volume: Int) = fire("media session volume slider")
                })
                isActive = true
            }
        } catch (e: Exception) {
            Log.w(TAG, "No media session for the volume keys", e)
        }

        // Layer 3: Settings.System ContentObserver for zero-latency volume detection
        if (audioManager != null) {
            try {
                val observer = object : ContentObserver(Handler(Looper.getMainLooper())) {
                    override fun onChange(selfChange: Boolean) {
                        val sinceStart = clock() - armedAt
                        if (sinceStart < VOLUME_CHANGE_MIN_MS) return
                        for (stream in userStreams) {
                            val prev = initialVolumes[stream] ?: continue
                            val nowVol = try {
                                audioManager.getStreamVolume(stream)
                            } catch (_: Exception) {
                                continue
                            }
                            if (nowVol != prev) {
                                fire("settings volume observer (stream=$stream, $prev->$nowVol)")
                                return
                            }
                        }
                    }
                }
                app.contentResolver.registerContentObserver(
                    Settings.System.CONTENT_URI,
                    true,
                    observer
                )
                volumeObserver = observer
            } catch (e: Exception) {
                Log.w(TAG, "Could not register volume content observer", e)
            }
        }

        // Layer 4a: Screen on/off (Power button) — system protected broadcasts
        val screenRx = object : BroadcastReceiver() {
            override fun onReceive(c: Context, intent: Intent?) {
                val sinceStart = clock() - armedAt
                when (intent?.action) {
                    Intent.ACTION_SCREEN_OFF -> fire("power key, screen off")
                    Intent.ACTION_SCREEN_ON ->
                        if (sinceStart < SYSTEM_WAKE_WINDOW_MS) {
                            keepScreenOn(power)
                        } else {
                            fire("power key, screen on")
                        }
                }
            }
        }
        try {
            val screenFilter = IntentFilter().apply {
                addAction(Intent.ACTION_SCREEN_OFF)
                addAction(Intent.ACTION_SCREEN_ON)
            }
            ContextCompat.registerReceiver(
                app,
                screenRx,
                screenFilter,
                ContextCompat.RECEIVER_NOT_EXPORTED
            )
            screenReceiver = screenRx
        } catch (e: Exception) {
            Log.w(TAG, "Could not listen for power key screen broadcasts", e)
        }

        // Layer 4b: Volume / Mute / Ringer broadcasts — exported so OEM volume broadcasts arrive on API 33+
        val volRx = object : BroadcastReceiver() {
            override fun onReceive(c: Context, intent: Intent?) {
                val sinceStart = clock() - armedAt
                when (intent?.action) {
                    VOLUME_CHANGED -> {
                        val stream = intent.getIntExtra(EXTRA_STREAM, -1)
                        if (stream !in userStreams) return
                        val cur = intent.getIntExtra(EXTRA_VALUE, -1)
                        val prev = intent.getIntExtra(EXTRA_PREVIOUS, -1)
                        val changed = cur != prev
                        if (changed && sinceStart >= VOLUME_CHANGE_MIN_MS) {
                            fire("volume changed broadcast (stream=$stream, $prev->$cur)")
                        } else if (!changed && cur >= 0 && sinceStart >= VOLUME_EDGE_MIN_MS) {
                            // User pressed Vol+ at max, Vol- at min, or OEM first-press HUD wake
                            fire("volume edge/wake broadcast (stream=$stream, val=$cur)")
                        }
                    }
                    STREAM_MUTE_CHANGED -> {
                        if (sinceStart >= VOLUME_CHANGE_MIN_MS) {
                            fire("stream mute changed")
                        }
                    }
                    AudioManager.RINGER_MODE_CHANGED_ACTION -> {
                        if (sinceStart < VOLUME_CHANGE_MIN_MS) return
                        val mode = intent.getIntExtra(AudioManager.EXTRA_RINGER_MODE, initialRingerMode)
                        if (mode != initialRingerMode) {
                            fire("ringer mode changed ($initialRingerMode->$mode)")
                        }
                    }
                }
            }
        }
        try {
            val volFilter = IntentFilter().apply {
                addAction(VOLUME_CHANGED)
                addAction(STREAM_MUTE_CHANGED)
                addAction(AudioManager.RINGER_MODE_CHANGED_ACTION)
            }
            ContextCompat.registerReceiver(
                app,
                volRx,
                volFilter,
                ContextCompat.RECEIVER_EXPORTED
            )
            volumeReceiver = volRx
        } catch (e: Exception) {
            Log.w(TAG, "Could not listen for volume broadcasts", e)
        }
    }

    /** Stops listening. Safe to call when nothing is armed. */
    fun disarm() {
        onSilence = null
        volumeObserver?.let {
            try {
                appContext?.contentResolver?.unregisterContentObserver(it)
            } catch (_: Exception) {
            }
        }
        volumeObserver = null
        screenReceiver?.let {
            try {
                appContext?.unregisterReceiver(it)
            } catch (_: Exception) {
            }
        }
        screenReceiver = null
        volumeReceiver?.let {
            try {
                appContext?.unregisterReceiver(it)
            } catch (_: Exception) {
            }
        }
        volumeReceiver = null
        session?.let {
            try {
                it.isActive = false
                it.release()
            } catch (_: Exception) {
            }
        }
        session = null
        screenLock?.let {
            try {
                if (it.isHeld) it.release()
            } catch (_: Exception) {
            }
        }
        screenLock = null
        initialVolumes.clear()
        appContext = null
    }

    private fun fire(reason: String) {
        val silence = onSilence ?: return
        Log.d(TAG, "Adhan silenced by $reason")
        disarm()
        silence()
    }

    /** Keeps a lit screen from timing out; it does not wake a dark one. */
    @Suppress("DEPRECATION")
    private fun keepScreenOn(power: PowerManager) {
        if (screenLock?.isHeld == true) return
        try {
            screenLock = power.newWakeLock(PowerManager.SCREEN_DIM_WAKE_LOCK, "Mihrab:AdhanScreen").apply {
                setReferenceCounted(false)
                acquire(10 * 60 * 1000L)
            }
        } catch (e: Exception) {
            Log.w(TAG, "Could not keep the screen on", e)
        }
    }
}
