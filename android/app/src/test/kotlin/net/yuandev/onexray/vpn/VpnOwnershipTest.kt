package net.yuandev.onexray.vpn

import android.app.ActivityManager
import android.app.Application
import android.content.ComponentName
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34], application = Application::class)
class VpnOwnershipTest {
    private val context = RuntimeEnvironment.getApplication()

    private fun running(vararg services: ComponentName) {
        shadowOf(context.getSystemService(ActivityManager::class.java)).setServices(
            services.map { component ->
                ActivityManager.RunningServiceInfo().apply { service = component }
            },
        )
    }

    @Test fun anotherVpnIsNeverReportedAsOurs() {
        running()
        assertFalse(VpnController.isOwnServiceRunning(context))
        assertFalse(VpnController.readVpnRunning(context))
        running(
            ComponentName("llc.itdev.incy", OneVpnService::class.java.name),
            ComponentName(context, "net.yuandev.onexray.tile.OneQuickSettingsTileService"),
        )
        assertFalse(VpnController.isOwnServiceRunning(context))
        assertFalse(VpnController.readVpnRunning(context))
    }

    @Test fun ourOwnServiceIsRecognized() {
        running(ComponentName(context, OneVpnService::class.java))
        assertTrue(VpnController.isOwnServiceRunning(context))
    }
}
