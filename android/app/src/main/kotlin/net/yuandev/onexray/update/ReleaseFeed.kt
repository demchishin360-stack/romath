package net.yuandev.onexray.update

import org.json.JSONObject

/** The newest published version, as described by GitHub's release API. */
data class Release(val version: String, val highlights: List<String>)

/** Reads only what the notification needs; the app verifies packages itself. */
object ReleaseFeed {
    /** Null while the release still lacks the signed feed or this device's package. */
    fun parse(json: String, packageName: String): Release? {
        val root = JSONObject(json)
        val version = root.optString("tag_name").removePrefix("v").removePrefix("V")
        if (numbers(version) == null) return null
        val assets = root.optJSONArray("assets") ?: return null
        val names = (0 until assets.length()).mapNotNull { assets.optJSONObject(it)?.optString("name") }
        if ("appcast.xml" !in names || packageName !in names) return null
        return Release(version, highlights(root.optString("body")))
    }

    fun isNewer(candidate: String, installed: String): Boolean {
        val left = numbers(candidate) ?: return false
        val right = numbers(installed) ?: return false
        for (index in 0 until 3) {
            if (left[index] != right[index]) return left[index] > right[index]
        }
        return false
    }

    /** Titles of the first list in the notes, for example "Map" from "- **Map**: ...". */
    fun highlights(notes: String): List<String> {
        val items = mutableListOf<String>()
        for (raw in notes.lines()) {
            val line = raw.trim()
            if (line.startsWith("#") && items.isNotEmpty()) break
            if (!line.startsWith("- ") && !line.startsWith("* ")) continue
            val title = line.drop(2)
                .replace("**", "")
                .replace("`", "")
                .split(": ", " - ", " — ", limit = 2)
                .first()
                .trim()
                .trimEnd('.', ':')
            if (title.isNotEmpty()) items += title
        }
        return items
    }

    private fun numbers(version: String): List<Int>? {
        val parts = version.split('.')
        if (parts.size != 3) return null
        val values = parts.mapNotNull(String::toIntOrNull)
        return values.takeIf { it.size == 3 && it.all { number -> number >= 0 } }
    }
}
