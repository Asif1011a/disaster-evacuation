package io.github.asif1011a.safeevac.sos

import android.annotation.SuppressLint
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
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
import androidx.core.app.NotificationCompat
import androidx.core.app.ServiceCompat

/**
 * Sends this phone's SOS over Bluetooth, listens for SOS messages from nearby phones, and passes those on
 * so they travel further than one phone can reach. A phone can only send one message at a time, so it
 * takes turns. It is a foreground service so that Android keeps it running with the screen off.
 *
 * The message layout is in lib/features/sos/sos_message.dart. This class only reads the sender (bytes 0-3),
 * the message number (byte 4) and the hop count (byte 5).
 */
@SuppressLint("MissingPermission") // The Flutter side asks for the permissions before starting this.
class BeaconService : Service() {
    private val handler = Handler(Looper.getMainLooper())
    private val adapter by lazy { getSystemService(BluetoothManager::class.java)?.adapter }

    private class Relay(val message: ByteArray, val heardAt: Long)

    private var own: ByteArray? = null
    private var listening = false
    private val relays = LinkedHashMap<Int, Relay>()
    private var turn = 0
    private var sendingNow: ByteArray? = null

    private val advertiseCallback = object : AdvertiseCallback() {
        override fun onStartSuccess(settings: AdvertiseSettings) = status("sending")
        override fun onStartFailure(errorCode: Int) = status("send_failed", errorCode)
    }

    private val scanCallback = object : ScanCallback() {
        override fun onScanResult(callbackType: Int, result: ScanResult) {
            val data = result.scanRecord?.getManufacturerSpecificData(COMPANY_ID) ?: return
            if (data.size != MAGIC.size + MESSAGE_SIZE) return
            val message = data.copyOfRange(MAGIC.size, data.size)
            if (own?.let { sender(it) == sender(message) } == true) return // Our own message, passed back to us.
            keepForRelay(message)
            BeaconChannel.send(mapOf("type" to "heard", "payload" to message, "rssi" to result.rssi))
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

    /** Sends our own message every other turn, and other people's in between. */
    private val rotate = object : Runnable {
        override fun run() {
            val old = System.currentTimeMillis() - RELAY_FOR_MS
            relays.values.removeAll { it.heardAt < old }
            val others = relays.values.map { it.message }
            val mine = own
            val next = when {
                mine != null && (turn % 2 == 0 || others.isEmpty()) -> mine
                others.isNotEmpty() -> others[(if (mine == null) turn else turn / 2) % others.size]
                else -> null
            }
            turn++
            if (next == null) stopSending() else if (!next.contentEquals(sendingNow)) startSending(next)
            handler.postDelayed(this, TURN_MS)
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
        if (adapter?.isEnabled != true) {
            status("bluetooth_off")
            stopSelf()
            return START_NOT_STICKY
        }
        own = intent?.getByteArrayExtra(EXTRA_PAYLOAD)
        turn = 0
        handler.removeCallbacks(rotate)
        handler.post(rotate)
        if (!listening) handler.post(refreshScan)
        return START_REDELIVER_INTENT
    }

    override fun onDestroy() {
        handler.removeCallbacksAndMessages(null)
        stopListening()
        stopSending()
        status("stopped")
        super.onDestroy()
    }

    private fun sender(message: ByteArray) =
        (message[0].toInt() and 0xFF shl 24) or (message[1].toInt() and 0xFF shl 16) or
            (message[2].toInt() and 0xFF shl 8) or (message[3].toInt() and 0xFF)

    private fun keepForRelay(message: ByteArray) {
        val hops = message[HOPS].toInt()
        if (hops !in 0 until MAX_HOPS) return
        val next = message.copyOf().also { it[HOPS] = (hops + 1).toByte() }
        val id = sender(message)
        val before = relays[id]
        // Keep the copy that has travelled least, unless this is a newer message.
        if (before != null && before.message[NUMBER] == next[NUMBER] && before.message[HOPS] < next[HOPS]) return
        relays.remove(id)
        relays[id] = Relay(next, System.currentTimeMillis())
        if (relays.size > MAX_RELAYS) relays.remove(relays.keys.first())
    }

    private fun stopSending() {
        sendingNow = null
        if (adapter?.isEnabled == true) adapter?.bluetoothLeAdvertiser?.stopAdvertising(advertiseCallback)
    }

    private fun startSending(payload: ByteArray) {
        val advertiser = adapter?.bluetoothLeAdvertiser ?: return status("cannot_send")
        sendingNow = payload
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
        listening = true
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
        val open = PendingIntent.getActivity(
            this, 0, packageManager.getLaunchIntentForPackage(packageName), PendingIntent.FLAG_IMMUTABLE)
        return NotificationCompat.Builder(this, CHANNEL)
            .setSmallIcon(android.R.drawable.stat_sys_data_bluetooth)
            .setContentTitle("SafeEvac SOS is on")
            .setContentText("Reaching nearby phones over Bluetooth")
            .setContentIntent(open)
            .setOngoing(true)
            .build()
    }

    companion object {
        const val EXTRA_PAYLOAD = "payload"
        /** A classic Bluetooth advert holds 31 bytes. Flags, headers and [MAGIC] use 9, so up to 22 would fit. */
        const val MESSAGE_SIZE = 17
        private const val NUMBER = 4
        private const val HOPS = 5
        private const val MAX_HOPS = 3
        private const val MAX_RELAYS = 12
        private const val RELAY_FOR_MS = 10 * 60 * 1000L
        private const val TURN_MS = 3000L
        private const val COMPANY_ID = 0xFFFF // Reserved for testing by the Bluetooth SIG.
        private val MAGIC = byteArrayOf(0x53, 0x45) // "SE"
        private const val CHANNEL = "beacon"
        private const val NOTIFICATION_ID = 41
        private const val SCAN_REFRESH_MS = 5 * 60 * 1000L
    }
}
