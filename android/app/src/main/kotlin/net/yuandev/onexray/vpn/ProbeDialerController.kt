package net.yuandev.onexray.vpn

import android.net.VpnService
import libXray.DialerController

/**
 * Sends latency probes from the App process around our own active tunnel.
 * Otherwise a probe reaches its server through that same server and times out.
 *
 * Android accepts this from any process of the VPN owner. While no VPN or
 * another app's VPN is active the request is refused, and the probe must still
 * use the normal route instead of failing.
 */
class ProbeDialerController(
    private val protect: (Int) -> Boolean = { VpnService().protect(it) },
) : DialerController {
    override fun protectFd(fd: Long): Boolean {
        try { protect(fd.toInt()) } catch (_: Exception) { }
        return true
    }
}
