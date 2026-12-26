package com.zhfahim.anchor.theme

import android.content.Context
import android.os.Build
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/** Reads the accent color Android 12 and later take from the wallpaper. */
class WallpaperColorPlugin : FlutterPlugin, MethodChannel.MethodCallHandler {

    private lateinit var channel: MethodChannel
    private lateinit var context: Context

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        context = binding.applicationContext
        channel = MethodChannel(binding.binaryMessenger, CHANNEL)
        channel.setMethodCallHandler(this)
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel.setMethodCallHandler(null)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        if (call.method != "accent") return result.notImplemented()
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return result.success(null)
        result.success(context.getColor(android.R.color.system_accent1_500))
    }

    private companion object {
        const val CHANNEL = "anchor/wallpaper_color"
    }
}
