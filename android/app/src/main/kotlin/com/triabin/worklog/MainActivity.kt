package com.triabin.worklog

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

/**
 * 通过系统「保存文件」对话框（SAF）把文件写到用户选择的位置，
 * 无需申请存储权限。Dart 侧见 lib/core/utils/file_saver.dart。
 * 同时提供本机版本信息与 APK 安装能力（Dart 侧见 lib/core/utils/app_info.dart）。
 */
class MainActivity : FlutterActivity() {
    private var pendingResult: MethodChannel.Result? = null
    private var pendingBytes: ByteArray? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "saveFile" -> saveFile(call.argument<String>("fileName"),
                        call.argument<String>("mimeType"),
                        call.argument<ByteArray>("bytes"), result)
                    else -> result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, APP_INFO_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getVersion" -> getVersion(result)
                    "installApk" -> installApk(call.argument<String>("path"), result)
                    else -> result.notImplemented()
                }
            }
    }

    private fun getVersion(result: MethodChannel.Result) {
        try {
            val info = packageManager.getPackageInfo(packageName, 0)
            val code = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                info.longVersionCode.toInt()
            } else {
                @Suppress("DEPRECATION")
                info.versionCode
            }
            result.success(mapOf(
                "versionCode" to code,
                "versionName" to (info.versionName ?: ""),
            ))
        } catch (e: Exception) {
            result.error("version_error", e.message, null)
        }
    }

    private fun installApk(path: String?, result: MethodChannel.Result) {
        if (path == null) {
            result.error("bad_args", "缺少安装包路径", null)
            return
        }
        try {
            val file = File(path)
            if (!file.exists()) {
                result.error("not_found", "安装包不存在", null)
                return
            }
            // Android 8.0+ 需要用户允许「安装未知应用」
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
                !packageManager.canRequestPackageInstalls()
            ) {
                startActivity(Intent(
                    Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                    Uri.parse("package:$packageName")
                ))
                result.success(false)
                return
            }
            val uri = FileProvider.getUriForFile(
                this, "$packageName.fileprovider", file)
            val intent = Intent(Intent.ACTION_VIEW).apply {
                setDataAndType(uri, "application/vnd.android.package-archive")
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            startActivity(intent)
            result.success(true)
        } catch (e: Exception) {
            result.error("install_error", e.message, null)
        }
    }

    private fun saveFile(
        fileName: String?,
        mimeType: String?,
        bytes: ByteArray?,
        result: MethodChannel.Result,
    ) {
        if (pendingResult != null) {
            result.error("busy", "已有一个保存任务正在进行", null)
            return
        }
        if (bytes == null) {
            result.error("bad_args", "缺少文件内容", null)
            return
        }
        pendingResult = result
        pendingBytes = bytes
        val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = mimeType ?: "application/octet-stream"
            putExtra(Intent.EXTRA_TITLE, fileName ?: "export")
        }
        startActivityForResult(intent, REQUEST_SAVE_FILE)
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != REQUEST_SAVE_FILE) return
        val result = pendingResult ?: return
        pendingResult = null
        val bytes = pendingBytes ?: ByteArray(0)
        pendingBytes = null

        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            result.success(null) // 用户取消
            return
        }
        try {
            contentResolver.openOutputStream(uri)?.use { it.write(bytes) }
            // 返回用户可见的保存位置，方便提示
            result.success(uri.lastPathSegment ?: uri.toString())
        } catch (e: Exception) {
            result.error("io_error", e.message, null)
        }
    }

    companion object {
        private const val CHANNEL = "worklog/file_saver"
        private const val APP_INFO_CHANNEL = "worklog/app_info"
        private const val REQUEST_SAVE_FILE = 9001
    }
}
