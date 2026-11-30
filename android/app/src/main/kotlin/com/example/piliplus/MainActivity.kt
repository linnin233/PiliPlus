package com.example.piliplus

import android.content.pm.PackageManager
import android.content.res.Configuration
import android.os.Build
import android.os.Bundle
import android.util.Log
import android.view.KeyEvent
import android.view.WindowManager.LayoutParams
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : AudioServiceActivity() {
    private var tvChannel: MethodChannel? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        tvChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "piliplus/tv")
            .also { channel ->
                channel.setMethodCallHandler { call, result ->
                    when (call.method) {
                        "isTv" -> result.success(isTvDevice())
                        else -> result.notImplemented()
                    }
                }
            }
    }

    private fun isTvDevice(): Boolean {
        val pm = packageManager
        val uiMode = resources.configuration.uiMode and Configuration.UI_MODE_TYPE_MASK
        val isTelevision = uiMode == Configuration.UI_MODE_TYPE_TELEVISION
        val hasLeanback = pm.hasSystemFeature(PackageManager.FEATURE_LEANBACK)
        val hasTouch = pm.hasSystemFeature(PackageManager.FEATURE_TOUCHSCREEN) ||
                pm.hasSystemFeature(PackageManager.FEATURE_FAKETOUCH)
        val hasDpad = resources.configuration.navigation == Configuration.NAVIGATION_DPAD
        val isTv = isTelevision || hasLeanback || (!hasTouch && hasDpad)
        Log.i(
            "PiliPlusTv",
            "isTv=$isTv television=$isTelevision leanback=$hasLeanback touch=$hasTouch dpad=$hasDpad model=${Build.MODEL}",
        )
        return isTv
    }

    override fun onConfigurationChanged(newConfig: Configuration) {
        super.onConfigurationChanged(newConfig)
        if (AndroidHelper.isFoldable) {
            AndroidHelper.ToDart.onConfigurationChanged?.run()
        }
    }

    /**
     * Some TV firmwares do not route the remote's BACK key through
     * Activity.onBackPressed anymore, so Flutter never receives popRoute().
     * Dispatch it to the Flutter navigation channel explicitly.
     */
    override fun dispatchKeyEvent(event: KeyEvent): Boolean {
        if (event.keyCode == KeyEvent.KEYCODE_BACK) {
            if (event.action == KeyEvent.ACTION_UP) {
                Log.i("PiliPlusTv", "back -> dart")
                tvChannel?.invokeMethod("back", null)
            }
            return true
        }
        return super.dispatchKeyEvent(event)
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            window.attributes.layoutInDisplayCutoutMode =
                LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES
        }
    }

    override fun onUserLeaveHint() {
        super.onUserLeaveHint()
        AndroidHelper.ToDart.onUserLeaveHint?.run()
    }

    override fun onPictureInPictureModeChanged(isInPictureInPictureMode: Boolean, newConfig: Configuration?) {
        super.onPictureInPictureModeChanged(isInPictureInPictureMode, newConfig)
        AndroidHelper.isPipMode = isInPictureInPictureMode
    }
}
