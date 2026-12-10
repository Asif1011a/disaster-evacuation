package io.github.asif1011a.safeevac.sos

import android.content.Context
import android.content.Intent
import android.os.Handler
import android.os.Looper
import androidx.core.content.ContextCompat
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

/** Connects the Flutter side to [BeaconService]. */
object BeaconChannel {
    private val main = Handler(Looper.getMainLooper())
    private var sink: EventChannel.EventSink? = null

    fun register(context: Context, messenger: BinaryMessenger) {
        MethodChannel(messenger, "safeevac/beacon").setMethodCallHandler { call, result ->
            val service = Intent(context, BeaconService::class.java)
            when (call.method) {
                "start" -> {
                    val payload = call.arguments as? ByteArray
                    // No payload means: only listen, and pass other people's messages on.
                    if (payload != null && payload.size != BeaconService.MESSAGE_SIZE) {
                        result.error("bad_payload", "A message must be ${BeaconService.MESSAGE_SIZE} bytes", null)
                    } else {
                        try {
                            ContextCompat.startForegroundService(
                                context, service.putExtra(BeaconService.EXTRA_PAYLOAD, payload))
                            result.success(null)
                        } catch (e: RuntimeException) {
                            result.error("start_failed", e.message, null)
                        }
                    }
                }
                "stop" -> {
                    context.stopService(service)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
        EventChannel(messenger, "safeevac/beacon/events").setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: EventChannel.EventSink) { sink = events }
            override fun onCancel(arguments: Any?) { sink = null }
        })
    }

    fun send(event: Map<String, Any?>) {
        main.post { sink?.success(event) }
    }
}
