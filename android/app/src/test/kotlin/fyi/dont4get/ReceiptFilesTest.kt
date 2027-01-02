package fyi.dont4get

import android.app.Application
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertThrows
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode
import java.io.File
import java.util.Random

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34], application = Application::class)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
class ReceiptFilesTest {
    private fun png(width: Int, height: Int, noisy: Boolean): File {
        val random = Random(1)
        val pixels = IntArray(width * height) { if (noisy) random.nextInt() or (0xFF shl 24) else -1 }
        val bitmap = Bitmap.createBitmap(pixels, width, height, Bitmap.Config.ARGB_8888)
        val file = File(RuntimeEnvironment.getApplication().cacheDir, "$width-$noisy.png")
        file.outputStream().use { bitmap.compress(Bitmap.CompressFormat.PNG, 100, it) }
        return file
    }

    @Test
    fun largePhotosBecomeLighter() {
        val original = png(2000, 1000, noisy = true)
        val size = original.length()
        val light = ReceiptFiles.compress(original)
        assertEquals("jpg", light.extension)
        assertTrue(light.length() < size)
        assertFalse(original.exists())
        val decoded = BitmapFactory.decodeFile(light.path)
        assertEquals(1600, decoded.width)
        assertEquals(800, decoded.height)
    }

    @Test
    fun savesADownloadByItsContent() {
        val context = RuntimeEnvironment.getApplication()
        val pdf = "%PDF-1.4 test".toByteArray()
        val saved = ReceiptFiles.save(context, pdf, "Comprobante Luz")
        assertEquals("Comprobante Luz.pdf", saved["name"])
        val file = File(context.filesDir, "receipts/${saved["file"]}")
        assertEquals("%PDF-1.4 test", file.readText())

        assertEquals("png", ReceiptFiles.extensionOf(png(20, 20, noisy = false).readBytes()))
        val page = "<html>Sesion expirada</html>".toByteArray()
        assertThrows(IllegalArgumentException::class.java) {
            ReceiptFiles.save(context, page, "Comprobante Luz")
        }
    }

    @Test
    fun keepsTheOriginalWhenItIsAlreadySmaller() {
        val original = png(20, 20, noisy = false)
        assertEquals(original, ReceiptFiles.compress(original))
        assertTrue(original.exists())
    }
}
