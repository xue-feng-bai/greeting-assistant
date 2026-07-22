package dev.feng.greeting.greeting_assistant

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.media.projection.MediaProjectionConfig
import android.media.projection.MediaProjectionManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * 主 Activity：承载 Flutter，同时提供悬浮球相关的 MethodChannel：
 * - checkOverlayPermission / requestOverlayPermission：悬浮窗权限
 * - startFloatingBall / stopFloatingBall / isFloatingBallRunning：悬浮球服务
 * - onScreenshot（native -> Flutter）：悬浮球截屏完成，携带图片路径
 * - consumePendingScreenshot：冷启动时暂存的截图路径
 */
class MainActivity : FlutterActivity() {
    companion object {
        private const val CHANNEL = "dev.feng.greeting/floating_ball"
        private const val REQUEST_PROJECTION = 4001

        @Volatile
        var isVisible: Boolean = false
            private set
    }

    private var methodChannel: MethodChannel? = null
    private var pendingStartResult: MethodChannel.Result? = null
    private var pendingScreenshotPaths: List<String> = emptyList()

    override fun onCreate(savedInstanceState: Bundle?) {
        AppLog.installCrashHandler(this)
        @Suppress("DEPRECATION")
        val packageInfo = packageManager.getPackageInfo(packageName, 0)
        @Suppress("DEPRECATION")
        val versionCode = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            packageInfo.longVersionCode
        } else {
            packageInfo.versionCode.toLong()
        }
        AppLog.info(
            this,
            "native.activity.create",
            mapOf(
                "version_name" to packageInfo.versionName,
                "version_code" to versionCode,
                "sdk_int" to Build.VERSION.SDK_INT
            )
        )
        super.onCreate(savedInstanceState)
    }

    override fun onResume() {
        super.onResume()
        AppLog.info(this, "native.activity.resume")
        isVisible = true
        FloatingBallService.setHostAppVisible(true)
    }

    override fun onPause() {
        AppLog.info(this, "native.activity.pause")
        isVisible = false
        FloatingBallService.setHostAppVisible(false)
        super.onPause()
    }

    /** MediaProjection 截屏授权结果回调（FlutterActivity 非 ComponentActivity，用传统方式）。 */
    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != REQUEST_PROJECTION) return
        val pending = pendingStartResult
        pendingStartResult = null
        if (pending == null) {
            AppLog.warn(this, "native.projection.result_without_pending")
            return
        }
        if (resultCode == Activity.RESULT_OK && data != null) {
            AppLog.info(this, "native.projection.permission_granted")
            FloatingBallService.start(this, resultCode, data)
            pending.success(true)
        } else {
            // 用户在系统弹窗中取消了截屏授权
            AppLog.warn(this, "native.projection.permission_denied")
            pending.success(false)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        AppLog.info(this, "native.flutter_engine.configured")
        methodChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
        methodChannel?.setMethodCallHandler { call, result ->
            AppLog.info(this, "native.method_channel.call", mapOf("method" to call.method))
            when (call.method) {
                "checkOverlayPermission" ->
                    result.success(Settings.canDrawOverlays(this))

                "requestOverlayPermission" -> {
                    startActivity(
                        Intent(
                            Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                            Uri.parse("package:$packageName")
                        )
                    )
                    result.success(null)
                }

                "startFloatingBall" -> startFloatingBall(result)

                "stopFloatingBall" -> {
                    FloatingBallService.stop(this)
                    result.success(null)
                }

                "isFloatingBallRunning" ->
                    result.success(FloatingBallService.isRunning)

                "consumePendingScreenshots" -> {
                    result.success(pendingScreenshotPaths)
                    pendingScreenshotPaths = emptyList()
                }

                else -> result.notImplemented()
            }
        }
        // 冷启动：服务已把截图路径放在启动 intent 里
        intent?.let { handleCaptureIntent(it) }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        handleCaptureIntent(intent)
    }

    /** 处理悬浮球服务发来的截图路径，转发给 Flutter 侧。 */
    private fun handleCaptureIntent(intent: Intent) {
        val paths = intent.getStringArrayListExtra(
            FloatingBallService.EXTRA_SCREENSHOT_PATHS
        )?.toList() ?: intent.getStringExtra(
            FloatingBallService.EXTRA_SCREENSHOT_PATH
        )?.let(::listOf) ?: return
        AppLog.info(
            this,
            "native.capture_intent.received",
            mapOf("frame_count" to paths.size, "channel_ready" to (methodChannel != null))
        )
        intent.removeExtra(FloatingBallService.EXTRA_SCREENSHOT_PATH)
        intent.removeExtra(FloatingBallService.EXTRA_SCREENSHOT_PATHS)
        val channel = methodChannel
        if (channel != null) {
            channel.invokeMethod("onScreenshots", paths)
        } else {
            pendingScreenshotPaths = paths
        }
    }

    /** 开启悬浮球：先查悬浮窗权限，再弹 MediaProjection 截屏授权。 */
    private fun startFloatingBall(result: MethodChannel.Result) {
        if (!Settings.canDrawOverlays(this)) {
            AppLog.warn(this, "native.floating_ball.start_rejected", mapOf("reason" to "no_overlay_permission"))
            result.error("NO_OVERLAY_PERMISSION", "未授予悬浮窗权限", null)
            return
        }
        if (FloatingBallService.isRunning) {
            AppLog.info(this, "native.floating_ball.already_running")
            result.success(true)
            return
        }
        pendingStartResult = result
        AppLog.info(this, "native.projection.permission_requested", mapOf("sdk_int" to Build.VERSION.SDK_INT))
        val mpm = getSystemService(Context.MEDIA_PROJECTION_SERVICE) as MediaProjectionManager
        if (Build.VERSION.SDK_INT >= 34) {
            // API 34+：MediaProjectionConfig 让授权弹窗默认选中「整个屏幕」，
            // 用户只需点一次确认（确认动作由系统强制，无法省略）。
            val config = MediaProjectionConfig.createConfigForDefaultDisplay()
            startActivityForResult(mpm.createScreenCaptureIntent(config), REQUEST_PROJECTION)
        } else {
            @Suppress("DEPRECATION")
            startActivityForResult(mpm.createScreenCaptureIntent(), REQUEST_PROJECTION)
        }
    }
}
