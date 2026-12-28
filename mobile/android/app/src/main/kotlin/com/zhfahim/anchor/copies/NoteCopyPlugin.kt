package com.zhfahim.anchor.copies

import android.os.Handler
import android.os.Looper
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors
import java.util.zip.ZipEntry
import java.util.zip.ZipOutputStream

/** Writes the files a note is sent as: a PDF, or a zip with its pictures. */
class NoteCopyPlugin : FlutterPlugin, MethodChannel.MethodCallHandler {

    private lateinit var channel: MethodChannel
    private lateinit var worker: ExecutorService
    private val mainThread = Handler(Looper.getMainLooper())

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        worker = Executors.newSingleThreadExecutor()
        channel = MethodChannel(binding.binaryMessenger, CHANNEL)
        channel.setMethodCallHandler(this)
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel.setMethodCallHandler(null)
        worker.shutdownNow()
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        val file = call.argument<String>("path")?.let(::File)
            ?: return result.error("missing_argument", "Needs a path", null)
        val write: () -> Unit = when (call.method) {
            "pdf" -> {
                { writePdf(call, file) }
            }
            "zip" -> {
                { writeZip(call, file) }
            }
            else -> return result.notImplemented()
        }
        worker.execute {
            try {
                write()
                mainThread.post { result.success(null) }
            } catch (e: Exception) {
                mainThread.post { result.error("not_written", e.message, null) }
            } catch (e: OutOfMemoryError) {
                mainThread.post { result.error("not_written", "Out of memory", null) }
            }
        }
    }

    private fun writePdf(call: MethodCall, file: File) {
        val blocks = call.argument<List<Map<String, Any?>>>("blocks").orEmpty()
        val face = noteTypeface(call.argument<List<String>>("fonts").orEmpty().map(::File))
        val scale = call.argument<Double>("scale")?.toFloat() ?: 1f
        NotePdf(face, scale).use { pdf ->
            pdf.title(call.argument<String>("title").orEmpty())
            blocks.forEach(pdf::add)
            file.outputStream().use(pdf::writeTo)
        }
    }

    private fun writeZip(call: MethodCall, file: File) {
        val files = call.argument<Map<String, String>>("files").orEmpty()
        ZipOutputStream(file.outputStream().buffered()).use { zip ->
            zip.putNextEntry(ZipEntry(call.argument<String>("textName")!!))
            zip.write(call.argument<String>("text")!!.toByteArray())
            zip.closeEntry()
            for ((name, path) in files) {
                zip.putNextEntry(ZipEntry(name))
                File(path).inputStream().use { it.copyTo(zip) }
                zip.closeEntry()
            }
        }
    }

    private companion object {
        const val CHANNEL = "anchor/note_copy"
    }
}
