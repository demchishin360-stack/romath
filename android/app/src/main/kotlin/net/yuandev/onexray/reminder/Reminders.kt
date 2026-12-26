package net.yuandev.onexray.reminder

import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.booleanOrNull
import kotlinx.serialization.json.doubleOrNull
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.longOrNull
import java.time.LocalDate
import kotlin.math.ceil

/** Decides what to say. Written by lib/service/journal/reminders.dart. */
class Reminders private constructor(private val root: JsonObject) {
    data class Due(val kind: Kind, val key: String, val plan: String, val days: Int = 0)
    enum class Kind { EXPIRY, TRAFFIC, MONTH }

    private fun enabled(name: String, initial: Boolean) =
        (root[name] as? JsonPrimitive)?.booleanOrNull ?: initial

    val updates get() = enabled("update", true)

    /** [sent] holds the keys of earlier notifications; stale ones are dropped. */
    fun due(
        nowSeconds: Long,
        today: LocalDate,
        sent: Set<String>,
        monthHasData: (LocalDate) -> Boolean,
    ): Pair<List<Due>, Set<String>> {
        val result = mutableListOf<Due>()
        val live = mutableSetOf<String>()
        fun offer(due: Due) {
            live += due.key
            if (due.key !in sent) result += due
        }
        for (item in root["plans"] as? JsonArray ?: JsonArray(emptyList())) {
            val plan = item as? JsonObject ?: continue
            fun value(name: String) = plan[name] as? JsonPrimitive
            val id = value("id")?.longOrNull ?: continue
            val name = value("name")?.content.orEmpty()
            val expire = value("expire")?.longOrNull
            var ended = false
            if (expire != null) {
                val days = ceil((expire - nowSeconds) / 86400.0).toInt()
                ended = days <= 0
                if (enabled("expiry", true) && days in 1..WARNING_DAYS) {
                    val stage = if (days == 1) "last" else "soon"
                    offer(Due(Kind.EXPIRY, "$stage:$id:$expire", name, days))
                    // The last day replaces the earlier note, not the other way.
                    if (days == 1) live += "soon:$id:$expire"
                }
            }
            val left = value("left")?.doubleOrNull
            if (left != null && !ended && left <= WARNING_TRAFFIC && enabled("traffic", true)) {
                offer(Due(Kind.TRAFFIC, "traffic:$id", name))
            }
        }
        val previous = today.withDayOfMonth(1).minusMonths(1)
        val monthKey = "month:${previous.toString().take(7)}"
        if (enabled("month", false) && today.dayOfMonth <= 3 && monthHasData(previous)) {
            offer(Due(Kind.MONTH, monthKey, ""))
        } else if (monthKey in sent) {
            live += monthKey
        }
        return result to sent.intersect(live)
    }

    companion object {
        private const val WARNING_DAYS = 3
        private const val WARNING_TRAFFIC = .1

        fun parse(source: String?): Reminders = Reminders(
            try {
                Json.parseToJsonElement(source ?: "{}").jsonObject
            } catch (_: Exception) {
                JsonObject(emptyMap())
            },
        )
    }
}
