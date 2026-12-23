package com.example.my_app

import android.content.ClipData
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.os.Build
import android.provider.MediaStore
import androidx.core.content.FileProvider
import java.io.File
import java.io.IOException

/// Own subclass so that the provider entry cannot clash with one of a plugin.
class ShareFileProvider : FileProvider()

private const val SHARE_DIR = "share_images"
private const val KEEP_MILLIS = 60L * 60L * 1000L
private const val MAX_NAME_CHARS = 60

/// Sends a PNG picture to another app or puts it into the gallery.
object ImageShare {
    fun share(context: Context, bytes: ByteArray, name: String, text: String?) {
        val dir = File(context.cacheDir, SHARE_DIR)
        if (!dir.isDirectory && !dir.mkdirs()) throw IOException("Cannot create the share folder")
        // Recent files stay: the receiving app may still be reading them.
        val oldest = System.currentTimeMillis() - KEEP_MILLIS
        dir.listFiles()?.forEach { if (it.lastModified() < oldest) it.delete() }

        val file = File(dir, fileName(name))
        file.writeBytes(bytes)
        val uri = FileProvider.getUriForFile(context, "${context.packageName}.share", file)
        val send = Intent(Intent.ACTION_SEND).apply {
            type = "image/png"
            putExtra(Intent.EXTRA_STREAM, uri)
            clipData = ClipData.newRawUri(null, uri)
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            if (!text.isNullOrEmpty()) putExtra(Intent.EXTRA_TEXT, limitShared(text))
        }
        val chooser = Intent.createChooser(send, null).addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        context.startActivity(chooser)
    }

    /// False below Android 10: saving there would need the storage permission.
    fun save(context: Context, bytes: ByteArray, name: String): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) return false
        val resolver = context.contentResolver
        val values = ContentValues().apply {
            put(MediaStore.Images.Media.DISPLAY_NAME, fileName(name))
            put(MediaStore.Images.Media.MIME_TYPE, "image/png")
            put(MediaStore.Images.Media.RELATIVE_PATH, "Pictures/Orario")
            put(MediaStore.Images.Media.IS_PENDING, 1)
        }
        val uri = try {
            resolver.insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, values)
        } catch (e: Exception) {
            null
        } ?: return false
        return try {
            val stream = resolver.openOutputStream(uri) ?: throw IOException("No output stream")
            stream.use { it.write(bytes) }
            val done = ContentValues().apply { put(MediaStore.Images.Media.IS_PENDING, 0) }
            resolver.update(uri, done, null, null)
            true
        } catch (e: Exception) {
            resolver.delete(uri, null, null)
            false
        }
    }

    // The name is cleaned again here: it must never leave the target folder.
    private fun fileName(name: String): String {
        val safe = name.replace(Regex("[^A-Za-z0-9_-]"), "").take(MAX_NAME_CHARS)
        return safe.ifEmpty { "recipe" } + ".png"
    }
}
