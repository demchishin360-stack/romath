package net.yuandev.onexray.vpn

import org.junit.Assert.assertEquals
import org.junit.Test
import java.time.LocalDate

class UsageBookTest {
    @Test
    fun addsAndRoundTrips() {
        val day = LocalDate.of(2026, 12, 26)
        val book = UsageBook.decode(null)
        book.add(day, "NL", 60, 1, 2)
        val copy = UsageBook.decode(book.encode())
        copy.add(day, "NL", 5, -9, 3)
        assertEquals("""{"v":1,"days":{"2026-12-26":{"NL":[65,1,5]}}}""", copy.encode())
        for (bad in listOf("{", "[]", """{"days":{"x":{"A":[1]}}}""")) {
            assertEquals("""{"v":1,"days":{}}""", UsageBook.decode(bad).encode())
        }
        repeat(450) { copy.add(day.plusDays(it + 1L), "NL", 1, 0, 0) }
        assertEquals(400, Regex("\"20\\d\\d-").findAll(copy.encode()).count())
    }

    @Test
    fun serverNameFollowsDart() {
        assertEquals("A", UsageBook.serverName("""{"entries":[{"id":1,"name":"A"}],"rawName":"R"}"""))
        assertEquals("P", UsageBook.serverName("""{"entries":[],"profile":{"name":"P"},"finalExit":null}"""))
        assertEquals("R", UsageBook.serverName("""{"entries":[],"rawName":"R"}"""))
        assertEquals("VPN", UsageBook.serverName("nope"))
    }
}
