package com.zhfahim.anchor.security

import android.app.Activity
import android.app.KeyguardManager
import android.content.Context
import android.content.Intent
import android.hardware.biometrics.BiometricManager.Authenticators.BIOMETRIC_WEAK
import android.hardware.biometrics.BiometricManager.Authenticators.DEVICE_CREDENTIAL
import android.hardware.biometrics.BiometricPrompt
import android.os.Build
import android.os.CancellationSignal
import android.view.WindowManager
import androidx.annotation.RequiresApi
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.PluginRegistry

/** Asks for the phone's own lock: a fingerprint, a face, or the PIN behind them. */
class ScreenLockPlugin :
    FlutterPlugin,
    ActivityAware,
    MethodChannel.MethodCallHandler,
    PluginRegistry.ActivityResultListener {

    private lateinit var channel: MethodChannel
    private lateinit var context: Context
    private var binding: ActivityPluginBinding? = null
    private var pending: MethodChannel.Result? = null
    private var isPrivate = false

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        context = binding.applicationContext
        channel = MethodChannel(binding.binaryMessenger, CHANNEL)
        channel.setMethodCallHandler(this)
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel.setMethodCallHandler(null)
    }

    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        this.binding = binding
        binding.addActivityResultListener(this)
        applyPrivacy(binding.activity)
    }

    override fun onDetachedFromActivity() {
        binding?.removeActivityResultListener(this)
        binding = null
        finish(false)
    }

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) =
        onAttachedToActivity(binding)

    override fun onDetachedFromActivityForConfigChanges() = onDetachedFromActivity()

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "isAvailable" -> result.success(keyguard.isDeviceSecure)
            "confirm" -> confirm(call.argument<String>("title").orEmpty(), result)
            "setPrivate" -> {
                isPrivate = call.arguments == true
                binding?.activity?.let(::applyPrivacy)
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        if (requestCode != REQUEST_CONFIRM) return false
        finish(resultCode == Activity.RESULT_OK)
        return true
    }

    private val keyguard get() = context.getSystemService(KeyguardManager::class.java)

    private fun confirm(title: String, result: MethodChannel.Result) {
        val activity = binding?.activity
        if (activity == null || pending != null || !keyguard.isDeviceSecure) return result.success(false)
        pending = result
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            showPrompt(activity, title)
        } else {
            @Suppress("DEPRECATION")
            val intent = keyguard.createConfirmDeviceCredentialIntent(title, null) ?: return finish(false)
            activity.startActivityForResult(intent, REQUEST_CONFIRM)
        }
    }

    @RequiresApi(Build.VERSION_CODES.R)
    private fun showPrompt(activity: Activity, title: String) {
        val callback = object : BiometricPrompt.AuthenticationCallback() {
            override fun onAuthenticationSucceeded(result: BiometricPrompt.AuthenticationResult?) = finish(true)

            override fun onAuthenticationError(errorCode: Int, errString: CharSequence?) = finish(false)
        }
        BiometricPrompt.Builder(activity)
            .setTitle(title)
            .setAllowedAuthenticators(BIOMETRIC_WEAK or DEVICE_CREDENTIAL)
            .setConfirmationRequired(false)
            .build()
            .authenticate(CancellationSignal(), activity.mainExecutor, callback)
    }

    private fun finish(isConfirmed: Boolean) {
        val result = pending ?: return
        pending = null
        result.success(isConfirmed)
    }

    /** Keeps an open hidden note out of screenshots and the recent apps list. */
    private fun applyPrivacy(activity: Activity) {
        if (isPrivate) {
            activity.window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        } else {
            activity.window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
        }
    }

    private companion object {
        const val CHANNEL = "anchor/screen_lock"
        const val REQUEST_CONFIRM = 7301
    }
}
