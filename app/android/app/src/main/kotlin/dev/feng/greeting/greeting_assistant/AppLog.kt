package dev.feng.greeting.greeting_assistant

import android.content.Context
import android.util.Log
import org.json.JSONObject
import java.io.File
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.concurrent.atomic.AtomicBoolean

/** 原生侧持久化诊断日志，与 Flutter 日志共用 files/diagnostics 目录。 */
object AppLog {
    private const val TAG = "GreetingAssistant"
    private const val MAX_BYTES = 2L * 1024L * 1024L
    private const val BACKUP_COUNT = 2
    private val crashHandlerInstalled = AtomicBoolean(false)

    fun installCrashHandler(context: Context) {
        if (!crashHandlerInstalled.compareAndSet(false, true)) return
        val appContext = context.applicationContext
        val previous = Thread.getDefaultUncaughtExceptionHandler()
        Thread.setDefaultUncaughtExceptionHandler { thread, throwable ->
            error(
                appContext,
                "native.uncaught_exception",
                mapOf("thread" to thread.name),
                throwable
            )
            previous?.uncaughtException(thread, throwable)
        }
    }

    fun info(context: Context, event: String, fields: Map<String, Any?> = emptyMap()) {
        write(context, "INFO", event, fields, null)
    }

    fun warn(context: Context, event: String, fields: Map<String, Any?> = emptyMap()) {
        write(context, "WARN", event, fields, null)
    }

    fun error(
        context: Context,
        event: String,
        fields: Map<String, Any?> = emptyMap(),
        throwable: Throwable? = null
    ) {
        write(context, "ERROR", event, fields, throwable)
    }

    @Synchronized
    private fun write(
        context: Context,
        level: String,
        event: String,
        fields: Map<String, Any?>,
        throwable: Throwable?
    ) {
        val safeFields = JSONObject()
        fields.forEach { (key, value) -> safeFields.put(key, safeValue(value)) }
        val payload = JSONObject().apply {
            put("timestamp", timestamp())
            put("level", level)
            put("event", event)
            put("fields", safeFields)
            if (throwable != null) {
                put("error", redact(throwable.toString()))
                put("stack_trace", redact(Log.getStackTraceString(throwable)))
            }
        }
        val summary = "$event $safeFields"
        when (level) {
            "ERROR" -> Log.e(TAG, summary, throwable)
            "WARN" -> Log.w(TAG, summary)
            else -> Log.i(TAG, summary)
        }
        runCatching {
            val directory = File(context.filesDir, "diagnostics").apply { mkdirs() }
            val file = File(directory, "native.log")
            if (file.exists() && file.length() >= MAX_BYTES) rotate(file)
            file.appendText(payload.toString() + "\n")
        }.onFailure { Log.e(TAG, "native.log.write_failure", it) }
    }

    private fun rotate(file: File) {
        File("${file.path}.$BACKUP_COUNT").takeIf { it.exists() }?.delete()
        for (index in BACKUP_COUNT - 1 downTo 1) {
            val source = File("${file.path}.$index")
            if (source.exists()) source.renameTo(File("${file.path}.${index + 1}"))
        }
        file.renameTo(File("${file.path}.1"))
    }

    private fun safeValue(value: Any?): Any = when (value) {
        null -> JSONObject.NULL
        is Number, is Boolean -> value
        else -> redact(value.toString())
    }

    private fun redact(value: String): String {
        var safe = value.replace(Regex("Bearer\\s+[^\\s,;]+", RegexOption.IGNORE_CASE), "Bearer ***")
            .replace(Regex("\\bsk-[A-Za-z0-9_-]{8,}\\b"), "sk-***")
        if (safe.length > 4000) safe = safe.take(4000) + "…"
        return safe
    }

    private fun timestamp(): String =
        SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss.SSSXXX", Locale.US).format(Date())
}
