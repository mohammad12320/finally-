package com.anjezli.anjezli_app

import android.content.ComponentName
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Switches the launcher name to match the app language. The switch is applied
 * when the user leaves the app, because Android may close a running app whose
 * launcher alias is disabled.
 */
class MainActivity : FlutterActivity() {
    private var openedAnotherScreen = false

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "anjezli/launcher")
            .setMethodCallHandler { call, result ->
                if (call.method == "setLanguage") {
                    getSharedPreferences("launcher", MODE_PRIVATE).edit()
                        .putString("language", call.arguments as? String ?: "ar")
                        .apply()
                    result.success(null)
                } else {
                    result.notImplemented()
                }
            }
    }

    // Do not switch while a screen such as Google sign-in is open on top.
    @Suppress("OVERRIDE_DEPRECATION", "DEPRECATION")
    override fun startActivityForResult(intent: Intent, requestCode: Int, options: Bundle?) {
        openedAnotherScreen = true
        super.startActivityForResult(intent, requestCode, options)
    }

    override fun onResume() {
        super.onResume()
        openedAnotherScreen = false
    }

    override fun onStop() {
        super.onStop()
        if (!openedAnotherScreen && !isChangingConfigurations) applyLauncherName()
    }

    private fun applyLauncherName() {
        val english = getSharedPreferences("launcher", MODE_PRIVATE)
            .getString("language", "ar") == "en"
        val wanted = if (english) "LauncherEn" else "LauncherAr"
        val other = if (english) "LauncherAr" else "LauncherEn"
        // Enable first, so the app always has a launcher icon.
        setEnabled(wanted, PackageManager.COMPONENT_ENABLED_STATE_ENABLED)
        setEnabled(other, PackageManager.COMPONENT_ENABLED_STATE_DISABLED)
    }

    private fun setEnabled(alias: String, state: Int) {
        val component = ComponentName(this, "com.anjezli.anjezli_app.$alias")
        if (packageManager.getComponentEnabledSetting(component) != state) {
            packageManager.setComponentEnabledSetting(component, state, PackageManager.DONT_KILL_APP)
        }
    }
}
