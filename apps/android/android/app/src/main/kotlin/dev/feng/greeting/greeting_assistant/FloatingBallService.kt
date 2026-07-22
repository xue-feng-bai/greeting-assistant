package dev.feng.greeting.greeting_assistant

import android.animation.ValueAnimator
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.graphics.Bitmap
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.drawable.GradientDrawable
import android.hardware.display.DisplayManager
import android.hardware.display.VirtualDisplay
import android.media.ImageReader
import android.media.projection.MediaProjection
import android.media.projection.MediaProjectionManager
import android.os.Build
import android.os.Handler
import android.os.HandlerThread
import android.os.IBinder
import android.os.Looper
import android.util.DisplayMetrics
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.WindowManager
import android.view.animation.DecelerateInterpolator
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.TextView
import androidx.core.app.NotificationCompat
import java.io.File
import java.io.FileOutputStream

/**
 * 2.0 悬浮截屏服务：
 * - 点击悬浮球展开「截屏 / 长截屏」
 * - 长截屏开始后，用户正常向下滑动，服务定时采样屏幕
 * - 点击红色「完成」后返回 App，Flutter 侧逐屏 OCR 并合并重叠文本
 *
 * 不使用无障碍服务，不自动操作招聘 App，避免敏感权限和平台风控。
 */
class FloatingBallService : Service() {

    companion object {
        const val EXTRA_RESULT_CODE = "extra_result_code"
        const val EXTRA_RESULT_DATA = "extra_result_data"
        const val EXTRA_SCREENSHOT_PATH = "screenshot_path"
        const val EXTRA_SCREENSHOT_PATHS = "screenshot_paths"
        const val ACTION_STOP = "dev.feng.greeting.action.STOP_FLOATING_BALL"

        @Volatile
        var isRunning = false
            private set

        @Volatile
        private var activeInstance: FloatingBallService? = null

        /** 回到本 App 时隐藏悬浮球，离开本 App 时再显示。 */
        fun setHostAppVisible(visible: Boolean) {
            activeInstance?.mainHandler?.post {
                val service = activeInstance ?: return@post
                if (visible) service.closeActionMenu()
                service.ballView?.visibility = if (visible) View.GONE else View.VISIBLE
            }
        }

        fun start(context: Context, resultCode: Int, data: Intent) {
            val intent = Intent(context, FloatingBallService::class.java).apply {
                putExtra(EXTRA_RESULT_CODE, resultCode)
                putExtra(EXTRA_RESULT_DATA, data)
            }
            context.startForegroundService(intent)
        }

        fun stop(context: Context) {
            context.startService(
                Intent(context, FloatingBallService::class.java).setAction(ACTION_STOP)
            )
        }
    }

    private lateinit var windowManager: WindowManager
    private var ballView: FrameLayout? = null
    private var ballLabel: TextView? = null
    private var ballParams: WindowManager.LayoutParams? = null
    private var menuView: View? = null

    private var mediaProjection: MediaProjection? = null
    private var imageReader: ImageReader? = null
    private var virtualDisplay: VirtualDisplay? = null
    private val mainHandler = Handler(Looper.getMainLooper())
    private var captureThread: HandlerThread? = null
    private var captureHandler: Handler? = null

    @Volatile
    private var pendingCapture: ((String?) -> Unit)? = null
    private var isLongCapturing = false
    private var finishLongRequested = false
    private val longCapturePaths = mutableListOf<String>()
    private var longCaptureTick: Runnable? = null
    private var captureSequence = 0

    private val ballSizePx by lazy { dp(52) }
    private val normalBallColor = 0xE62E6FF2.toInt()
    private val finishBallColor = 0xE6FF3B30.toInt()

    override fun onCreate() {
        super.onCreate()
        AppLog.installCrashHandler(this)
        AppLog.info(this, "native.floating_service.create")
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        AppLog.info(
            this,
            "native.floating_service.start_command",
            mapOf(
                "action" to (intent?.action ?: "start"),
                "start_id" to startId,
                "already_running" to isRunning
            )
        )
        if (intent?.action == ACTION_STOP) {
            shutdown()
            return START_NOT_STICKY
        }
        if (isRunning) {
            AppLog.info(this, "native.floating_service.start_ignored", mapOf("reason" to "already_running"))
            return START_STICKY
        }

        val resultCode = intent?.getIntExtra(EXTRA_RESULT_CODE, 0) ?: 0
        @Suppress("DEPRECATION")
        val resultData = intent?.getParcelableExtra<Intent>(EXTRA_RESULT_DATA)
        if (resultData == null) {
            AppLog.error(this, "native.floating_service.missing_projection_data")
            shutdown()
            return START_NOT_STICKY
        }

        startForegroundWithNotification()
        val manager = getSystemService(Context.MEDIA_PROJECTION_SERVICE) as MediaProjectionManager
        val projection = try {
            manager.getMediaProjection(resultCode, resultData)
        } catch (error: Exception) {
            AppLog.error(this, "native.projection.create_failure", throwable = error)
            shutdown()
            return START_NOT_STICKY
        }
        if (projection == null) {
            AppLog.error(this, "native.projection.create_null")
            shutdown()
            return START_NOT_STICKY
        }
        mediaProjection = projection
        projection.registerCallback(object : MediaProjection.Callback() {
            override fun onStop() {
                AppLog.warn(this@FloatingBallService, "native.projection.stopped_by_system")
                mainHandler.post { shutdown() }
            }
        }, mainHandler)

        windowManager = getSystemService(Context.WINDOW_SERVICE) as WindowManager
        captureThread = HandlerThread("greeting-screen-capture").also { it.start() }
        captureHandler = Handler(captureThread!!.looper)

        try {
            createCaptureSurface(projection)
            addBallView()
            activeInstance = this
            if (MainActivity.isVisible) ballView?.visibility = View.GONE
            isRunning = true
            AppLog.info(
                this,
                "native.floating_service.started",
                mapOf("host_visible" to MainActivity.isVisible)
            )
        } catch (error: Exception) {
            AppLog.error(this, "native.floating_service.initialization_failure", throwable = error)
            shutdown()
            return START_NOT_STICKY
        }
        return START_STICKY
    }

    override fun onDestroy() {
        AppLog.info(this, "native.floating_service.destroy")
        cleanup()
        super.onDestroy()
    }

    private fun shutdown() {
        AppLog.info(this, "native.floating_service.shutdown")
        stopSelf()
        cleanup()
    }

    private fun cleanup() {
        if (!isRunning && mediaProjection == null) return
        AppLog.info(
            this,
            "native.floating_service.cleanup",
            mapOf(
                "was_running" to isRunning,
                "was_long_capturing" to isLongCapturing,
                "captured_frame_count" to longCapturePaths.size
            )
        )
        isRunning = false
        if (activeInstance === this) activeInstance = null
        isLongCapturing = false
        finishLongRequested = false
        longCaptureTick?.let { mainHandler.removeCallbacks(it) }
        longCaptureTick = null
        pendingCapture = null
        closeActionMenu()
        ballView?.let { runCatching { windowManager.removeView(it) } }
        ballView = null
        runCatching { virtualDisplay?.release() }
        virtualDisplay = null
        runCatching { imageReader?.close() }
        imageReader = null
        runCatching { mediaProjection?.stop() }
        mediaProjection = null
        captureThread?.quitSafely()
        captureThread = null
        captureHandler = null
        stopForeground(STOP_FOREGROUND_REMOVE)
    }

    private fun startForegroundWithNotification() {
        val channelId = "floating_ball"
        val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        manager.createNotificationChannel(
            NotificationChannel(channelId, "悬浮球", NotificationManager.IMPORTANCE_LOW)
        )
        val contentIntent = PendingIntent.getActivity(
            this,
            0,
            Intent(this, MainActivity::class.java),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )
        val stopIntent = PendingIntent.getService(
            this,
            1,
            Intent(this, FloatingBallService::class.java).setAction(ACTION_STOP),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )
        val notification: Notification = NotificationCompat.Builder(this, channelId)
            .setSmallIcon(android.R.drawable.ic_menu_camera)
            .setContentTitle("打招呼助手悬浮球已开启")
            .setContentText("点击悬浮球可选择截屏或长截屏")
            .setContentIntent(contentIntent)
            .addAction(0, "关闭悬浮球", stopIntent)
            .setOngoing(true)
            .build()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            startForeground(1001, notification, ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PROJECTION)
        } else {
            startForeground(1001, notification)
        }
    }

    /** Android 14+ 每个 MediaProjection 只允许 createVirtualDisplay 一次，因此全会话复用。 */
    private fun createCaptureSurface(projection: MediaProjection) {
        val width = screenWidth()
        val height = screenHeight()
        AppLog.info(
            this,
            "native.capture_surface.create_start",
            mapOf("width" to width, "height" to height, "density_dpi" to resources.displayMetrics.densityDpi)
        )
        val reader = ImageReader.newInstance(width, height, PixelFormat.RGBA_8888, 3)
        imageReader = reader
        reader.setOnImageAvailableListener({ source ->
            val image = source.acquireLatestImage() ?: return@setOnImageAvailableListener
            val callback = synchronized(this) {
                val value = pendingCapture
                pendingCapture = null
                value
            }
            if (callback == null) {
                image.close()
                return@setOnImageAvailableListener
            }
            var path: String? = null
            try {
                val plane = image.planes[0]
                val widthPadding = (plane.rowStride - plane.pixelStride * width) / plane.pixelStride
                val padded = Bitmap.createBitmap(
                    width + widthPadding,
                    height,
                    Bitmap.Config.ARGB_8888
                )
                padded.copyPixelsFromBuffer(plane.buffer)
                val bitmap = Bitmap.createBitmap(padded, 0, 0, width, height)
                val directory = File(filesDir, "captures").apply { mkdirs() }
                val file = File(directory, "shot_${System.currentTimeMillis()}.png")
                FileOutputStream(file).use { output ->
                    bitmap.compress(Bitmap.CompressFormat.PNG, 100, output)
                }
                path = file.absolutePath
                bitmap.recycle()
                padded.recycle()
            } catch (error: Exception) {
                AppLog.error(this, "native.capture_frame.encode_failure", throwable = error)
                path = null
            } finally {
                image.close()
            }
            mainHandler.post { callback(path) }
        }, captureHandler)

        virtualDisplay = projection.createVirtualDisplay(
            "greeting_capture",
            width,
            height,
            resources.displayMetrics.densityDpi,
            DisplayManager.VIRTUAL_DISPLAY_FLAG_AUTO_MIRROR,
            reader.surface,
            null,
            captureHandler
        )
        AppLog.info(
            this,
            "native.capture_surface.create_success",
            mapOf("virtual_display_created" to (virtualDisplay != null))
        )
    }

    private fun addBallView() {
        val params = WindowManager.LayoutParams(
            ballSizePx,
            ballSizePx,
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS,
            PixelFormat.TRANSLUCENT
        ).apply {
            gravity = Gravity.TOP or Gravity.START
            x = screenWidth() - ballSizePx
            y = screenHeight() / 3
        }
        val label = TextView(this).apply {
            text = "截"
            textSize = 16f
            setTextColor(Color.WHITE)
            gravity = Gravity.CENTER
            layoutParams = FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT,
                FrameLayout.LayoutParams.MATCH_PARENT
            )
        }
        val ball = FrameLayout(this).apply {
            elevation = dp(5).toFloat()
            addView(label)
        }
        applyBallAppearance(ball, normalBallColor)
        attachTouchListener(ball, params)
        windowManager.addView(ball, params)
        ballView = ball
        ballLabel = label
        ballParams = params
    }

    private fun applyBallAppearance(view: View, color: Int) {
        view.background = GradientDrawable().apply {
            shape = GradientDrawable.OVAL
            setColor(color)
            setStroke(dp(1), 0x80FFFFFF.toInt())
        }
    }

    private fun attachTouchListener(view: View, params: WindowManager.LayoutParams) {
        var downRawX = 0f
        var downRawY = 0f
        var startX = 0
        var startY = 0
        var dragging = false
        val touchSlop = dp(6)
        view.setOnTouchListener { _, event ->
            when (event.action) {
                MotionEvent.ACTION_DOWN -> {
                    downRawX = event.rawX
                    downRawY = event.rawY
                    startX = params.x
                    startY = params.y
                    dragging = false
                    true
                }
                MotionEvent.ACTION_MOVE -> {
                    val dx = (event.rawX - downRawX).toInt()
                    val dy = (event.rawY - downRawY).toInt()
                    if (!dragging && kotlin.math.abs(dx) < touchSlop && kotlin.math.abs(dy) < touchSlop) {
                        return@setOnTouchListener true
                    }
                    dragging = true
                    closeActionMenu()
                    params.x = (startX + dx).coerceIn(0, screenWidth() - view.width)
                    params.y = (startY + dy).coerceIn(0, screenHeight() - view.height)
                    runCatching { windowManager.updateViewLayout(view, params) }
                    true
                }
                MotionEvent.ACTION_UP -> {
                    if (dragging) snapToEdge(view, params) else onBallClicked()
                    true
                }
                else -> false
            }
        }
    }

    private fun snapToEdge(view: View, params: WindowManager.LayoutParams) {
        val targetX = if (params.x + view.width / 2 < screenWidth() / 2) 0 else screenWidth() - view.width
        ValueAnimator.ofInt(params.x, targetX).apply {
            duration = 180
            interpolator = DecelerateInterpolator()
            addUpdateListener { animator ->
                params.x = animator.animatedValue as Int
                runCatching { windowManager.updateViewLayout(view, params) }
            }
            start()
        }
    }

    private fun onBallClicked() {
        if (isLongCapturing) {
            finishLongCapture()
        } else if (pendingCapture == null) {
            toggleActionMenu()
        }
    }

    private fun toggleActionMenu() {
        if (menuView != null) {
            closeActionMenu()
            return
        }
        val ball = ballParams ?: return
        val menuWidth = dp(176)
        val menuHeight = dp(48)
        val menu = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER
            background = GradientDrawable().apply {
                cornerRadius = dp(16).toFloat()
                setColor(0xF21C1C1E.toInt())
                setStroke(dp(1), 0x40FFFFFF)
            }
            elevation = dp(6).toFloat()
        }
        fun action(label: String, onClick: () -> Unit) = TextView(this).apply {
            text = label
            textSize = 15f
            setTextColor(Color.WHITE)
            gravity = Gravity.CENTER
            setOnClickListener { onClick() }
            layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.MATCH_PARENT, 1f)
        }
        menu.addView(action("截当前屏") {
            closeActionMenu()
            captureSingleScreen()
        })
        menu.addView(View(this).apply {
            setBackgroundColor(0x40FFFFFF)
            layoutParams = LinearLayout.LayoutParams(dp(1), dp(24))
        })
        menu.addView(action("长截屏") {
            closeActionMenu()
            startLongCapture()
        })
        val params = WindowManager.LayoutParams(
            menuWidth,
            menuHeight,
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE,
            PixelFormat.TRANSLUCENT
        ).apply {
            gravity = Gravity.TOP or Gravity.START
            x = if (ball.x > screenWidth() / 2) {
                (ball.x - menuWidth - dp(8)).coerceAtLeast(0)
            } else {
                (ball.x + ballSizePx + dp(8)).coerceAtMost(screenWidth() - menuWidth)
            }
            y = ball.y + (ballSizePx - menuHeight) / 2
        }
        windowManager.addView(menu, params)
        menuView = menu
    }

    private fun closeActionMenu() {
        menuView?.let { runCatching { windowManager.removeView(it) } }
        menuView = null
    }

    private fun requestFrame(
        hideOverlay: Boolean = true,
        callback: (String?) -> Unit
    ) {
        if (pendingCapture != null) {
            AppLog.warn(this, "native.capture_frame.skipped", mapOf("reason" to "capture_pending"))
            return
        }
        captureSequence += 1
        val captureId = captureSequence
        val requestedAt = System.currentTimeMillis()
        AppLog.info(
            this,
            "native.capture_frame.requested",
            mapOf(
                "capture_id" to captureId,
                "hide_overlay" to hideOverlay,
                "long_capture" to isLongCapturing
            )
        )
        if (hideOverlay) {
            ballView?.visibility = View.GONE
            menuView?.visibility = View.GONE
        }

        fun armCapture() {
            if (mediaProjection == null) {
                AppLog.error(
                    this,
                    "native.capture_frame.rejected",
                    mapOf("capture_id" to captureId, "reason" to "projection_unavailable")
                )
                ballView?.visibility = View.VISIBLE
                callback(null)
                return
            }
            val loggedCallback: (String?) -> Unit = { path ->
                AppLog.info(
                    this,
                    "native.capture_frame.completed",
                    mapOf(
                        "capture_id" to captureId,
                        "success" to (path != null),
                        "elapsed_ms" to (System.currentTimeMillis() - requestedAt)
                    )
                )
                callback(path)
            }
            synchronized(this) { pendingCapture = loggedCallback }
            // 长截屏时保持「完成」球可见，微调 alpha 触发一帧新的屏幕合成。
            if (!hideOverlay) {
                ballView?.alpha = 0.99f
                mainHandler.postDelayed({ ballView?.alpha = 1f }, 32)
            }
            mainHandler.postDelayed({
                val timedOut = synchronized(this) {
                    if (pendingCapture === loggedCallback) {
                        pendingCapture = null
                        true
                    } else false
                }
                if (timedOut) {
                    AppLog.error(
                        this,
                        "native.capture_frame.timeout",
                        mapOf(
                            "capture_id" to captureId,
                            "elapsed_ms" to (System.currentTimeMillis() - requestedAt)
                        )
                    )
                    ballView?.visibility = View.VISIBLE
                    callback(null)
                }
            }, 1800)
        }

        if (hideOverlay) mainHandler.postDelayed(::armCapture, 180) else armCapture()
    }

    private fun captureSingleScreen() {
        AppLog.info(this, "native.single_capture.start")
        requestFrame { path ->
            ballView?.visibility = View.VISIBLE
            if (path != null) {
                AppLog.info(this, "native.single_capture.success")
                deliverScreenshots(listOf(path))
            } else {
                AppLog.error(this, "native.single_capture.failure")
            }
        }
    }

    private fun startLongCapture() {
        AppLog.info(this, "native.long_capture.start")
        isLongCapturing = true
        finishLongRequested = false
        longCapturePaths.clear()
        ballLabel?.text = "完成"
        ballLabel?.textSize = 13f
        ballView?.let { applyBallAppearance(it, finishBallColor) }
        scheduleLongCapture(delayMillis = 0)
    }

    private fun scheduleLongCapture(delayMillis: Long = 950) {
        longCaptureTick?.let { mainHandler.removeCallbacks(it) }
        val tick = Runnable {
            if (!isLongCapturing || pendingCapture != null) return@Runnable
            requestFrame(hideOverlay = false) { path ->
                if (path != null) {
                    longCapturePaths.add(path)
                    AppLog.info(
                        this,
                        "native.long_capture.frame_added",
                        mapOf("frame_count" to longCapturePaths.size)
                    )
                }
                ballView?.visibility = View.VISIBLE
                if (finishLongRequested) {
                    completeLongCapture()
                } else if (isLongCapturing) {
                    // 最多保留 20 屏以控制存储，但绝不自动结束；
                    // 继续保持红色「完成」，由用户明确收尾。
                    if (longCapturePaths.size < 20) {
                        scheduleLongCapture()
                    }
                }
            }
        }
        longCaptureTick = tick
        mainHandler.postDelayed(tick, delayMillis)
    }

    private fun finishLongCapture() {
        if (!isLongCapturing) return
        AppLog.info(
            this,
            "native.long_capture.finish_requested",
            mapOf("frame_count" to longCapturePaths.size, "frame_pending" to (pendingCapture != null))
        )
        isLongCapturing = false
        finishLongRequested = true
        longCaptureTick?.let { mainHandler.removeCallbacks(it) }
        longCaptureTick = null
        ballLabel?.text = "处理"
        if (pendingCapture != null) return
        requestFrame(hideOverlay = false) { path ->
            if (path != null) longCapturePaths.add(path)
            completeLongCapture()
        }
    }

    private fun completeLongCapture() {
        isLongCapturing = false
        finishLongRequested = false
        ballLabel?.text = "截"
        ballLabel?.textSize = 16f
        ballView?.let { applyBallAppearance(it, normalBallColor) }
        ballView?.visibility = View.VISIBLE
        val paths = longCapturePaths.distinct().toList()
        AppLog.info(
            this,
            "native.long_capture.completed",
            mapOf(
                "captured_frame_count" to longCapturePaths.size,
                "distinct_frame_count" to paths.size
            )
        )
        longCapturePaths.clear()
        if (paths.isNotEmpty()) deliverScreenshots(paths)
    }

    private fun deliverScreenshots(paths: List<String>) {
        AppLog.info(this, "native.screenshots.deliver", mapOf("frame_count" to paths.size))
        val intent = Intent(this, MainActivity::class.java).apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
            putStringArrayListExtra(EXTRA_SCREENSHOT_PATHS, ArrayList(paths))
            if (paths.size == 1) putExtra(EXTRA_SCREENSHOT_PATH, paths.first())
        }
        startActivity(intent)
    }

    private fun dp(value: Int): Int = (value * resources.displayMetrics.density).toInt()

    private fun screenWidth(): Int = screenSize().widthPixels

    private fun screenHeight(): Int = screenSize().heightPixels

    @Suppress("DEPRECATION")
    private fun screenSize(): DisplayMetrics {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            val metrics = windowManager.currentWindowMetrics
            DisplayMetrics().apply {
                widthPixels = metrics.bounds.width()
                heightPixels = metrics.bounds.height()
            }
        } else {
            DisplayMetrics().also { windowManager.defaultDisplay.getMetrics(it) }
        }
    }
}
