package net.yuandev.onexray.update

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class ReleaseFeedTest {
    private val apk = "Romath-android-arm64.apk"

    private fun json(tag: String = "v26.12.6", vararg assets: String) =
        """{"tag_name":"$tag","body":"## Что добавилось\n- **Карта мира**: видно страну\n- Точечный кот\n## Исправлено\n- Мелочи",
        "assets":[${assets.joinToString { "{\"name\":\"$it\"}" }}]}"""

    @Test
    fun readsVersionAndFirstListOnly() {
        val release = ReleaseFeed.parse(json(assets = arrayOf(apk, "appcast.xml")), apk)!!
        assertEquals("26.12.6", release.version)
        assertEquals(listOf("Карта мира", "Точечный кот"), release.highlights)
    }

    @Test
    fun waitsUntilEveryRequiredFileIsUploaded() {
        assertNull(ReleaseFeed.parse(json(assets = arrayOf(apk)), apk))
        assertNull(ReleaseFeed.parse(json(assets = arrayOf("appcast.xml")), apk))
        assertNull(ReleaseFeed.parse(json("nightly", apk, "appcast.xml"), apk))
    }

    @Test
    fun comparesVersionsAsNumbers() {
        assertTrue(ReleaseFeed.isNewer("26.12.10", "26.12.9"))
        assertTrue(ReleaseFeed.isNewer("27.1.0", "26.12.9"))
        assertFalse(ReleaseFeed.isNewer("26.12.5", "26.12.5"))
        assertFalse(ReleaseFeed.isNewer("26.12.4", "26.12.5"))
        assertFalse(ReleaseFeed.isNewer("broken", "26.12.5"))
    }
}
