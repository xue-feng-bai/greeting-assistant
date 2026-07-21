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
import android.widget.TextView
import androidx.core.app.NotificationCompat
import java.io.File
import java.io.FileOutputStream

/**
 * 悬浮球前台服务：
 * - WindowManager 添加可拖动悬浮球，显示在其他 App 上层
 * - 点击悬浮球 -> 短暂隐藏自身 -> MediaProjection + VirtualDisplay + ImageReader 截一帧
 * - 截图保存为 PNG 后唤起 MainActivity，把路径交给 Flutter 侧走 OCR 流程
 * - 常驻通知含「关闭悬浮球」动作
 *
 * 注意：MediaProjection 授权 token 仅在本次服务存活期间有效（系统限制），
 * App 重启后需重新弹一次系统授权。
 */
class FloatingBallService : Service() {

    companion object {
        const val EXTRA_RESULT_CODE = "extra_result_code"
        const val EXTRA_RESULT_DATA = "extra_result_data"
        const val EXTRA_SCREENSHOT_PATH = "screenshot_path"
        const val ACTION_STOP = "dev.feng.greeting.action.STOP_FLOATING_BALL"

        /** 服务是否存活（进程内标记，供 MainActivity 查询）。 */
        @Volatile
        var isRunning = false
            private set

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
    private var ballView: View? = null
    private var ballParams: WindowManager.LayoutParams? = null

    private var mediaProjection: MediaProjection? = null
    private val mainHandler = Handler(Looper.getMainLooper())
    private var captureThread: HandlerThread? = null
    private var captureHandler: Handler? = null

    @Volatile
    private var isCapturing = false

    private val ballSizePx: Int by lazy { dp(52) }

    // ---------- 生命周期 ----------

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == ACTION_STOP) {
            shutdown()
            return START_NOT_STICKY
        }
        if (isRunning) return START_STICKY

        val resultCode = intent?.getIntExtra(EXTRA_RESULT_CODE, 0) ?: 0
        @Suppress("DEPRECATION")
        val resultData = intent?.getParcelableExtra<Intent>(EXTRA_RESULT_DATA)
        if (resultData == null) {
            shutdown()
            return START_NOT_STICKY
        }

        // Android 14+：必须先以前台服务类型 startForeground，再创建 MediaProjection
        startForegroundWithNotification()

        val mpm = getSystemService(Context.MEDIA_PROJECTION_SERVICE) as MediaProjectionManager
        val projection = mpm.getMediaProjection(resultCode, resultData)
        if (projection == null) {
            shutdown()
            return START_NOT_STICKY
        }
        mediaProjection = projection
        // API 34+ 要求注册回调；系统回收授权时及时清理
        projection.registerCallback(object : MediaProjection.Callback() {
            override fun onStop() {
                mainHandler.post { shutdown() }
            }
        }, mainHandler)

        windowManager = getSystemService(Context.WINDOW_SERVICE) as WindowManager
        captureThread = HandlerThread("screenshot").also { it.start() }
        captureHandler = Handler(captureThread!!.looper)

        addBallView()
        isRunning = true
        return START_STICKY
    }

    override fun onDestroy() {
        cleanup()
        super.onDestroy()
    }

    private fun shutdown() {
        stopSelf()
        cleanup()
    }

    private fun cleanup() {
        isRunning = false
        isCapturing = false
        ballView?.let { runCatching { windowManager.removeView(it) } }
        ballView = null
        runCatching { mediaProjection?.stop() }
        mediaProjection = null
        captureThread?.quitSafely()
        captureThread = null
        captureHandler = null
        stopForeground(STOP_FOREGROUND_REMOVE)
    }

    // ---------- 前台服务通知 ----------

    private fun startForegroundWithNotification() {
        val channelId = "floating_ball"
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        nm.createNotificationChannel(
            NotificationChannel(channelId, "悬浮球", NotificationManager.IMPORTANCE_LOW)
        )

        val contentIntent = PendingIntent.getActivity(
            this, 0,
            Intent(this, MainActivity::class.java),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )
        val stopIntent = PendingIntent.getService(
            this, 1,
            Intent(this, FloatingBallService::class.java).setAction(ACTION_STOP),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )

        val notification: Notification = NotificationCompat.Builder(this, channelId)
            .setSmallIcon(android.R.drawable.ic_menu_camera)
            .setContentTitle("打招呼助手悬浮球已开启")
            .setContentText("在招聘 App 内点击悬浮球即可截屏识别岗位")
            .setContentIntent(contentIntent)
            .addAction(0, "关闭悬浮球", stopIntent)
            .setOngoing(true)
            .build()

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            startForeground(
                1001, notification,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PROJECTION
            )
        } else {
            startForeground(1001, notification)
        }
    }

    // ---------- 悬浮球视图 ----------

    private fun addBallView() {
        val size = ballSizePx
        val params = WindowManager.LayoutParams(
            size, size,
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS,
            PixelFormat.TRANSLUCENT
        ).apply {
            gravity = Gravity.TOP or Gravity.START
            x = screenWidth() - size
            y = screenHeight() / 3
        }

        val ball = FrameLayout(this).apply {
            background = GradientDrawable().apply {
                shape = GradientDrawable.OVAL
                setColor(0xB32E6FF2.toInt()) // 半透明品牌蓝
                setStroke(dp(1), 0x80FFFFFF.toInt())
            }
            elevation = dp(4).toFloat()
            addView(TextView(context).apply {
                text = "招呼"
                textSize = 15f
                setTextColor(Color.WHITE)
                layoutParams = FrameLayout.LayoutParams(
                    FrameLayout.LayoutParams.WRAP_CONTENT,
                    FrameLayout.LayoutParams.WRAP_CONTENT,
                    Gravity.CENTER
                )
            })
        }

        attachTouchListener(ball, params)
        windowManager.addView(ball, params)
        ballView = ball
        ballParams = params
    }

    /** 拖动 + 松手吸附左右边缘 + 区分点击与拖动。 */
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
                    if (!dragging &&
                        kotlin.math.abs(dx) < touchSlop &&
                        kotlin.math.abs(dy) < touchSlop
                    ) {
                        return@setOnTouchListener true
                    }
                    dragging = true
                    params.x = startX + dx
                    params.y = (startY + dy).coerceIn(0, screenHeight() - view.height)
                    runCatching { windowManager.updateViewLayout(view, params) }
                    true
                }

                MotionEvent.ACTION_UP -> {
                    if (!dragging) {
                        onBallClicked()
                    } else {
                        snapToEdge(view, params)
                    }
                    true
                }

                else -> false
            }
        }
    }

    /** 松手后动画吸附到最近的左右边缘。 */
    private fun snapToEdge(view: View, params: WindowManager.LayoutParams) {
        val targetX = if (params.x + view.width / 2 < screenWidth() / 2) {
            0
        } else {
            screenWidth() - view.width
        }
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

    // ---------- 截屏 ----------

    private fun onBallClicked() {
        if (isCapturing) return
        val projection = mediaProjection ?: return
        isCapturing = true

        // 防误触：先隐藏悬浮球，等一帧让系统合成器刷新，避免拍到悬浮球自己
        ballView?.visibility = View.GONE
        mainHandler.postDelayed({
            doCapture(projection)
        }, 200)
        // 兜底：3 秒内没取到帧则恢复悬浮球
        mainHandler.postDelayed({
            if (isCapturing) {
                isCapturing = false
                ballView?.visibility = View.VISIBLE
            }
        }, 3000)
    }

    private fun doCapture(projection: MediaProjection) {
        val width = screenWidth()
        val height = screenHeight()
        val dpi = resources.displayMetrics.densityDpi
        val handler = captureHandler ?: mainHandler

        val reader = ImageReader.newInstance(width, height, PixelFormat.RGBA_8888, 2)
        var display: VirtualDisplay? = null
        var finished = false

        fun finish(path: String?) {
            if (finished) return
            finished = true
            runCatching { display?.release() }
            runCatching { reader.close() }
            mainHandler.post {
                isCapturing = false
                ballView?.visibility = View.VISIBLE
                if (path != null) deliverScreenshot(path)
            }
        }

        reader.setOnImageAvailableListener({ r ->
            val image = r.acquireLatestImage()
            if (image == null) {
                finish(null)
                return@setOnImageAvailableListener
            }
            try {
                val plane = image.planes[0]
                val buffer = plane.buffer
                val pixelStride = plane.pixelStride
                val rowStride = plane.rowStride
                val rowPadding = rowStride - pixelStride * width
                val padded = Bitmap.createBitmap(
                    width + rowPadding / pixelStride, height, Bitmap.Config.ARGB_8888
                )
                padded.copyPixelsFromBuffer(buffer)
                val bitmap = Bitmap.createBitmap(padded, 0, 0, width, height)
                image.close()

                val dir = File(filesDir, "captures").apply { mkdirs() }
                val file = File(dir, "shot_${System.currentTimeMillis()}.png")
                FileOutputStream(file).use { out ->
                    bitmap.compress(Bitmap.CompressFormat.PNG, 100, out)
                }
                padded.recycle()
                bitmap.recycle()
                finish(file.absolutePath)
            } catch (e: Exception) {
                runCatching { image.close() }
                finish(null)
            }
        }, handler)

        display = projection.createVirtualDisplay(
            "greeting_capture",
            width, height, dpi,
            DisplayManager.VIRTUAL_DISPLAY_FLAG_AUTO_MIRROR,
            reader.surface, null, handler
        )
    }

    /** 截图完成：唤起 MainActivity 并把路径交给 Flutter（复用分享图片入口）。 */
    private fun deliverScreenshot(path: String) {
        val intent = Intent(this, MainActivity::class.java).apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
            putExtra(EXTRA_SCREENSHOT_PATH, path)
        }
        startActivity(intent)
    }

    // ---------- 工具 ----------

    private fun dp(value: Int): Int =
        (value * resources.displayMetrics.density).toInt()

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
            DisplayMetrics().also {
                windowManager.defaultDisplay.getMetrics(it)
            }
        }
    }
}
