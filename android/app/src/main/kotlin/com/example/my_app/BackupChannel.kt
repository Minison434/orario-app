package com.example.my_app

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import android.provider.DocumentsContract
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.IOException
import java.nio.ByteBuffer
import java.nio.charset.CodingErrorAction
import kotlin.concurrent.thread

private const val SAVE_REQUEST_CODE = 7311
private const val OPEN_REQUEST_CODE = 7312

/// The same limit as `maxBackupLength` on the Dart side.
private const val MAX_BACKUP_BYTES = 10 * 1024 * 1024

/// The backup as a file, through the system document picker (no permission needed).
/// Channel `orario/backup`: save{name, text} -> true / false / null (cancelled),
/// open -> the text / null (cancelled). Every call gets exactly one reply.
class BackupChannel(private val activity: Activity, messenger: BinaryMessenger) {
    /// The call whose picker is open, with the request code of that picker.
    private class Pending(val requestCode: Int, val result: MethodChannel.Result, val text: String?)

    private var pending: Pending? = null

    /// A copy of the text being saved: it outlives the activity if that is killed
    /// while the picker is open.
    private val pendingFile = File(activity.cacheDir, "pending_backup.json")

    init {
        MethodChannel(messenger, "orario/backup").setMethodCallHandler { call, result -> onCall(call, result) }
    }

    private fun onCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "save" -> {
                val name = call.argument<String>("name")
                val text = call.argument<String>("text")
                if (name.isNullOrBlank() || text == null) {
                    result.error("bad_args", "No name or text", null)
                    return
                }
                val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                    addCategory(Intent.CATEGORY_OPENABLE)
                    type = "application/json"
                    putExtra(Intent.EXTRA_TITLE, name)
                }
                pick(intent, Pending(SAVE_REQUEST_CODE, result, text))
            }
            "open" -> {
                val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                    addCategory(Intent.CATEGORY_OPENABLE)
                    type = "*/*"
                }
                pick(intent, Pending(OPEN_REQUEST_CODE, result, null))
            }
            else -> result.notImplemented()
        }
    }

    private fun pick(intent: Intent, request: Pending) {
        if (pending != null) {
            request.result.error("busy", "A file picker is already open", null)
            return
        }
        pending = request
        if (request.requestCode == SAVE_REQUEST_CODE) keepCopy(request.text!!)
        try {
            activity.startActivityForResult(intent, request.requestCode)
        } catch (e: ActivityNotFoundException) {
            pending = null
            if (request.requestCode == SAVE_REQUEST_CODE) pendingFile.delete()
            request.result.error("no_picker", e.message, null)
        } catch (e: Exception) {
            pending = null
            if (request.requestCode == SAVE_REQUEST_CODE) pendingFile.delete()
            request.result.error("picker_failed", e.message, null)
        }
    }

    private fun keepCopy(text: String) {
        try {
            pendingFile.writeText(text, Charsets.UTF_8)
        } catch (e: Throwable) {
            // Saving goes on without it; a partial or older copy must not stay.
            pendingFile.delete()
        }
    }

    /// False when the request code is not ours.
    fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        if (requestCode != SAVE_REQUEST_CODE && requestCode != OPEN_REQUEST_CODE) return false
        val request = pending
        // Nobody waits (the activity was recreated): there is nothing to answer,
        // but a save still has to be finished.
        if (request == null && requestCode == SAVE_REQUEST_CODE) {
            finishOrphanedSave(if (resultCode == Activity.RESULT_OK) data?.data else null)
        }
        if (request == null || request.requestCode != requestCode) return true
        pending = null
        if (requestCode == SAVE_REQUEST_CODE) pendingFile.delete()
        if (resultCode != Activity.RESULT_OK) {
            request.result.success(null)
            return true
        }
        val uri = data?.data
        if (requestCode == SAVE_REQUEST_CODE) {
            save(uri, request.text!!, request.result)
        } else {
            open(uri, request.result)
        }
        return true
    }

    private fun save(uri: Uri?, text: String, result: MethodChannel.Result) {
        val resolver = activity.applicationContext.contentResolver
        thread {
            var opened = false
            val written = try {
                val stream = resolver.openOutputStream(uri!!, "wt") ?: throw IOException("No output stream")
                opened = true
                stream.use { it.write(text.toByteArray(Charsets.UTF_8)) }
                true
            } catch (e: Throwable) {
                // A half-written copy must not look like a good one. A file that never opened
                // is left alone: it may be an older good copy picked to be replaced.
                try {
                    if (opened && uri != null) DocumentsContract.deleteDocument(resolver, uri)
                } catch (ignored: Exception) {
                }
                false
            }
            activity.runOnUiThread { result.success(written) }
        }
    }

    /// The picker was answered after the activity had been killed. Writes the kept copy to
    /// [uri]; without a copy removes the new empty file. A null [uri] means cancelled.
    private fun finishOrphanedSave(uri: Uri?) {
        if (uri == null) {
            pendingFile.delete()
            return
        }
        val resolver = activity.applicationContext.contentResolver
        // Taken away at once, so that a new save cannot touch it while it is being copied.
        val copy = File(pendingFile.path + ".orphan")
        val kept = pendingFile.renameTo(copy)
        thread {
            var opened = false
            try {
                if (kept) {
                    copy.inputStream().use { input ->
                        val stream = resolver.openOutputStream(uri, "wt") ?: throw IOException("No output stream")
                        opened = true
                        stream.use { input.copyTo(it) }
                    }
                } else {
                    // Only an empty file: it may be an older good copy picked to be replaced.
                    val empty = resolver.openInputStream(uri)?.use { it.read() == -1 } ?: false
                    if (empty) DocumentsContract.deleteDocument(resolver, uri)
                }
            } catch (e: Throwable) {
                try {
                    if (opened) DocumentsContract.deleteDocument(resolver, uri)
                } catch (ignored: Exception) {
                }
            }
            copy.delete()
        }
    }

    private fun open(uri: Uri?, result: MethodChannel.Result) {
        val resolver = activity.applicationContext.contentResolver
        thread {
            var text: String? = null
            var code = "read_failed"
            try {
                val stream = resolver.openInputStream(uri!!) ?: throw IOException("No input stream")
                // One byte over the limit is enough to know: a huge file is never read whole.
                val bytes = stream.use { input ->
                    val out = ByteArrayOutputStream()
                    val buffer = ByteArray(64 * 1024)
                    while (out.size() <= MAX_BACKUP_BYTES) {
                        val count = input.read(buffer, 0, minOf(buffer.size, MAX_BACKUP_BYTES + 1 - out.size()))
                        if (count < 0) break
                        out.write(buffer, 0, count)
                    }
                    out.toByteArray()
                }
                if (bytes.size > MAX_BACKUP_BYTES) {
                    code = "too_large"
                } else {
                    text = Charsets.UTF_8.newDecoder()
                        .onMalformedInput(CodingErrorAction.REPORT)
                        .onUnmappableCharacter(CodingErrorAction.REPORT)
                        .decode(ByteBuffer.wrap(bytes))
                        .toString()
                        .removePrefix("\uFEFF")
                }
            } catch (e: Throwable) {
                text = null
            }
            val read = text
            val error = code
            activity.runOnUiThread {
                if (read != null) result.success(read) else result.error(error, null, null)
            }
        }
    }
}
