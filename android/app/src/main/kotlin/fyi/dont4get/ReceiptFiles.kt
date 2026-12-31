package fyi.dont4get

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.provider.OpenableColumns
import androidx.core.content.FileProvider
import java.io.File
import java.util.UUID

/** Copies payment receipts into private storage and opens them with other apps. */
object ReceiptFiles {
    private val extensions = mapOf(
        "application/pdf" to "pdf",
        "image/jpeg" to "jpg",
        "image/png" to "png",
    )

    fun pickIntent(): Intent = Intent(Intent.ACTION_OPEN_DOCUMENT)
        .addCategory(Intent.CATEGORY_OPENABLE)
        .setType("*/*")
        .putExtra(Intent.EXTRA_MIME_TYPES, extensions.keys.toTypedArray())

    fun import(context: Context, uri: Uri): Map<String, String> {
        val extension = extensions[context.contentResolver.getType(uri)]
            ?: throw IllegalArgumentException("unsupported type")
        val file = File(directory(context), "${UUID.randomUUID()}.$extension")
        try {
            context.contentResolver.openInputStream(uri).use { input ->
                requireNotNull(input)
                file.outputStream().use { input.copyTo(it) }
            }
        } catch (e: Exception) {
            file.delete()
            throw e
        }
        return mapOf(
            "file" to file.name,
            "name" to (displayName(context, uri) ?: "Comprobante.$extension"),
        )
    }

    fun open(activity: Activity, name: String): Boolean {
        val file = resolve(activity, name)
        if (!file.exists()) {
            return false
        }
        val uri = FileProvider.getUriForFile(activity, "${activity.packageName}.receipts", file)
        val mime = extensions.entries.first { it.value == file.extension }.key
        val intent = Intent(Intent.ACTION_VIEW)
            .setDataAndType(uri, mime)
            .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        return try {
            activity.startActivity(intent)
            true
        } catch (e: ActivityNotFoundException) {
            false
        }
    }

    fun delete(context: Context, name: String) {
        resolve(context, name).delete()
    }

    private fun directory(context: Context): File =
        File(context.filesDir, "receipts").apply { mkdirs() }

    private fun resolve(context: Context, name: String): File =
        File(directory(context), File(name).name)

    private fun displayName(context: Context, uri: Uri): String? =
        context.contentResolver
            .query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)
            ?.use { if (it.moveToFirst()) it.getString(0) else null }
}
