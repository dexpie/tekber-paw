package com.example.pawmap

import android.content.ClipData
import android.content.Intent
import android.content.pm.PackageInfo
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.security.MessageDigest

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "app.pawmap.mobile/story")
            .setMethodCallHandler { call, result ->
                if (call.method != "share") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val png = call.arguments as? ByteArray
                if (png == null || png.isEmpty() || png.size > 12 * 1024 * 1024) {
                    result.error("invalid_story", "Invalid story image", null)
                    return@setMethodCallHandler
                }
                try {
                    val directory = File(cacheDir, "pawmap-stories")
                    directory.mkdirs()
                    val expiry = System.currentTimeMillis() - 24 * 60 * 60 * 1000L
                    directory.listFiles()?.filter {
                        it.isFile && it.name.startsWith("PawMap-Jejak-") && it.lastModified() < expiry
                    }?.forEach { it.delete() }
                    val image = File.createTempFile("PawMap-Jejak-", ".png", directory)
                    image.writeBytes(png)
                    val uri = FileProvider.getUriForFile(this, "$packageName.updates", image)
                    val intent = Intent(Intent.ACTION_SEND).apply {
                        type = "image/png"
                        putExtra(Intent.EXTRA_STREAM, uri)
                        clipData = ClipData.newRawUri("Kartu Jejak Kucing", uri)
                        addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                    }
                    startActivity(Intent.createChooser(intent, "Bagikan kartu PawMap"))
                    result.success(null)
                } catch (_: Exception) {
                    result.error("share_unavailable", "Cannot share story image", null)
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "app.pawmap.mobile/updates")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "appInfo" -> {
                        val info = packageManager.getPackageInfo(packageName, 0)
                        result.success(mapOf("versionCode" to versionCode(info), "version" to info.versionName))
                    }
                    "install" -> {
                        val path = call.argument<String>("path")
                        val checksum = call.argument<String>("sha256")
                        val expectedCode = call.argument<Number>("versionCode")?.toLong()
                        if (path == null || checksum == null || expectedCode == null) {
                            result.error("invalid_update", "Missing update metadata", null)
                        } else {
                            Thread {
                                try {
                                    val file = validateUpdate(path, checksum, expectedCode)
                                    runOnUiThread {
                                        try {
                                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
                                                !packageManager.canRequestPackageInstalls()) {
                                                startActivity(Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                                                    Uri.parse("package:$packageName")))
                                                result.success("permissionRequired")
                                            } else {
                                                val uri = FileProvider.getUriForFile(this,
                                                    "$packageName.updates", file)
                                                startActivity(Intent(Intent.ACTION_VIEW).apply {
                                                    setDataAndType(uri, "application/vnd.android.package-archive")
                                                    addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                                                })
                                                result.success("installerOpened")
                                            }
                                        } catch (_: Exception) {
                                            result.error("installer_unavailable", "Cannot open Android installer", null)
                                        }
                                    }
                                } catch (_: Exception) {
                                    runOnUiThread { result.error("invalid_update", "Update verification failed", null) }
                                }
                            }.start()
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    @Suppress("DEPRECATION")
    private fun signingFlags(): Int = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P)
        PackageManager.GET_SIGNING_CERTIFICATES else PackageManager.GET_SIGNATURES

    @Suppress("DEPRECATION")
    private fun signers(info: PackageInfo): Set<String> {
        val signatures = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P)
            info.signingInfo?.apkContentsSigners else info.signatures
        return signatures?.map { signature ->
            MessageDigest.getInstance("SHA-256").digest(signature.toByteArray())
                .joinToString("") { "%02x".format(it.toInt() and 0xff) }
        }?.toSet() ?: emptySet()
    }

    @Suppress("DEPRECATION")
    private fun versionCode(info: PackageInfo): Long =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) info.longVersionCode else info.versionCode.toLong()

    private fun validateUpdate(path: String, checksum: String, expectedCode: Long): File {
        val file = File(path).canonicalFile
        val allowed = File(cacheDir, "pawmap-updates/update.apk").canonicalFile
        require(file == allowed && file.isFile && file.length() in 1..(250L * 1024 * 1024))
        require(checksum.matches(Regex("[a-f0-9]{64}")))
        val digest = MessageDigest.getInstance("SHA-256")
        file.inputStream().use { input ->
            val buffer = ByteArray(64 * 1024)
            while (true) {
                val count = input.read(buffer)
                if (count < 0) break
                digest.update(buffer, 0, count)
            }
        }
        require(digest.digest().joinToString("") { "%02x".format(it.toInt() and 0xff) } == checksum)
        val current = packageManager.getPackageInfo(packageName, signingFlags())
        val update = packageManager.getPackageArchiveInfo(file.path, signingFlags())
            ?: throw IllegalArgumentException("Invalid APK")
        require(update.packageName == packageName)
        require(versionCode(update) == expectedCode && expectedCode > versionCode(current))
        val currentSigners = signers(current)
        require(currentSigners.isNotEmpty() && currentSigners == signers(update))
        return file
    }
}
