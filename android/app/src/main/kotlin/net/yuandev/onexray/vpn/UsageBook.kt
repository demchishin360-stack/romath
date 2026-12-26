package net.yuandev.onexray.vpn

import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.jsonArray
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import kotlinx.serialization.json.long
import java.time.LocalDate

/** Seconds, upload and download per day and server. Dart reads the same file. */
class UsageBook private constructor(
    private val days: java.util.TreeMap<String, MutableMap<String, LongArray>>,
) {
    fun add(day: LocalDate, server: String, seconds: Long, upload: Long, download: Long) {
        val row = days.getOrPut(day.toString()) { mutableMapOf() }
            .getOrPut(server) { LongArray(3) }
        row[0] += seconds.coerceAtLeast(0)
        row[1] += upload.coerceAtLeast(0)
        row[2] += download.coerceAtLeast(0)
        while (days.size > KEEP_DAYS) days.pollFirstEntry()
    }

    fun encode(): String = buildJsonObject {
        put("v", JsonPrimitive(1))
        put("days", JsonObject(days.mapValues { (_, servers) ->
            JsonObject(servers.mapValues { (_, row) -> JsonArray(row.map { JsonPrimitive(it) }) })
        }))
    }.toString()

    companion object {
        private const val KEEP_DAYS = 400

        /** A damaged file starts a new book: counting must never stop the VPN. */
        fun decode(source: String?): UsageBook {
            val days = java.util.TreeMap<String, MutableMap<String, LongArray>>()
            try {
                Json.parseToJsonElement(source ?: "{}").jsonObject["days"]?.jsonObject
                    ?.forEach { (day, servers) ->
                        days[day] = servers.jsonObject.mapValuesTo(mutableMapOf()) { (_, row) ->
                            row.jsonArray.map { it.jsonPrimitive.long }.toLongArray()
                                .also { require(it.size == 3) }
                        }
                    }
            } catch (_: Exception) {
                days.clear()
            }
            return UsageBook(days)
        }

        /** Same rule as usageServerName in Dart. */
        fun serverName(metadataJson: String?): String {
            fun text(value: Any?) = (value as? JsonPrimitive)?.takeIf { it.isString }?.content
            return try {
                val metadata = Json.parseToJsonElement(metadataJson ?: "{}").jsonObject
                val entry = (metadata["entries"] as? JsonArray)?.firstOrNull() as? JsonObject
                val profile = metadata["profile"] as? JsonObject
                text(entry?.get("name")) ?: text(profile?.get("name"))
                    ?: text(metadata["rawName"]) ?: "VPN"
            } catch (_: Exception) {
                "VPN"
            }
        }
    }
}
