package net.yuandev.onexray.reminder

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import java.time.LocalDate

class RemindersTest {
    private val now = 1_800_000_000L
    private val today = LocalDate.of(2027, 1, 15)
    private fun plan(id: Int, days: Double?, left: Double? = null) = buildString {
        append("""{"id":$id,"name":"Plan $id"""")
        if (days != null) append(""","expire":${now + (days * 86400).toLong()}""")
        if (left != null) append(""","left":$left""")
        append("}")
    }

    @Test
    fun remindsOncePerStage() {
        val state = Reminders.parse("""{"plans":[${plan(1, 2.5)},${plan(2, 10.0)},${plan(3, -1.0, .01)}]}""")
        val (due, _) = state.due(now, today, emptySet()) { false }
        assertEquals(listOf("Plan 1" to 3), due.map { it.plan to it.days })
        val (again, kept) = state.due(now, today, setOf(due[0].key, "soon:9:9")) { false }
        assertTrue(again.isEmpty())
        assertEquals(setOf(due[0].key), kept)
        val last = Reminders.parse("""{"plans":[${plan(1, .5)}]}""").due(now, today, kept) { false }.first
        assertEquals(1, last.single().days)
    }

    @Test
    fun trafficMonthAndSwitches() {
        val low = """"plans":[${plan(1, 20.0, .05)}]"""
        assertEquals(
            Reminders.Kind.TRAFFIC,
            Reminders.parse("{$low}").due(now, today, emptySet()) { true }.first.single().kind,
        )
        assertTrue(Reminders.parse("""{"traffic":false,$low}""").due(now, today, emptySet()) { true }.first.isEmpty())
        val first = LocalDate.of(2027, 1, 1)
        val month = Reminders.parse("""{"month":true}""").due(now, first, emptySet()) {
            it == LocalDate.of(2026, 12, 1)
        }.first.single()
        assertEquals("month:2026-12", month.key)
        assertTrue(Reminders.parse("""{"month":true}""").due(now, first, emptySet()) { false }.first.isEmpty())
        assertFalse(Reminders.parse("""{"update":false}""").updates)
        assertTrue(Reminders.parse("damaged").updates)
    }
}
