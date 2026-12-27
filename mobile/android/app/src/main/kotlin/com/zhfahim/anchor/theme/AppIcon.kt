package com.zhfahim.anchor.theme

import android.app.Activity
import android.app.ActivityManager
import android.content.ComponentName
import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import com.zhfahim.anchor.R

/** The home screen icons, each with an activity-alias in the manifest. */
enum class AppIcon(private val alias: String, private val splash: Int) {
    // The alias has the name the app had before there was a choice, so icons
    // already on the home screen stay there.
    WALLPAPER("MainActivity", R.style.LaunchTheme),
    BLUE("BlueIcon", R.style.LaunchTheme_Blue),
    ORIGINAL("OriginalIcon", R.style.LaunchTheme_Original);

    /** The splash screen changes at once, the icon when the app is left. */
    fun useFor(activity: Activity) {
        preferences(activity).edit().putString(CHOSEN, name).apply()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            activity.splashScreen.setSplashScreenTheme(splash)
        }
    }

    private fun component(context: Context) = ComponentName(context.packageName, "$NAMESPACE.$alias")

    private fun isShown(context: Context): Boolean =
        when (context.packageManager.getComponentEnabledSetting(component(context))) {
            PackageManager.COMPONENT_ENABLED_STATE_ENABLED -> true
            PackageManager.COMPONENT_ENABLED_STATE_DEFAULT -> this == WALLPAPER
            else -> false
        }

    private fun show(context: Context, isShown: Boolean) = context.packageManager.setComponentEnabledSetting(
        component(context),
        if (isShown) PackageManager.COMPONENT_ENABLED_STATE_ENABLED else PackageManager.COMPONENT_ENABLED_STATE_DISABLED,
        PackageManager.DONT_KILL_APP,
    )

    companion object {
        private const val NAMESPACE = "com.zhfahim.anchor"
        private const val CHOSEN = "chosen"

        fun named(name: String?): AppIcon? = entries.firstOrNull { it.name.equals(name, ignoreCase = true) }

        fun applyChosen(activity: Activity) {
            val chosen = named(preferences(activity).getString(CHOSEN, null)) ?: return
            if (chosen.isShown(activity) || hasScreenOnTop(activity)) return
            chosen.show(activity, isShown = true)
            entries.filter { it != chosen }.forEach { it.show(activity, isShown = false) }
        }

        // A file picker or the camera, which hands its result back to the app.
        private fun hasScreenOnTop(activity: Activity): Boolean {
            val manager = activity.getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager
            return manager.appTasks.any { it.taskInfo.numActivities > 1 }
        }

        private fun preferences(context: Context) =
            context.getSharedPreferences("app_icon", Context.MODE_PRIVATE)
    }
}
