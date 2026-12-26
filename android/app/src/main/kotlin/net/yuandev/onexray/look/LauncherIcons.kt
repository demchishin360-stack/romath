package net.yuandev.onexray.look

import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.ShortcutInfo
import android.content.pm.ShortcutManager
import com.elvishew.xlog.XLog
import net.yuandev.onexray.AppActivity

/**
 * One launcher alias per ready look. The default alias keeps the component name
 * of older versions, so icons already on the home screen survive an update.
 */
object LauncherIcons {
    private const val PACKAGE = "net.yuandev.onexray"
    private const val DEFAULT = "classic"
    private const val STORE = "launcher_icon"
    private const val WANTED = "wanted"

    val aliases = mapOf(
        DEFAULT to "$PACKAGE.MainActivity",
        "neon" to "$PACKAGE.icon.Neon",
        "space" to "$PACKAGE.icon.Space",
        "love" to "$PACKAGE.icon.Love",
        "ocean" to "$PACKAGE.icon.Ocean",
        "sunset" to "$PACKAGE.icon.Sunset",
        "garden" to "$PACKAGE.icon.Garden",
    )

    fun want(context: Context, name: String) {
        if (name !in aliases) return
        store(context).edit().putString(WANTED, name).apply()
    }

    /** Called with the app out of sight: some launchers reload at this point. */
    fun apply(context: Context) {
        val name = store(context).getString(WANTED, null) ?: return
        if (isShown(context, name)) return
        try {
            show(context, name)
        } catch (error: Exception) {
            XLog.e("Change launcher icon failed", error)
        }
    }

    fun isShown(context: Context, name: String): Boolean =
        when (context.packageManager.getComponentEnabledSetting(component(context, name))) {
            PackageManager.COMPONENT_ENABLED_STATE_ENABLED -> true
            PackageManager.COMPONENT_ENABLED_STATE_DEFAULT -> name == DEFAULT
            else -> false
        }

    private fun show(context: Context, name: String) {
        // The new icon first: the app must never be without one.
        setEnabled(context, name, true)
        moveShortcuts(context, component(context, name))
        for (other in aliases.keys) {
            if (other != name && isShown(context, other)) setEnabled(context, other, false)
        }
    }

    /** Shortcuts belong to a launcher entry and vanish together with it. */
    private fun moveShortcuts(context: Context, owner: ComponentName) {
        try {
            val manager = context.getSystemService(ShortcutManager::class.java) ?: return
            manager.updateShortcuts(manager.dynamicShortcuts.map { shortcut ->
                ShortcutInfo.Builder(context, shortcut.id)
                    .setActivity(owner)
                    .apply {
                        shortcut.intent?.let {
                            setIntent(Intent(it).setClass(context, AppActivity::class.java))
                        }
                    }
                    .build()
            })
        } catch (error: RuntimeException) {
            // The app publishes them again on its next start.
            XLog.w("Move launcher shortcuts failed", error)
        }
    }

    private fun setEnabled(context: Context, name: String, enabled: Boolean) =
        context.packageManager.setComponentEnabledSetting(
            component(context, name),
            if (enabled) PackageManager.COMPONENT_ENABLED_STATE_ENABLED
            else PackageManager.COMPONENT_ENABLED_STATE_DISABLED,
            PackageManager.DONT_KILL_APP,
        )

    private fun component(context: Context, name: String) =
        ComponentName(context.packageName, aliases.getValue(name))

    private fun store(context: Context) = context.getSharedPreferences(STORE, Context.MODE_PRIVATE)
}
