package com.poktan.srimulyo.poktan_srimulyo

import android.Manifest
import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothManager
import android.bluetooth.BluetoothSocket
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.IOException
import java.util.UUID

class MainActivity : FlutterActivity() {
    private val UPDATER_CHANNEL = "com.poktan.srimulyo/updater"
    private val PRINTER_CHANNEL = "com.poktan.srimulyo/printer"
    private val SPP_UUID: UUID = UUID.fromString("00001101-0000-1000-8000-00805F9B34FB")
    private val BT_PERMISSION_REQ_CODE = 1042

    private var activeSocket: BluetoothSocket? = null
    private var connectedAddress: String? = null
    private var connectedName: String? = null
    private var pendingPermResult: MethodChannel.Result? = null
    private val mainHandler = Handler(Looper.getMainLooper())

    private fun getBluetoothAdapter(): BluetoothAdapter? {
        val btManager = getSystemService(Context.BLUETOOTH_SERVICE) as? BluetoothManager
        return btManager?.adapter
    }

    private fun hasBluetoothConnectPermission(): Boolean {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            ContextCompat.checkSelfPermission(this, Manifest.permission.BLUETOOTH_CONNECT) == PackageManager.PERMISSION_GRANTED
        } else {
            true
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == BT_PERMISSION_REQ_CODE) {
            val granted = grantResults.isNotEmpty() && grantResults.all { it == PackageManager.PERMISSION_GRANTED }
            pendingPermResult?.success(granted)
            pendingPermResult = null
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        // ============================================================
        // 1. CHANNEL OTA AUTO-UPDATER & FILE OPENER
        // ============================================================
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, UPDATER_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "getAppVersion" -> {
                    try {
                        val pInfo = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                            packageManager.getPackageInfo(packageName, PackageManager.PackageInfoFlags.of(0))
                        } else {
                            @Suppress("DEPRECATION")
                            packageManager.getPackageInfo(packageName, 0)
                        }
                        val versionCode = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                            pInfo.longVersionCode.toInt()
                        } else {
                            @Suppress("DEPRECATION")
                            pInfo.versionCode
                        }
                        result.success(
                            mapOf(
                                "versionName" to (pInfo.versionName ?: "1.6.0"),
                                "versionCode" to versionCode
                            )
                        )
                    } catch (e: Exception) {
                        result.success(mapOf("versionName" to "1.6.0", "versionCode" to 6))
                    }
                }

                "getUpdateDir" -> {
                    val dir = externalCacheDir ?: cacheDir
                    if (!dir.exists()) dir.mkdirs()
                    result.success(dir.absolutePath)
                }

                "canInstallPackages" -> {
                    val canInstall = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                        packageManager.canRequestPackageInstalls()
                    } else {
                        true
                    }
                    result.success(canInstall)
                }

                "openInstallPermissionSettings" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                        val intent = Intent(
                            Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                            Uri.parse("package:$packageName")
                        )
                        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        startActivity(intent)
                    }
                    result.success(true)
                }

                "installApk" -> {
                    val path = call.argument<String>("path")
                    if (path.isNullOrEmpty()) {
                        result.error("INVALID_PATH", "Path file APK kosong.", null)
                        return@setMethodCallHandler
                    }
                    val apkFile = File(path)
                    if (!apkFile.exists()) {
                        result.error("NOT_FOUND", "File APK tidak ditemukan di $path", null)
                        return@setMethodCallHandler
                    }

                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && !packageManager.canRequestPackageInstalls()) {
                        val permIntent = Intent(
                            Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                            Uri.parse("package:$packageName")
                        )
                        permIntent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        startActivity(permIntent)
                        result.success("NEED_PERMISSION")
                        return@setMethodCallHandler
                    }

                    try {
                        val apkUri = FileProvider.getUriForFile(
                            this,
                            "$packageName.fileprovider",
                            apkFile
                        )
                        val installIntent = Intent(Intent.ACTION_VIEW).apply {
                            setDataAndType(apkUri, "application/vnd.android.package-archive")
                            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                        }
                        startActivity(installIntent)
                        result.success("STARTED")
                    } catch (e: Exception) {
                        result.error("INSTALL_ERROR", e.message, null)
                    }
                }

                "openFile" -> {
                    val path = call.argument<String>("path")
                    val mimeType = call.argument<String>("mimeType") ?: "application/pdf"
                    if (path.isNullOrEmpty()) {
                        result.success(false)
                        return@setMethodCallHandler
                    }
                    try {
                        val file = File(path)
                        val uri = FileProvider.getUriForFile(this, "$packageName.fileprovider", file)
                        val intent = Intent(Intent.ACTION_VIEW).apply {
                            setDataAndType(uri, mimeType)
                            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                        }
                        startActivity(intent)
                        result.success(true)
                    } catch (_: Exception) {
                        result.success(false)
                    }
                }

                else -> result.notImplemented()
            }
        }

        // ============================================================
        // 2. CHANNEL PRINTER BLUETOOTH THERMAL (ESC/POS SPP)
        // ============================================================
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, PRINTER_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "requestBluetoothPermission" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                        val needed = mutableListOf<String>()
                        if (ContextCompat.checkSelfPermission(this, Manifest.permission.BLUETOOTH_CONNECT) != PackageManager.PERMISSION_GRANTED) {
                            needed.add(Manifest.permission.BLUETOOTH_CONNECT)
                        }
                        if (ContextCompat.checkSelfPermission(this, Manifest.permission.BLUETOOTH_SCAN) != PackageManager.PERMISSION_GRANTED) {
                            needed.add(Manifest.permission.BLUETOOTH_SCAN)
                        }
                        if (needed.isEmpty()) {
                            result.success(true)
                        } else {
                            pendingPermResult = result
                            ActivityCompat.requestPermissions(this, needed.toTypedArray(), BT_PERMISSION_REQ_CODE)
                        }
                    } else {
                        result.success(true)
                    }
                }

                "openBluetoothSettings" -> {
                    try {
                        val intent = Intent(Settings.ACTION_BLUETOOTH_SETTINGS)
                        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        startActivity(intent)
                        result.success(true)
                    } catch (_: Exception) {
                        result.success(false)
                    }
                }

                "isBluetoothEnabled" -> {
                    val adapter = getBluetoothAdapter()
                    result.success(adapter != null && adapter.isEnabled)
                }

                "getPairedDevices" -> {
                    val adapter = getBluetoothAdapter()
                    if (adapter == null || !adapter.isEnabled) {
                        result.success(emptyList<Map<String, String>>())
                        return@setMethodCallHandler
                    }
                    if (!hasBluetoothConnectPermission()) {
                        result.error("PERMISSION_DENIED", "Izin Bluetooth belum diberikan.", null)
                        return@setMethodCallHandler
                    }
                    try {
                        val list = adapter.bondedDevices.map { dev ->
                            mapOf(
                                "name" to (dev.name ?: "Perangkat Bluetooth"),
                                "address" to dev.address
                            )
                        }.sortedBy { it["name"] }
                        result.success(list)
                    } catch (e: SecurityException) {
                        result.error("SECURITY_ERROR", e.message, null)
                    }
                }

                "getConnectedDevice" -> {
                    val isConn = activeSocket?.isConnected == true
                    if (isConn && connectedAddress != null) {
                        result.success(mapOf("name" to (connectedName ?: "Printer"), "address" to connectedAddress!!))
                    } else {
                        result.success(null)
                    }
                }

                "disconnect" -> {
                    try {
                        activeSocket?.close()
                    } catch (_: Exception) {}
                    activeSocket = null
                    connectedAddress = null
                    connectedName = null
                    result.success(true)
                }

                "connect" -> {
                    val address = call.argument<String>("address")
                    if (address.isNullOrEmpty()) {
                        result.success(mapOf("sukses" to false, "pesan" to "Alamat MAC printer kosong."))
                        return@setMethodCallHandler
                    }
                    if (!hasBluetoothConnectPermission()) {
                        result.success(mapOf("sukses" to false, "pesan" to "Izin Bluetooth belum diaktifkan."))
                        return@setMethodCallHandler
                    }
                    Thread {
                        val resp = connectSocketInternal(address)
                        mainHandler.post { result.success(resp) }
                    }.start()
                }

                "printBytes" -> {
                    val bytes = call.argument<ByteArray>("bytes")
                    val fallbackAddress = call.argument<String>("address")
                    if (bytes == null || bytes.isEmpty()) {
                        result.success(mapOf("sukses" to false, "pesan" to "Data cetak kosong."))
                        return@setMethodCallHandler
                    }
                    if (!hasBluetoothConnectPermission()) {
                        result.success(mapOf("sukses" to false, "pesan" to "Izin Bluetooth belum diaktifkan."))
                        return@setMethodCallHandler
                    }
                    Thread {
                        try {
                            if (activeSocket == null || activeSocket?.isConnected != true) {
                                if (!fallbackAddress.isNullOrEmpty()) {
                                    val connRes = connectSocketInternal(fallbackAddress)
                                    if (connRes["sukses"] != true) {
                                        mainHandler.post { result.success(connRes) }
                                        return@Thread
                                    }
                                } else {
                                    mainHandler.post {
                                        result.success(mapOf("sukses" to false, "pesan" to "Printer Bluetooth belum terhubung. Silakan pilih printer di Pengaturan Printer."))
                                    }
                                    return@Thread
                                }
                            }
                            val os = activeSocket!!.outputStream
                            // Kirim bertahap per 512 byte agar buffer printer thermal 58mm murah tidak overflow
                            var offset = 0
                            val chunkSize = 512
                            while (offset < bytes.size) {
                                val len = minOf(chunkSize, bytes.size - offset)
                                os.write(bytes, offset, len)
                                os.flush()
                                offset += len
                                if (offset < bytes.size) Thread.sleep(25)
                            }
                            mainHandler.post {
                                result.success(mapOf("sukses" to true, "pesan" to "Struk berhasil dicetak ke ${connectedName ?: "Printer Bluetooth"}!"))
                            }
                        } catch (e: Exception) {
                            try { activeSocket?.close() } catch (_: Exception) {}
                            activeSocket = null
                            mainHandler.post {
                                result.success(mapOf("sukses" to false, "pesan" to "Gagal mencetak: ${e.message}. Pastikan printer menyala & kertas tersedia."))
                            }
                        }
                    }.start()
                }

                else -> result.notImplemented()
            }
        }
    }

    private fun connectSocketInternal(address: String): Map<String, Any> {
        val adapter = getBluetoothAdapter()
        if (adapter == null || !adapter.isEnabled) {
            return mapOf("sukses" to false, "pesan" to "Bluetooth HP tidak aktif. Mohon nyalakan Bluetooth terlebih dahulu.")
        }
        try {
            activeSocket?.close()
        } catch (_: Exception) {}
        activeSocket = null

        return try {
            val device = adapter.getRemoteDevice(address)
            try {
                if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S ||
                    ContextCompat.checkSelfPermission(this, Manifest.permission.BLUETOOTH_SCAN) == PackageManager.PERMISSION_GRANTED
                ) {
                    adapter.cancelDiscovery()
                }
            } catch (_: Exception) {}

            var socket: BluetoothSocket? = null
            try {
                socket = device.createRfcommSocketToServiceRecord(SPP_UUID)
                socket.connect()
            } catch (_: IOException) {
                // Fallback metode koneksi untuk printer thermal seri RPP02N / MPT-II / Eppos tertentu
                try { socket?.close() } catch (_: Exception) {}
                val fallbackMethod = device.javaClass.getMethod("createRfcommSocket", Int::class.javaPrimitiveType)
                socket = fallbackMethod.invoke(device, 1) as BluetoothSocket
                socket.connect()
            }

            activeSocket = socket
            connectedAddress = address
            connectedName = device.name ?: "Printer Bluetooth"
            mapOf(
                "sukses" to true,
                "name" to (connectedName ?: "Printer"),
                "address" to address,
                "pesan" to "Terhubung ke ${connectedName ?: address}"
            )
        } catch (e: Exception) {
            activeSocket = null
            connectedAddress = null
            connectedName = null
            mapOf("sukses" to false, "pesan" to "Gagal terhubung ke printer ($address): ${e.message}")
        }
    }

    override fun onDestroy() {
        try {
            activeSocket?.close()
        } catch (_: Exception) {}
        super.onDestroy()
    }
}
