package io.github.asif1011a.safeevac.sos

import android.annotation.SuppressLint
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.Service
import android.bluetooth.BluetoothManager
import android.bluetooth.le.AdvertiseCallback
import android.bluetooth.le.AdvertiseData
import android.bluetooth.le.AdvertiseSettings
import android.bluetooth.le.ScanCallback
import android.bluetooth.le.ScanFilter
import android.bluetooth.le.ScanResult
import android.bluetooth.le.ScanSettings
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import androidx.core.app.NotificationCompat
import androidx.core.app.ServiceCompat

/**
 * Broadcasts a small Bluetooth message and listens for the same kind from nearby phones.
 * It is a foreground service so that Android keeps it running with the screen off.
 */
@SuppressLint("MissingPermission") // The Flutter side asks for the permissions before starting this.
class BeaconService : Service() {
    private val handler = Handler(Looper.getMainLooper())
    private val adapter by lazy { getSystemService(BluetoothManager::class.java)?.adapter }
    private val power by lazy { getSystemService(PowerManager::class.java) }

    private val advertiseCallback = object : AdvertiseCallback() {
        override fun onStartSuccess(settings: AdvertiseSettings) = status("sending")
        override fun onStartFailure(errorCode: Int) = status("send_failed", errorCode)
    }

    private val scanCallback = object : ScanCallback() {
        override fun onScanResult(callbackType: Int, result: ScanResult) {
            val data = result.scanRecord?.getManufacturerSpecificData(COMPANY_ID) ?: return
            if (data.size < MAGIC.size) return
            BeaconChannel.send(mapOf(
                "type" to "heard",
                "payload" to data.copyOfRange(MAGIC.size, data.size),
                "rssi" to result.rssi,
                "screenOn" to power.isInteractive,
                "time" to System.currentTimeMillis(),
            ))
        }

        override fun onScanFailed(errorCode: Int) = status("listen_failed", errorCode)
    }

    /** Android slows down very long scans, so start a fresh one every few minutes. */
    private val refreshScan = object : Runnable {
        override fun run() {
            stopListening()
            startListening()
            handler.postDelayed(this, SCAN_REFRESH_MS)
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val type = if (Build.VERSION.SDK_INT >= 29) ServiceInfo.FOREGROUND_SERVICE_TYPE_CONNECTED_DEVICE else 0
        try {
            ServiceCompat.startForeground(this, NOTIFICATION_ID, notification(), type)
        } catch (e: RuntimeException) {
            status("service_refused")
            stopSelf()
            return START_NOT_STICKY
        }
        val payload = intent?.getByteArrayExtra(EXTRA_PAYLOAD)
        if (payload == null || adapter?.isEnabled != true) {
            status("bluetooth_off")
            stopSelf()
            return START_NOT_STICKY
        }
        startSending(payload)
        handler.removeCallbacks(refreshScan)
        handler.post(refreshScan)
        return START_REDELIVER_INTENT
    }

    override fun onDestroy() {
        handler.removeCallbacksAndMessages(null)
        stopListening()
        if (adapter?.isEnabled == true) adapter?.bluetoothLeAdvertiser?.stopAdvertising(advertiseCallback)
        status("stopped")
        super.onDestroy()
    }

    private fun startSending(payload: ByteArray) {
        val advertiser = adapter?.bluetoothLeAdvertiser ?: return status("cannot_send")
        advertiser.stopAdvertising(advertiseCallback)
        val settings = AdvertiseSettings.Builder()
            .setAdvertiseMode(AdvertiseSettings.ADVERTISE_MODE_LOW_LATENCY)
            .setTxPowerLevel(AdvertiseSettings.ADVERTISE_TX_POWER_HIGH)
            .setConnectable(false)
            .build()
        val data = AdvertiseData.Builder().addManufacturerData(COMPANY_ID, MAGIC + payload).build()
        advertiser.startAdvertising(settings, data, advertiseCallback)
    }

    private fun startListening() {
        // Android only delivers results with the screen off when the scan has a filter.
        val filter = ScanFilter.Builder()
            .setManufacturerData(COMPANY_ID, MAGIC, ByteArray(MAGIC.size) { 0xFF.toByte() })
            .build()
        val settings = ScanSettings.Builder().setScanMode(ScanSettings.SCAN_MODE_LOW_LATENCY).build()
        adapter?.bluetoothLeScanner?.startScan(listOf(filter), settings, scanCallback)
            ?: status("cannot_listen")
    }

    private fun stopListening() {
        if (adapter?.isEnabled == true) adapter?.bluetoothLeScanner?.stopScan(scanCallback)
    }

    private fun status(value: String, code: Int? = null) =
        BeaconChannel.send(mapOf("type" to "status", "status" to value, "code" to code))

    private fun notification(): Notification {
        if (Build.VERSION.SDK_INT >= 26) {
            getSystemService(NotificationManager::class.java).createNotificationChannel(
                NotificationChannel(CHANNEL, "Bluetooth SOS", NotificationManager.IMPORTANCE_LOW))
        }
        return NotificationCompat.Builder(this, CHANNEL)
            .setSmallIcon(android.R.drawable.stat_sys_data_bluetooth)
            .setContentTitle("SafeEvac Bluetooth is on")
            .setContentText("Sending and listening for nearby phones")
            .setOngoing(true)
            .build()
    }

    companion object {
        const val EXTRA_PAYLOAD = "payload"
        /** A classic Bluetooth advert holds 31 bytes. Flags, headers and [MAGIC] use 9 of them. */
        const val MAX_PAYLOAD = 22
        private const val COMPANY_ID = 0xFFFF // Reserved for testing by the Bluetooth SIG.
        private val MAGIC = byteArrayOf(0x53, 0x45) // "SE"
        private const val CHANNEL = "beacon"
        private const val NOTIFICATION_ID = 41
        private const val SCAN_REFRESH_MS = 5 * 60 * 1000L
    }
}
