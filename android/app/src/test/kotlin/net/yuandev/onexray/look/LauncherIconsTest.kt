package net.yuandev.onexray.look

import android.app.Application
import android.content.ComponentName
import android.content.Intent
import android.content.pm.PackageManager
import org.junit.Assert.assertEquals
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [29, 34], application = Application::class)
class LauncherIconsTest {
    private val context get() = RuntimeEnvironment.getApplication()

    private fun entries() = context.packageManager.queryIntentActivities(
        Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER).setPackage(context.packageName), 0,
    ).map { it.activityInfo.name }

    @Test fun updateKeepsTheOldLauncherEntry() {
        LauncherIcons.apply(context)
        assertEquals(listOf("net.yuandev.onexray.MainActivity"), entries())
    }

    @Test fun exactlyOneIconIsShownAfterEveryChoice() {
        for (name in LauncherIcons.aliases.keys.reversed() + "neon" + "neon") {
            LauncherIcons.want(context, name)
            LauncherIcons.apply(context)
            assertEquals(listOf(name), LauncherIcons.aliases.keys.filter { LauncherIcons.isShown(context, it) })
            assertEquals(listOf(LauncherIcons.aliases.getValue(name)), entries())
        }
    }

    @Test fun unknownIconIsIgnored() {
        LauncherIcons.want(context, "missing")
        LauncherIcons.apply(context)
        assertEquals(1, entries().size)
    }

    @Test fun everyEntryOpensTheApp() {
        for (alias in LauncherIcons.aliases.values) {
            val info = context.packageManager.getActivityInfo(
                ComponentName(context.packageName, alias), PackageManager.MATCH_DISABLED_COMPONENTS,
            )
            assertEquals("net.yuandev.onexray.AppActivity", info.targetActivity)
        }
    }
}
