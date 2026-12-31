package com.hitthedecksports.manager.printing

import android.Manifest
import android.annotation.SuppressLint
import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothDevice
import android.bluetooth.BluetoothManager
import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

/**
 * Flutter-facing adapter for the built-in CPLM10 service. It only uses paired
 * devices, never discovers or pairs a device automatically, and serializes jobs.
 */
class Cplm10Channel(
    private val activity: FlutterActivity,
    messenger: io.flutter.plugin.common.BinaryMessenger,
) : MethodChannel.MethodCallHandler {
    companion object {
        const val PERMISSION_REQUEST = 7431
        private const val CHANNEL = "com.hitthedecksports.manager/cplm10"
    }

    private val channel = MethodChannel(messenger, CHANNEL)
    private val worker = Executors.newSingleThreadExecutor()
    private val preferences = activity.applicationContext.getSharedPreferences(
        "cplm10_printer", Context.MODE_PRIVATE,
    )
    private val transport = Cplm10BluetoothTransport(activity.applicationContext)
    private var pendingPermission: Pair<MethodCall, MethodChannel.Result>? = null
    private var busy = false
    private var disposed = false

    init {
        channel.setMethodCallHandler(this)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        if (disposed || busy || pendingPermission != null) {
            result.error("busy", "A printer request is already in progress.", null)
            return
        }
        // Selection is device-local and does not require a Bluetooth permission prompt.
        when (call.method) {
            "getSavedPrinter" -> {
                val address = preferences.getString("address", null)
                val name = preferences.getString("name", null)
                result.success(if (address != null && name != null) {
                    mapOf("address" to address, "name" to name)
                } else null)
                return
            }
            "savePrinter" -> {
                val address = call.argument<String>("address")
                val name = call.argument<String>("name")
                if (address == null || !BluetoothAdapter.checkBluetoothAddress(address) ||
                    name.isNullOrBlank()
                ) {
                    result.error("invalid_printer", "Select a valid paired printer.", null)
                    return
                }
                preferences.edit().putString("address", address).putString("name", name).apply()
                result.success(null)
                return
            }
            "clearSavedPrinter" -> {
                preferences.edit().clear().apply()
                result.success(null)
                return
            }
            "listPairedPrinters", "printLabel" -> Unit
            else -> {
                result.notImplemented()
                return
            }
        }
        if (Build.VERSION.SDK_INT >= 31 &&
            activity.checkSelfPermission(Manifest.permission.BLUETOOTH_CONNECT) !=
            PackageManager.PERMISSION_GRANTED
        ) {
            pendingPermission = call to result
            activity.requestPermissions(
                arrayOf(Manifest.permission.BLUETOOTH_CONNECT), PERMISSION_REQUEST,
            )
            return
        }
        execute(call, result)
    }

    fun onPermissionResult(requestCode: Int, grantResults: IntArray): Boolean {
        if (requestCode != PERMISSION_REQUEST) return false
        val pending = pendingPermission ?: return true
        pendingPermission = null
        if (grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED) {
            execute(pending.first, pending.second)
        } else {
            pending.second.error(
                "permission_denied", "Allow Nearby devices access to use the CPLM10.", null,
            )
        }
        return true
    }

    @SuppressLint("MissingPermission")
    private fun compatible(device: BluetoothDevice): Boolean {
        val name = device.name ?: return false
        return name.startsWith("Label Printer", ignoreCase = true) ||
            name.contains("CPLM10", ignoreCase = true)
    }

    private class PrinterUnavailable(val code: String, message: String) : Exception(message)

    @SuppressLint("MissingPermission")
    private fun execute(call: MethodCall, result: MethodChannel.Result) {
        val address = call.argument<String>("address")
        val pixels = call.argument<ByteArray>("pixels")
        if (call.method == "printLabel" && (
                address == null || !BluetoothAdapter.checkBluetoothAddress(address) ||
                    pixels == null || pixels.size != 240 * 96 ||
                    pixels.any { it != 0.toByte() && it != 1.toByte() }
                )
        ) {
            result.error("invalid_label", "Select a printer and provide a 240 x 96 monochrome label.", null)
            return
        }

        busy = true
        worker.execute {
            try {
                val manager = activity.applicationContext
                    .getSystemService(Context.BLUETOOTH_SERVICE) as? BluetoothManager
                val adapter = manager?.adapter
                    ?: throw PrinterUnavailable("bluetooth_unavailable", "Bluetooth is not available.")
                if (!adapter.isEnabled) {
                    throw PrinterUnavailable("bluetooth_disabled", "Turn on Bluetooth to use the CPLM10.")
                }
                val devices = adapter.bondedDevices.filter(::compatible)
                if (call.method == "listPairedPrinters") {
                    val values = devices.sortedBy { it.address }.map {
                        mapOf("name" to (it.name ?: "CPLM10"), "address" to it.address)
                    }
                    finish { result.success(values) }
                } else {
                    val selected = devices.firstOrNull { it.address == address }
                        ?: throw PrinterUnavailable(
                            "printer_not_paired", "Pair and select the CPLM10 in Android Bluetooth settings.",
                        )
                    transport.print(selected, requireNotNull(pixels))
                    // This is an acknowledged printer response, not a mechanical print sensor.
                    finish { result.success(null) }
                }
            } catch (failure: Cplm10BluetoothTransport.PrintFailure) {
                finish {
                    result.error(
                        if (failure.labelMayHavePrinted) "print_unconfirmed" else "print_not_sent",
                        failure.message,
                        mapOf("labelMayHavePrinted" to failure.labelMayHavePrinted),
                    )
                }
            } catch (failure: PrinterUnavailable) {
                finish { result.error(failure.code, failure.message, null) }
            } catch (failure: SecurityException) {
                finish { result.error("permission_denied", "Bluetooth permission is required.", null) }
            } catch (failure: Exception) {
                finish { result.error("printer_error", failure.message ?: "Printer request failed.", null) }
            }
        }
    }

    private fun finish(reply: () -> Unit) {
        activity.runOnUiThread {
            busy = false
            if (!disposed) reply()
        }
    }

    fun dispose() {
        disposed = true
        channel.setMethodCallHandler(null)
        pendingPermission?.second?.error("printer_closed", "Printer service was closed.", null)
        pendingPermission = null
        worker.execute { transport.close() }
        worker.shutdown()
    }
}
