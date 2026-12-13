package io.github.asif1011a.safeevac

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.github.asif1011a.safeevac.device.DeviceChannel
import io.github.asif1011a.safeevac.sos.BeaconChannel

class MainActivity : FlutterActivity() {
    private var device: DeviceChannel? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        BeaconChannel.register(applicationContext, messenger)
        device = DeviceChannel(this, messenger)
    }

    override fun onDestroy() {
        device?.dispose()
        super.onDestroy()
    }
}
