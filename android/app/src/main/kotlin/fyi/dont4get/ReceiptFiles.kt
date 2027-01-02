package fyi.dont4get

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.ImageDecoder
import android.graphics.pdf.PdfRenderer
import android.net.Uri
import android.os.ParcelFileDescriptor
import android.provider.MediaStore
import android.provider.OpenableColumns
import android.util.Log
import android.webkit.CookieManager
import androidx.core.content.FileProvider
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.OutputStream
import java.net.HttpURLConnection
import java.net.URL
import java.util.UUID
import kotlin.math.max
import kotlin.math.roundToInt

/** Copies payment receipts into private storage and opens them with other apps. */
object ReceiptFiles {
    private const val MAX_IMAGE_SIDE = 1600
    private const val IMAGE_QUALITY = 80
    private const val PAGE_QUALITY = 90
    private const val MAX_REDIRECTS = 5
    private const val TIMEOUT_MS = 20_000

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
        val file = keep(context, extension) { output ->
            context.contentResolver.openInputStream(uri).use { requireNotNull(it).copyTo(output) }
        }
        return mapOf(
            "file" to file.name,
            "name" to (displayName(context, uri) ?: "Comprobante.$extension"),
        )
    }

    /** Keeps a file downloaded from a site, with a copy in the phone's Downloads. */
    fun save(context: Context, bytes: ByteArray, title: String): Map<String, String> {
        val extension = extensionOf(bytes) ?: throw IllegalArgumentException("unsupported type")
        val file = keep(context, extension) { it.write(bytes) }
        val name = "$title.$extension"
        runCatching { copyToDownloads(context, bytes, name, extension) }
            .onFailure { Log.w("D4G", "could not copy to downloads", it) }
        return mapOf("file" to file.name, "name" to name)
    }

    fun download(context: Context, url: String, agent: String?, page: String?, title: String) =
        save(context, fetch(url, agent, page), title)

    /** Sites mislabel their files, so the content decides. */
    fun extensionOf(bytes: ByteArray): String? {
        val start = String(bytes, 0, minOf(bytes.size, 1024), Charsets.ISO_8859_1)
        return when {
            "%PDF-" in start -> "pdf"
            start.startsWith("\u00FF\u00D8\u00FF") -> "jpg"
            start.startsWith("\u0089PNG") -> "png"
            else -> null
        }
    }

    // Redirects are followed by hand so each site only gets its own session.
    private fun fetch(first: String, agent: String?, page: String?): ByteArray {
        var url = URL(first)
        repeat(MAX_REDIRECTS) {
            require(url.protocol == "https") { "insecure download" }
            val connection = url.openConnection() as HttpURLConnection
            try {
                connection.instanceFollowRedirects = false
                connection.connectTimeout = TIMEOUT_MS
                connection.readTimeout = TIMEOUT_MS
                agent?.let { connection.setRequestProperty("User-Agent", it) }
                // Other sites must not learn the address of the page.
                if (page != null && Uri.parse(page).host == url.host) {
                    connection.setRequestProperty("Referer", page)
                }
                CookieManager.getInstance().getCookie("$url")
                    ?.let { connection.setRequestProperty("Cookie", it) }
                val code = connection.responseCode
                if (code in 300..399) {
                    url = URL(url, connection.getHeaderField("Location"))
                    return@repeat
                }
                check(code == HttpURLConnection.HTTP_OK) { "status $code" }
                return connection.inputStream.use { it.readBytes() }
            } finally {
                connection.disconnect()
            }
        }
        error("too many redirects")
    }

    private fun copyToDownloads(
        context: Context,
        bytes: ByteArray,
        name: String,
        extension: String,
    ) {
        val values = ContentValues().apply {
            put(MediaStore.Downloads.DISPLAY_NAME, name)
            put(MediaStore.Downloads.MIME_TYPE, extensions.entries.first { it.value == extension }.key)
        }
        val resolver = context.contentResolver
        val uri = resolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values)
        resolver.openOutputStream(requireNotNull(uri)).use { requireNotNull(it).write(bytes) }
    }

    private fun keep(
        context: Context,
        extension: String,
        write: (OutputStream) -> Unit,
    ): File {
        val file = File(directory(context), "${UUID.randomUUID()}.$extension")
        try {
            file.outputStream().use(write)
            return if (extension == "pdf") file else compress(file)
        } catch (e: Exception) {
            file.delete()
            throw e
        }
    }

    /** Replaces the photo with a lighter JPEG, unless that would not save space. */
    fun compress(original: File): File {
        val decoded = ImageDecoder.decodeBitmap(ImageDecoder.createSource(original)) { decoder, info, _ ->
            decoder.allocator = ImageDecoder.ALLOCATOR_SOFTWARE
            val scale = MAX_IMAGE_SIDE.toFloat() / max(info.size.width, info.size.height)
            if (scale < 1) {
                decoder.setTargetSize(
                    (info.size.width * scale).roundToInt().coerceAtLeast(1),
                    (info.size.height * scale).roundToInt().coerceAtLeast(1),
                )
            }
        }
        val light = File(original.parentFile, "${UUID.randomUUID()}.jpg")
        light.outputStream().use {
            onWhite(decoded).compress(Bitmap.CompressFormat.JPEG, IMAGE_QUALITY, it)
        }
        return if (light.length() < original.length()) {
            original.delete()
            light
        } else {
            light.delete()
            original
        }
    }

    /** Location and page count; images have a single page. */
    fun describe(context: Context, name: String): Map<String, Any> {
        val file = resolve(context, name)
        require(file.exists()) { "missing receipt" }
        val isPdf = file.extension == "pdf"
        val pages = if (isPdf) withPdf(file) { it.pageCount } else 1
        return mapOf("path" to file.path, "isPdf" to isPdf, "pages" to pages)
    }

    fun renderPage(context: Context, name: String, index: Int, width: Int): ByteArray =
        withPdf(resolve(context, name)) { pdf ->
            pdf.openPage(index).use { page ->
                val height = (width.toFloat() * page.height / page.width).roundToInt()
                val bitmap = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
                bitmap.eraseColor(Color.WHITE)
                page.render(bitmap, null, null, PdfRenderer.Page.RENDER_MODE_FOR_DISPLAY)
                ByteArrayOutputStream().also {
                    bitmap.compress(Bitmap.CompressFormat.JPEG, PAGE_QUALITY, it)
                }.toByteArray()
            }
        }

    // The system renderer does not allow concurrent use.
    @Synchronized
    private fun <T> withPdf(file: File, block: (PdfRenderer) -> T): T =
        ParcelFileDescriptor.open(file, ParcelFileDescriptor.MODE_READ_ONLY).use { descriptor ->
            PdfRenderer(descriptor).use(block)
        }

    // JPEG has no transparency and would show it as black.
    private fun onWhite(bitmap: Bitmap): Bitmap {
        if (!bitmap.hasAlpha()) {
            return bitmap
        }
        val flat = Bitmap.createBitmap(bitmap.width, bitmap.height, Bitmap.Config.ARGB_8888)
        flat.eraseColor(Color.WHITE)
        Canvas(flat).drawBitmap(bitmap, 0f, 0f, null)
        return flat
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
