package com.masjed.mihrab

import android.content.Intent
import android.os.Bundle
import android.provider.Settings
import android.view.KeyEvent
import android.view.WindowManager
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

class MainActivity : AudioServiceActivity() {
    companion object {
        const val CHANNEL_NAME = "com.masjed.mihrab/custom_prayer_notification"
        const val AUDIO_CHANNEL_NAME = "com.masjed.mihrab/audio_transcoder"
        var channel: MethodChannel? = null
    }

    // ضغط الصوت طويل (دقائق لملف ساعة): خيط واحد بعيداً عن الواجهة، ملف بعد ملف
    private val audioWorker = Executors.newSingleThreadExecutor()

    private var pendingAction: String? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        handleIntent(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        handleIntent(intent)
    }

    private fun handleIntent(intent: Intent?) {
        if (intent?.action == "com.masjed.mihrab.OPEN_PRAYER_TIMES") {
            if (channel != null) {
                channel?.invokeMethod("openPrayerTimes", null)
            } else {
                pendingAction = "openPrayerTimes"
            }
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val methodChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL_NAME)
        channel = methodChannel

        methodChannel.setMethodCallHandler { call, result ->
            when (call.method) {
                "getInitialAction" -> {
                    result.success(pendingAction)
                    pendingAction = null
                }
                // جدول الأسبوعين القادمين لشريط مواقيت الصلاة (يعمل بعدها وحده دون التطبيق)
                "syncPrayerNotification" -> {
                    val args = call.arguments as? Map<*, *>
                    val timeline = args?.get("timeline") as? String
                    if (timeline != null) {
                        val enabled = args["enabled"] as? Boolean ?: true
                        PrayerNotificationManager.sync(this, timeline, args["sky"] as? String, enabled)
                        result.success(true)
                    } else {
                        result.error("INVALID_ARGS", "timeline must be a JSON string", null)
                    }
                }
                "cancelCustomPrayerNotification" -> {
                    PrayerNotificationManager.disable(this)
                    result.success(true)
                }
                "schedulePrayerAlarms" -> {
                    val alarms = call.arguments as? List<*>
                    if (alarms != null) {
                        AdhanAlarmManager.syncSchedule(this, alarms.mapNotNull { item ->
                            val map = item as? Map<*, *> ?: return@mapNotNull null
                            val name = map["name"] as? String ?: return@mapNotNull null
                            val time = (map["time"] as? Number)?.toLong() ?: return@mapNotNull null
                            name to time
                        })
                        result.success(true)
                    } else {
                        result.error("INVALID_ARGS", "Alarms list must not be null", null)
                    }
                }
                // التطبيق مفتوح وحان الأذان: يصدح من الخدمة نفسها التي يطلقها المنبّه، مرة واحدة
                "startAdhanNow" -> {
                    val args = call.arguments as? Map<*, *>
                    val name = args?.get("name") as? String
                    val time = (args?.get("time") as? Number)?.toLong()
                    if (name != null && time != null) {
                        AdhanPlaybackService.start(this, name, time)
                        result.success(true)
                    } else {
                        result.error("INVALID_ARGS", "name and time are required", null)
                    }
                }
                "cancelPrayerAlarms" -> {
                    AdhanAlarmManager.cancelAllAlarms(this)
                    result.success(true)
                }
                "silenceNativeAdhan" -> {
                    AdhanAlarmReceiver.stopAdhan(this)
                    result.success(true)
                }
                // معرّف ثابت لهذا الجهاز ولتطبيقنا، لعدّ الأجهزة: التطبيق يرسل بصمته لا قيمته
                "getDeviceKey" -> {
                    result.success(Settings.Secure.getString(contentResolver, Settings.Secure.ANDROID_ID))
                }
                // تسجيل درس جارٍ: الشاشة تبقى مضاءة، فأندرويد يُسكت الميكروفون حين تُطفأ
                "setKeepScreenOn" -> {
                    if (call.arguments == true) {
                        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    } else {
                        window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    }
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }

        // ضغط تسجيل درس جاهز (يُرفع من ملف بدل التسجيل المباشر) بإعدادات التسجيل نفسها
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, AUDIO_CHANNEL_NAME)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "durationMs" -> {
                        val path = call.argument<String>("path")
                        if (path == null) {
                            result.error("INVALID_ARGS", "path is required", null)
                        } else {
                            audioWorker.execute {
                                val duration = try {
                                    AudioTranscoder.durationMs(path)
                                } catch (_: Exception) {
                                    null
                                }
                                runOnUiThread { result.success(duration) }
                            }
                        }
                    }
                    "transcode" -> {
                        val input = call.argument<String>("input")
                        val output = call.argument<String>("output")
                        val bitRate = call.argument<Number>("bitRate")?.toInt()
                        val sampleRate = call.argument<Number>("sampleRate")?.toInt()
                        val startMs = call.argument<Number>("startMs")?.toLong() ?: 0L
                        val maxMs = call.argument<Number>("maxMs")?.toLong() ?: -1L
                        if (input == null || output == null || bitRate == null || sampleRate == null) {
                            result.error("INVALID_ARGS", "input, output, bitRate and sampleRate are required", null)
                        } else {
                            audioWorker.execute {
                                try {
                                    val written = AudioTranscoder.transcode(input, output, bitRate, sampleRate, startMs, maxMs)
                                    runOnUiThread { result.success(written) }
                                } catch (e: Exception) {
                                    runOnUiThread { result.error("TRANSCODE_FAILED", e.message, null) }
                                }
                            }
                        }
                    }
                    else -> result.notImplemented()
                }
            }

        if (pendingAction != null) {
            methodChannel.invokeMethod(pendingAction!!, null)
            pendingAction = null
        }
    }

    override fun dispatchKeyEvent(event: KeyEvent): Boolean {
        if (AdhanSilenceKeys.handleActivityKeyEvent(event)) {
            return true
        }
        return super.dispatchKeyEvent(event)
    }

    override fun onDestroy() {
        if (channel != null) {
            channel = null
        }
        super.onDestroy()
    }
}
