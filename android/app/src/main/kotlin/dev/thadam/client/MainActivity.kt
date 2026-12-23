package dev.thadam.client

import android.app.Activity
import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.IOException

class MainActivity : FlutterActivity() {
    private companion object {
        const val BOOKMARK_FILE_REQUEST = 0x5442
        const val MAX_BOOKMARK_FILE_BYTES = 16 * 1024 * 1024
    }

    private var oauthConfig: MethodChannel? = null
    private var bookmarkFiles: MethodChannel? = null
    private var pendingFile: PendingFile? = null

    private data class PendingFile(val result: MethodChannel.Result, val export: ByteArray?)

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        oauthConfig = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "dev.thadam.client/oauth")
            .also { channel ->
                channel.setMethodCallHandler { call, result ->
                    if (call.method == "clientIds") {
                        result.success(mapOf(
                            "ANILIST_CLIENT_ID" to BuildConfig.ANILIST_CLIENT_ID,
                            "MANGABAKA_CLIENT_ID" to BuildConfig.MANGABAKA_CLIENT_ID,
                            "TMDB_API_KEY" to BuildConfig.TMDB_API_KEY,
                            "SIMKL_CLIENT_ID" to BuildConfig.SIMKL_CLIENT_ID,
                            "MAL_CLIENT_ID" to BuildConfig.MAL_CLIENT_ID,
                        ))
                    } else result.notImplemented()
                }
            }
        bookmarkFiles = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger, "dev.thadam.client/bookmark_files"
        ).also { channel ->
            channel.setMethodCallHandler { call, result ->
                if (call.method != "read" && call.method != "write") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                if (pendingFile != null) {
                    result.error("busy", "A bookmark file operation is already open.", null)
                    return@setMethodCallHandler
                }

                val export = call.argument<ByteArray>("bytes")
                val intent = if (call.method == "write") {
                    val isJson = call.argument<Boolean>("json") == true
                    if (export == null || export.size > MAX_BOOKMARK_FILE_BYTES) {
                        result.error("invalid_file", "The bookmark file is too large or unavailable.", null)
                        return@setMethodCallHandler
                    }
                    Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                        type = if (isJson) "application/json" else "text/plain"
                        putExtra(Intent.EXTRA_TITLE, if (isJson) "thadam-bookmarks.json" else "thadam-bookmarks.txt")
                    }
                } else {
                    Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                        type = "*/*"
                        putExtra(Intent.EXTRA_MIME_TYPES, arrayOf("application/json", "text/plain", "application/octet-stream"))
                    }
                }
                intent.addCategory(Intent.CATEGORY_OPENABLE)
                pendingFile = PendingFile(result, export)
                try {
                    @Suppress("DEPRECATION")
                    startActivityForResult(intent, BOOKMARK_FILE_REQUEST)
                } catch (error: Exception) {
                    pendingFile = null
                    result.error("picker_unavailable", "Could not open the device file picker.", null)
                }
            }
        }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        oauthConfig?.setMethodCallHandler(null)
        oauthConfig = null
        bookmarkFiles?.setMethodCallHandler(null)
        bookmarkFiles = null
        pendingFile = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    @Deprecated("Uses the system document picker through FlutterActivity.")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        @Suppress("DEPRECATION")
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != BOOKMARK_FILE_REQUEST) return
        val operation = pendingFile ?: return
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK) {
            pendingFile = null
            operation.result.success(null)
            return
        }
        if (uri == null) {
            pendingFile = null
            operation.result.error("file_unavailable", "The selected bookmark file is unavailable.", null)
            return
        }

        Thread {
            val result = runCatching {
                val bytes = operation.export
                if (bytes != null) {
                    val output = contentResolver.openOutputStream(uri, "wt")
                        ?: throw IOException("Could not open the destination.")
                    output.use { it.write(bytes) }
                    true
                } else {
                    val input = contentResolver.openInputStream(uri)
                        ?: throw IOException("Could not open the bookmark file.")
                    input.use { stream ->
                        val output = ByteArrayOutputStream()
                        val buffer = ByteArray(8192)
                        while (true) {
                            val length = stream.read(buffer)
                            if (length < 0) break
                            if (output.size() + length > MAX_BOOKMARK_FILE_BYTES) {
                                throw IOException("The bookmark file is larger than 16 MB.")
                            }
                            output.write(buffer, 0, length)
                        }
                        output.toByteArray()
                    }
                }
            }
            runOnUiThread {
                if (pendingFile !== operation) return@runOnUiThread
                pendingFile = null
                result.fold(
                    onSuccess = { operation.result.success(it) },
                    onFailure = {
                        operation.result.error("file_io", it.localizedMessage ?: "Could not access the bookmark file.", null)
                    },
                )
            }
        }.start()
    }
}

