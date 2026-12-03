package com.vitaliygushenko.geopolitica

import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {

    private val channelName = "geopolitica/updater"
    private val prefsName = "geopolitica_updates"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "getVersion" -> result.success(versionInfo())
                        "getCacheDir" -> result.success(cacheDir.absolutePath)
                        "getFilesDir" -> result.success(filesDir.absolutePath)
                        "getLastUpdateCheck" -> result.success(
                            getSharedPreferences(prefsName, MODE_PRIVATE)
                                .getLong("last_update_check", 0L),
                        )
                        "setLastUpdateCheck" -> {
                            val millis = (call.argument<Any>("millis") as? Number)?.toLong()
                                ?: System.currentTimeMillis()
                            getSharedPreferences(prefsName, MODE_PRIVATE)
                                .edit()
                                .putLong("last_update_check", millis)
                                .apply()
                            result.success(true)
                        }
                        "canInstall" -> result.success(canRequestPackageInstalls())
                        "openInstallPermission" -> {
                            openInstallPermission()
                            result.success(true)
                        }
                        "installApk" -> {
                            val path = call.argument<String>("path")
                            if (path.isNullOrBlank()) {
                                result.error("bad_path", "Путь к APK пуст", null)
                            } else {
                                installApk(File(path))
                                result.success(true)
                            }
                        }
                        "openUrl" -> {
                            val url = call.argument<String>("url")
                            if (url.isNullOrBlank()) {
                                result.error("bad_url", "URL пуст", null)
                            } else {
                                startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(url)))
                                result.success(true)
                            }
                        }
                        else -> result.notImplemented()
                    }
                } catch (error: Exception) {
                    result.error("updater_error", error.message, null)
                }
            }
    }

    private fun versionInfo(): Map<String, Any> {
        val info = packageManager.getPackageInfo(packageName, 0)
        val code = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            info.longVersionCode
        } else {
            @Suppress("DEPRECATION")
            info.versionCode.toLong()
        }
        return mapOf(
            "versionName" to (info.versionName ?: "0"),
            "versionCode" to code,
        )
    }

    private fun canRequestPackageInstalls(): Boolean {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            packageManager.canRequestPackageInstalls()
        } else {
            true
        }
    }

    private fun openInstallPermission() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            startActivity(
                Intent(
                    Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                    Uri.parse("package:$packageName"),
                ),
            )
        }
    }

    private fun installApk(file: File) {
        require(file.isFile && file.length() > 10_000) {
            "APK не найден или слишком мал"
        }

        val root = File(cacheDir, "updates").canonicalFile
        val apk = file.canonicalFile
        require(apk.path.startsWith(root.path + File.separator)) {
            "APK находится вне папки обновлений"
        }

        val uri = Uri.parse("content://$packageName.updates/${Uri.encode(apk.name)}")
        val intent = Intent(Intent.ACTION_VIEW)
            .setDataAndType(uri, "application/vnd.android.package-archive")
            .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        startActivity(intent)
    }
}
