package io.github.asif1011a.safeevac.device

import android.app.Activity
import android.content.Context
import android.hardware.camera2.CameraAccessException
import android.hardware.camera2.CameraCharacteristics
import android.hardware.camera2.CameraManager
import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioManager
import android.media.AudioTrack
import android.os.BatteryManager
import android.os.Handler
import android.os.Looper
import android.view.WindowManager
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import kotlin.math.PI
import kotlin.math.sin

/** Screen, siren, torch and battery for the Flutter side. */
class DeviceChannel(private val activity: Activity, messenger: BinaryMessenger) {
    private val handler = Handler(Looper.getMainLooper())
    private val audio = activity.getSystemService(Context.AUDIO_SERVICE) as AudioManager
    private val cameras = activity.getSystemService(Context.CAMERA_SERVICE) as CameraManager
    private var siren: AudioTrack? = null
    private var volumeBefore = 0
    private var torch: String? = null

    init {
        MethodChannel(messenger, "safeevac/device").setMethodCallHandler { call, result ->
            val on = call.arguments as? Boolean ?: false
            when (call.method) {
                "keepScreenOn" -> {
                    if (on) activity.window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    else activity.window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    result.success(null)
                }
                "siren" -> result.success(if (on) startSiren() else stopSiren())
                "torch" -> result.success(if (on) startTorch() else stopTorch())
                "battery" -> {
                    val battery = activity.getSystemService(Context.BATTERY_SERVICE) as BatteryManager
                    result.success(battery.getIntProperty(BatteryManager.BATTERY_PROPERTY_CAPACITY))
                }
                else -> result.notImplemented()
            }
        }
    }

    fun dispose() {
        stopSiren()
        stopTorch()
    }

    /** One second of a rising and falling tone, played in a loop. It peaks near 3 kHz, where ears hear best. */
    private fun startSiren(): Boolean {
        if (siren != null) return true
        val rate = 44100
        val samples = ShortArray(rate)
        var phase = 0.0
        for (i in samples.indices) {
            val sweep = (1 - kotlin.math.cos(2 * PI * i / rate)) / 2
            phase += 2 * PI * (1400 + 1700 * sweep) / rate
            samples[i] = (if (sin(phase) >= 0) 26000 else -26000).toShort()
        }
        return try {
            val track = AudioTrack(
                AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_ALARM)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION).build(),
                AudioFormat.Builder().setSampleRate(rate).setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                    .setChannelMask(AudioFormat.CHANNEL_OUT_MONO).build(),
                samples.size * 2, AudioTrack.MODE_STATIC, AudioManager.AUDIO_SESSION_ID_GENERATE)
            track.write(samples, 0, samples.size)
            track.setLoopPoints(0, samples.size, -1)
            volumeBefore = audio.getStreamVolume(AudioManager.STREAM_ALARM)
            audio.setStreamVolume(AudioManager.STREAM_ALARM, audio.getStreamMaxVolume(AudioManager.STREAM_ALARM), 0)
            track.play()
            siren = track
            true
        } catch (e: RuntimeException) {
            false
        }
    }

    private fun stopSiren(): Boolean {
        val track = siren ?: return false
        siren = null
        track.release()
        try {
            audio.setStreamVolume(AudioManager.STREAM_ALARM, volumeBefore, 0)
        } catch (e: SecurityException) {
            // Do Not Disturb can block volume changes. The siren is off either way.
        }
        return false
    }

    private fun startTorch(): Boolean {
        if (torch != null) return true
        torch = try {
            cameras.cameraIdList.firstOrNull {
                cameras.getCameraCharacteristics(it).get(CameraCharacteristics.FLASH_INFO_AVAILABLE) == true
            }
        } catch (e: CameraAccessException) {
            null
        }
        if (torch == null) return false
        flash(0)
        return true
    }

    private fun flash(step: Int) {
        val id = torch ?: return
        val units = MORSE[step % MORSE.size]
        try {
            cameras.setTorchMode(id, units > 0)
        } catch (e: CameraAccessException) {
            // Another app is using the camera. Keep trying.
        } catch (e: IllegalArgumentException) {
            return
        }
        handler.postDelayed({ flash(step + 1) }, kotlin.math.abs(units) * UNIT_MS)
    }

    private fun stopTorch(): Boolean {
        val id = torch ?: return false
        torch = null
        handler.removeCallbacksAndMessages(null)
        try {
            cameras.setTorchMode(id, false)
        } catch (e: CameraAccessException) {
            // Nothing to switch off.
        }
        return false
    }

    companion object {
        private const val UNIT_MS = 220L

        /** SOS in Morse: light on for positive units, off for negative ones. */
        private val MORSE = intArrayOf(1, -1, 1, -1, 1, -3, 3, -1, 3, -1, 3, -3, 1, -1, 1, -1, 1, -7)
    }
}
