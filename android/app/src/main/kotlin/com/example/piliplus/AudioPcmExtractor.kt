package com.example.piliplus

import android.app.Activity
import android.media.AudioFormat
import android.media.MediaCodec
import android.media.MediaExtractor
import android.media.MediaFormat
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.BufferedOutputStream
import java.io.File
import java.io.FileOutputStream
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.atomic.AtomicBoolean

/**
 * Decodes an audio/video file's audio track via Android MediaExtractor +
 * MediaCodec and writes mono 16 kHz 16-bit little-endian PCM to [outputPath].
 */
object AudioPcmExtractor {
    private const val CHANNEL = "piliglass/audio_pcm"
    private const val TARGET_SAMPLE_RATE = 16000
    private val cancelledTasks = ConcurrentHashMap<String, AtomicBoolean>()

    fun register(engine: FlutterEngine, activity: Activity) {
        MethodChannel(engine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "extractToPcm16k" -> {
                        val inputPath = call.argument<String>("inputPath")
                        val outputPath = call.argument<String>("outputPath")
                        val taskId = call.argument<String>("taskId") ?: "default"
                        if (inputPath.isNullOrEmpty() || outputPath.isNullOrEmpty()) {
                            result.error("args", "Missing inputPath or outputPath", null)
                            return@setMethodCallHandler
                        }
                        val cancelFlag = AtomicBoolean(false)
                        cancelledTasks[taskId] = cancelFlag

                        Thread {
                            try {
                                val info = decodeToPcm16k(inputPath, outputPath, cancelFlag)
                                activity.runOnUiThread { result.success(info) }
                            } catch (e: InterruptedException) {
                                File(outputPath).delete()
                                activity.runOnUiThread {
                                    result.error("cancelled", "Cancelled", null)
                                }
                            } catch (e: Exception) {
                                File(outputPath).delete()
                                activity.runOnUiThread {
                                    result.error(
                                        "decode_failed",
                                        e.message ?: e.javaClass.simpleName,
                                        null
                                    )
                                }
                            } finally {
                                cancelledTasks.remove(taskId)
                            }
                        }.start()
                    }

                    "cancel" -> {
                        val taskId = call.argument<String>("taskId")
                        if (taskId != null) {
                            cancelledTasks[taskId]?.set(true)
                        } else {
                            cancelledTasks.values.forEach { it.set(true) }
                        }
                        result.success(null)
                    }

                    else -> result.notImplemented()
                }
            }
    }

    private fun decodeToPcm16k(
        inputPath: String,
        outputPath: String,
        cancelFlag: AtomicBoolean
    ): Map<String, Any> {
        val extractor = MediaExtractor()
        var codec: MediaCodec? = null
        var outStream: BufferedOutputStream? = null

        try {
            extractor.setDataSource(inputPath)
            var audioTrackIndex = -1
            var trackFormat: MediaFormat? = null
            for (i in 0 until extractor.trackCount) {
                val fmt = extractor.getTrackFormat(i)
                val mime = fmt.getString(MediaFormat.KEY_MIME) ?: continue
                if (mime.startsWith("audio/")) {
                    audioTrackIndex = i
                    trackFormat = fmt
                    break
                }
            }
            if (audioTrackIndex < 0 || trackFormat == null) {
                throw IllegalStateException("No audio track found in $inputPath")
            }

            extractor.selectTrack(audioTrackIndex)
            val mime = trackFormat.getString(MediaFormat.KEY_MIME)!!
            var srcSampleRate = if (trackFormat.containsKey(MediaFormat.KEY_SAMPLE_RATE)) {
                trackFormat.getInteger(MediaFormat.KEY_SAMPLE_RATE)
            } else {
                44100
            }
            var channelCount = if (trackFormat.containsKey(MediaFormat.KEY_CHANNEL_COUNT)) {
                trackFormat.getInteger(MediaFormat.KEY_CHANNEL_COUNT)
            } else {
                2
            }
            var isFloatPcm = false

            val outFile = File(outputPath)
            outFile.parentFile?.mkdirs()
            outStream = BufferedOutputStream(FileOutputStream(outFile), 64 * 1024)

            codec = MediaCodec.createDecoderByType(mime)
            codec.configure(trackFormat, null, null, 0)
            codec.start()

            val bufferInfo = MediaCodec.BufferInfo()
            var inputDone = false
            var outputDone = false

            // Linear-interpolation resampler state across codec output buffers
            var phase = 0.0
            var prevMono = 0.0
            var hasPrev = false
            var totalOutSamples = 0L
            val outBuf = ByteArray(8192)
            var outBufPos = 0

            fun flushOutBuf() {
                if (outBufPos > 0) {
                    outStream.write(outBuf, 0, outBufPos)
                    outBufPos = 0
                }
            }

            fun writeSample(sample16: Int) {
                val clamped = sample16.coerceIn(-32768, 32767)
                outBuf[outBufPos++] = (clamped and 0xFF).toByte()
                outBuf[outBufPos++] = ((clamped ushr 8) and 0xFF).toByte()
                totalOutSamples++
                if (outBufPos >= outBuf.size) {
                    flushOutBuf()
                }
            }

            while (!outputDone) {
                if (cancelFlag.get()) {
                    throw InterruptedException("Cancelled")
                }

                if (!inputDone) {
                    val inIdx = codec.dequeueInputBuffer(10_000)
                    if (inIdx >= 0) {
                        val inBuf = codec.getInputBuffer(inIdx)!!
                        val sampleSize = extractor.readSampleData(inBuf, 0)
                        if (sampleSize < 0) {
                            codec.queueInputBuffer(
                                inIdx, 0, 0, 0L,
                                MediaCodec.BUFFER_FLAG_END_OF_STREAM
                            )
                            inputDone = true
                        } else {
                            codec.queueInputBuffer(
                                inIdx, 0, sampleSize, extractor.sampleTime, 0
                            )
                            extractor.advance()
                        }
                    }
                }

                val outIdx = codec.dequeueOutputBuffer(bufferInfo, 10_000)
                when {
                    outIdx == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED -> {
                        val fmt = codec.outputFormat
                        if (fmt.containsKey(MediaFormat.KEY_SAMPLE_RATE)) {
                            srcSampleRate = fmt.getInteger(MediaFormat.KEY_SAMPLE_RATE)
                        }
                        if (fmt.containsKey(MediaFormat.KEY_CHANNEL_COUNT)) {
                            channelCount = fmt.getInteger(MediaFormat.KEY_CHANNEL_COUNT)
                        }
                        if (fmt.containsKey(MediaFormat.KEY_PCM_ENCODING)) {
                            isFloatPcm = fmt.getInteger(MediaFormat.KEY_PCM_ENCODING) ==
                                AudioFormat.ENCODING_PCM_FLOAT
                        }
                    }

                    outIdx >= 0 -> {
                        if (bufferInfo.size > 0) {
                            val encoded = codec.getOutputBuffer(outIdx)!!
                            encoded.position(bufferInfo.offset)
                            encoded.limit(bufferInfo.offset + bufferInfo.size)
                            encoded.order(ByteOrder.LITTLE_ENDIAN)

                            val ch = channelCount.coerceAtLeast(1)
                            val bytesPerSample = if (isFloatPcm) 4 else 2
                            val frameCount = bufferInfo.size / (bytesPerSample * ch)
                            val step = srcSampleRate.toDouble() / TARGET_SAMPLE_RATE.toDouble()

                            for (f in 0 until frameCount) {
                                var sum = 0.0
                                for (c in 0 until ch) {
                                    sum += if (isFloatPcm) {
                                        (encoded.float * 32767.0).coerceIn(-32768.0, 32767.0)
                                    } else {
                                        encoded.short.toDouble()
                                    }
                                }
                                val curMono = sum / ch

                                if (!hasPrev) {
                                    prevMono = curMono
                                    hasPrev = true
                                    writeSample(curMono.toInt())
                                    phase += step
                                } else {
                                    // phase is measured in source frames relative to curMono
                                    while (phase < 1.0) {
                                        val frac = phase.coerceIn(0.0, 1.0)
                                        val interp = prevMono + (curMono - prevMono) * frac
                                        writeSample(interp.toInt())
                                        phase += step
                                    }
                                    phase -= 1.0
                                    prevMono = curMono
                                }
                            }
                        }

                        codec.releaseOutputBuffer(outIdx, false)
                        if ((bufferInfo.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM) != 0) {
                            outputDone = true
                        }
                    }
                }
            }

            flushOutBuf()
            outStream.flush()

            return mapOf(
                "sampleCount" to totalOutSamples,
                "durationSec" to (totalOutSamples.toDouble() / TARGET_SAMPLE_RATE.toDouble()),
                "srcSampleRate" to srcSampleRate,
                "channelCount" to channelCount
            )
        } finally {
            try {
                outStream?.close()
            } catch (_: Exception) {
            }
            try {
                codec?.stop()
            } catch (_: Exception) {
            }
            try {
                codec?.release()
            } catch (_: Exception) {
            }
            try {
                extractor.release()
            } catch (_: Exception) {
            }
        }
    }
}
