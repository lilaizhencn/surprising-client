package com.surprising.surprising_client

import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import android.Manifest
import android.content.pm.PackageManager
import android.os.Build
import androidx.core.app.ActivityCompat

class MainActivity : FlutterFragmentActivity() {
    private var permissionResult: MethodChannel.Result? = null
    private val permissionRequestCode = 7241

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "surprising/kyc-permissions")
            .setMethodCallHandler { call, result ->
                if (call.method != "requestCameraAndMicrophone") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                if (permissionResult != null) {
                    result.error("PERMISSION_REQUEST_PENDING", "A permission request is already in progress", null)
                    return@setMethodCallHandler
                }
                val permissions = arrayOf(Manifest.permission.CAMERA, Manifest.permission.RECORD_AUDIO)
                if (permissions.all { ActivityCompat.checkSelfPermission(this, it) == PackageManager.PERMISSION_GRANTED }) {
                    result.success(true)
                } else {
                    permissionResult = result
                    ActivityCompat.requestPermissions(this, permissions, permissionRequestCode)
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "surprising/device-info")
            .setMethodCallHandler { call, result ->
                if (call.method != "getDeviceName") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                result.success(resolveAndroidDeviceName())
            }
    }

    private fun resolveAndroidDeviceName(): String {
        val rawManufacturer = (Build.MANUFACTURER ?: "").trim()
        val rawModel = (Build.MODEL ?: "").trim()
        val brand = when {
            rawManufacturer.isEmpty() -> ""
            rawManufacturer.equals("huawei", ignoreCase = true) -> "HUAWEI"
            rawManufacturer.equals("oppo", ignoreCase = true) -> "OPPO"
            rawManufacturer.equals("vivo", ignoreCase = true) -> "vivo"
            rawManufacturer.equals("oneplus", ignoreCase = true) -> "OnePlus"
            else -> rawManufacturer.replaceFirstChar { it.uppercase() }
        }
        val combinedModel = when {
            rawModel.isEmpty() && brand.isEmpty() -> "Android"
            rawModel.isEmpty() -> brand
            brand.isEmpty() -> rawModel
            rawModel.startsWith(brand, ignoreCase = true) -> rawModel
            else -> "$brand $rawModel"
        }
        val isTablet = resources.configuration.smallestScreenWidthDp >= 600
        val typedModel =
            if (isTablet && !combinedModel.contains("Pad", ignoreCase = true) && !combinedModel.contains("Tab", ignoreCase = true)) {
                "$combinedModel Tablet"
            } else {
                combinedModel
            }
        val release = (Build.VERSION.RELEASE ?: "").trim()
        return if (release.isNotEmpty()) "$typedModel · Android $release" else typedModel
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != permissionRequestCode) return
        val granted = grantResults.isNotEmpty() && grantResults.all { it == PackageManager.PERMISSION_GRANTED }
        permissionResult?.success(granted)
        permissionResult = null
    }
}
