package io.github.asif1011a.safeevac

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.github.asif1011a.safeevac.sos.BeaconChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        BeaconChannel.register(applicationContext, flutterEngine.dartExecutor.binaryMessenger)
    }
}
