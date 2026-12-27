package com.zhfahim.anchor.audio

import android.media.AudioFormat
import android.media.MediaCodec
import android.media.MediaExtractor
import android.media.MediaFormat
import android.os.Handler
import android.os.Looper
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.IOException
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors
import kotlin.math.abs

/** Measures how loud each part of a recording is, to draw it. */
class WaveformPlugin : FlutterPlugin, MethodChannel.MethodCallHandler {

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
        if (call.method != "peaks") return result.notImplemented()
        val path = call.argument<String>("path")
        val count = call.argument<Int>("count")
        if (path == null || count == null || count < 1) {
            return result.error("missing_argument", "Needs a path and a count", null)
        }
        worker.execute {
            try {
                val peaks = peaksOf(path, count)
                mainThread.post { result.success(peaks) }
            } catch (e: Exception) {
                mainThread.post { result.error("unreadable", e.message, null) }
            }
        }
    }

    /** The loudest moment of each of [count] equal parts, from 0 to 1. */
    private fun peaksOf(path: String, count: Int): DoubleArray {
        val extractor = MediaExtractor()
        var decoder: MediaCodec? = null
        try {
            extractor.setDataSource(path)
            val track = (0 until extractor.trackCount).firstOrNull {
                extractor.getTrackFormat(it).getString(MediaFormat.KEY_MIME)?.startsWith("audio/") == true
            } ?: throw IOException("No audio in the file")
            val format = extractor.getTrackFormat(track)
            val length = if (format.containsKey(MediaFormat.KEY_DURATION)) {
                format.getLong(MediaFormat.KEY_DURATION)
            } else {
                0L
            }
            if (length <= 0) throw IOException("Unknown length")
            extractor.selectTrack(track)
            val codec = MediaCodec.createDecoderByType(format.getString(MediaFormat.KEY_MIME)!!)
            decoder = codec
            codec.configure(format, null, null, 0)
            codec.start()
            return decode(extractor, codec, format, length, DoubleArray(count))
        } finally {
            decoder?.release()
            extractor.release()
        }
    }

    private fun decode(
        extractor: MediaExtractor,
        codec: MediaCodec,
        trackFormat: MediaFormat,
        length: Long,
        peaks: DoubleArray,
    ): DoubleArray {
        val info = MediaCodec.BufferInfo()
        var format = trackFormat
        var isInputDone = false
        var idle = 0
        while (true) {
            if (Thread.currentThread().isInterrupted) throw IOException("Stopped")
            if (!isInputDone) {
                val index = codec.dequeueInputBuffer(TIMEOUT_US)
                if (index >= 0) {
                    val size = extractor.readSampleData(codec.getInputBuffer(index)!!, 0)
                    if (size < 0) {
                        codec.queueInputBuffer(index, 0, 0, 0, MediaCodec.BUFFER_FLAG_END_OF_STREAM)
                        isInputDone = true
                    } else {
                        codec.queueInputBuffer(index, 0, size, extractor.sampleTime, 0)
                        extractor.advance()
                    }
                }
            }
            val index = codec.dequeueOutputBuffer(info, TIMEOUT_US)
            if (index == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED) {
                format = codec.outputFormat
            } else if (index >= 0) {
                idle = 0
                if (info.size > 0) measure(codec.getOutputBuffer(index)!!, info, format, length, peaks)
                codec.releaseOutputBuffer(index, false)
                if (info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0) return peaks
            } else if (isInputDone && ++idle > MAX_IDLE) {
                // Some decoders never say that they are done.
                return peaks
            }
        }
    }

    private fun measure(
        buffer: ByteBuffer,
        info: MediaCodec.BufferInfo,
        format: MediaFormat,
        length: Long,
        peaks: DoubleArray,
    ) {
        val rate = format.getInteger(MediaFormat.KEY_SAMPLE_RATE)
        val channels = format.getInteger(MediaFormat.KEY_CHANNEL_COUNT)
        val encoding = if (format.containsKey(MediaFormat.KEY_PCM_ENCODING)) {
            format.getInteger(MediaFormat.KEY_PCM_ENCODING)
        } else {
            AudioFormat.ENCODING_PCM_16BIT
        }
        buffer.position(info.offset)
        buffer.limit(info.offset + info.size)
        val data = buffer.slice().order(ByteOrder.nativeOrder())
        val shorts = data.asShortBuffer()
        val floats = data.asFloatBuffer()
        val (total, level) = when (encoding) {
            AudioFormat.ENCODING_PCM_16BIT ->
                shorts.limit() to { i: Int -> abs(shorts.get(i).toInt()) / 32768.0 }
            AudioFormat.ENCODING_PCM_FLOAT ->
                floats.limit() to { i: Int -> abs(floats.get(i)).toDouble() }
            else -> throw IOException("Unknown sound format")
        }
        var i = 0
        while (i < total) {
            val time = info.presentationTimeUs + (i / channels) * 1_000_000L / rate
            val part = (time * peaks.size / length).toInt().coerceIn(0, peaks.size - 1)
            val loudness = level(i)
            if (loudness > peaks[part]) peaks[part] = loudness
            i += STEP * channels
        }
    }

    private companion object {
        const val CHANNEL = "anchor/waveform"
        const val TIMEOUT_US = 10_000L
        const val MAX_IDLE = 200

        /** Every fourth moment is enough to find how loud a part is. */
        const val STEP = 4
    }
}
