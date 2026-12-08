package com.example.mujahid

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.speech.RecognitionListener
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val methodChannelName = "mujahid/quran_recitation"
    private val eventChannelName = "mujahid/quran_recitation_events"
    private val audioPermissionRequest = 7314
    private val mainHandler = Handler(Looper.getMainLooper())

    private var eventSink: EventChannel.EventSink? = null
    private var speechRecognizer: SpeechRecognizer? = null
    private var pendingPermissionResult: MethodChannel.Result? = null
    private var recognitionLocale = "ar-EG"
    private var keepListening = false

    private val restartRecognition = Runnable { startRecognitionSession() }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, methodChannelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "isAvailable" -> result.success(
                        SpeechRecognizer.isRecognitionAvailable(this)
                    )
                    "start" -> {
                        recognitionLocale = call.argument<String>("locale") ?: "ar-EG"
                        if (ContextCompat.checkSelfPermission(
                                this,
                                Manifest.permission.RECORD_AUDIO
                            ) == PackageManager.PERMISSION_GRANTED
                        ) {
                            keepListening = true
                            startRecognitionSession()
                            result.success(true)
                        } else {
                            pendingPermissionResult = result
                            ActivityCompat.requestPermissions(
                                this,
                                arrayOf(Manifest.permission.RECORD_AUDIO),
                                audioPermissionRequest
                            )
                        }
                    }
                    "stop" -> {
                        keepListening = false
                        mainHandler.removeCallbacks(restartRecognition)
                        speechRecognizer?.stopListening()
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, eventChannelName)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, sink: EventChannel.EventSink?) {
                    eventSink = sink
                }

                override fun onCancel(arguments: Any?) {
                    eventSink = null
                }
            })
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != audioPermissionRequest) return

        val granted = grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED
        val result = pendingPermissionResult
        pendingPermissionResult = null
        if (granted) {
            keepListening = true
            startRecognitionSession()
        }
        result?.success(granted)
    }

    private fun startRecognitionSession() {
        if (!keepListening) return
        if (!SpeechRecognizer.isRecognitionAvailable(this)) {
            emit(mapOf("type" to "error", "message" to "لا تتوفر خدمة التعرف على الكلام"))
            keepListening = false
            return
        }

        try {
            if (speechRecognizer == null) {
                speechRecognizer = SpeechRecognizer.createSpeechRecognizer(this).apply {
                    setRecognitionListener(object : RecognitionListener {
                        override fun onReadyForSpeech(params: Bundle?) {
                            emit(mapOf("type" to "listening"))
                        }

                        override fun onBeginningOfSpeech() {
                            emit(mapOf("type" to "speechStarted"))
                        }

                        override fun onRmsChanged(rmsdB: Float) {
                            emit(mapOf("type" to "level", "value" to rmsdB))
                        }

                        override fun onBufferReceived(buffer: ByteArray?) = Unit
                        override fun onEndOfSpeech() = Unit

                        override fun onError(error: Int) {
                            val retry = keepListening && shouldRetryRecognition(error)
                            emit(
                                mapOf(
                                    "type" to if (retry) "retrying" else "error",
                                    "code" to error,
                                    "message" to recognitionErrorMessage(error)
                                )
                            )
                            if (retry) {
                                mainHandler.removeCallbacks(restartRecognition)
                                mainHandler.postDelayed(restartRecognition, 500)
                            } else {
                                keepListening = false
                            }
                        }

                        override fun onResults(results: Bundle?) {
                            emitRecognitionResult("final", results)
                            if (keepListening) {
                                mainHandler.removeCallbacks(restartRecognition)
                                mainHandler.postDelayed(restartRecognition, 250)
                            } else {
                                emit(mapOf("type" to "stopped"))
                            }
                        }

                        override fun onPartialResults(partialResults: Bundle?) {
                            emitRecognitionResult("partial", partialResults)
                        }

                        override fun onEvent(eventType: Int, params: Bundle?) = Unit
                    })
                }
            }

            val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
                putExtra(
                    RecognizerIntent.EXTRA_LANGUAGE_MODEL,
                    RecognizerIntent.LANGUAGE_MODEL_FREE_FORM
                )
                putExtra(RecognizerIntent.EXTRA_LANGUAGE, recognitionLocale)
                putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, true)
                putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 3)
            }
            speechRecognizer?.startListening(intent)
        } catch (exception: Exception) {
            emit(
                mapOf(
                    "type" to "error",
                    "message" to (exception.localizedMessage ?: "تعذر بدء التعرف الصوتي")
                )
            )
            keepListening = false
        }
    }

    private fun emitRecognitionResult(type: String, results: Bundle?) {
        val phrases = results?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
            ?: arrayListOf()
        val confidences = results?.getFloatArray(SpeechRecognizer.CONFIDENCE_SCORES)
        emit(
            mapOf(
                "type" to type,
                "text" to phrases.firstOrNull().orEmpty(),
                "alternatives" to phrases,
                "confidence" to confidences?.firstOrNull()
            )
        )
    }

    private fun recognitionErrorMessage(error: Int): String = when (error) {
        SpeechRecognizer.ERROR_AUDIO -> "تعذر التقاط الصوت من الميكروفون"
        SpeechRecognizer.ERROR_CLIENT -> "توقفت خدمة التعرف الصوتي"
        SpeechRecognizer.ERROR_INSUFFICIENT_PERMISSIONS -> "يلزم السماح باستخدام الميكروفون"
        SpeechRecognizer.ERROR_NETWORK,
        SpeechRecognizer.ERROR_NETWORK_TIMEOUT -> "تحقق من اتصال الإنترنت وخدمة التعرف الصوتي"
        SpeechRecognizer.ERROR_NO_MATCH,
        SpeechRecognizer.ERROR_SPEECH_TIMEOUT -> "لم أتعرف على كلمات واضحة؛ حاولي مرة أخرى"
        SpeechRecognizer.ERROR_RECOGNIZER_BUSY -> "خدمة التعرف الصوتي مشغولة"
        SpeechRecognizer.ERROR_SERVER -> "تعذر على خدمة التعرف الصوتي معالجة التسجيل"
        else -> "حدث خطأ في التعرف الصوتي ($error)"
    }

    private fun shouldRetryRecognition(error: Int): Boolean = when (error) {
        SpeechRecognizer.ERROR_NO_MATCH,
        SpeechRecognizer.ERROR_SPEECH_TIMEOUT,
        SpeechRecognizer.ERROR_RECOGNIZER_BUSY -> true
        else -> false
    }

    private fun emit(event: Map<String, Any?>) {
        mainHandler.post { eventSink?.success(event) }
    }

    override fun onDestroy() {
        keepListening = false
        mainHandler.removeCallbacks(restartRecognition)
        speechRecognizer?.destroy()
        speechRecognizer = null
        super.onDestroy()
    }
}
