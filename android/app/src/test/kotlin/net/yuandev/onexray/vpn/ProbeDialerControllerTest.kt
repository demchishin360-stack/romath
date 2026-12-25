package net.yuandev.onexray.vpn

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class ProbeDialerControllerTest {
    @Test fun probesAreProtectedButNeverBlockedByARefusal() {
        val sockets = mutableListOf<Int>()
        assertTrue(ProbeDialerController { sockets.add(it); true }.protectFd(7L))
        assertTrue(ProbeDialerController { sockets.add(it); false }.protectFd(8L))
        assertTrue(ProbeDialerController { throw SecurityException("no VPN") }.protectFd(9L))
        assertEquals(listOf(7, 8), sockets)
    }
}
