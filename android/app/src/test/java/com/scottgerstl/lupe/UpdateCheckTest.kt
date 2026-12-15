package com.scottgerstl.lupe

import android.content.SharedPreferences
import com.scottgerstl.lupe.core.AppRelease
import com.scottgerstl.lupe.core.UpdateCheck
import com.scottgerstl.lupe.core.isNewer
import com.scottgerstl.lupe.core.newerAndroidRelease
import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

/** The once-a-day check for a newer Lupe for Android (2026-12-15). */
class UpdateCheckTest {
    private fun release(tag: String, draft: Boolean = false, pre: Boolean = false) =
        """{"tag_name":"$tag","draft":$draft,"prerelease":$pre,"html_url":"https://github.com/sgerstl/fm1-ipad/releases/tag/$tag"}"""

    private val list = "[" + listOf(
        release("lupe-firmware-5"), release("lupe-android-0.5.0"), release("lupe-android-0.6.0", draft = true),
        release("lupe-android-0.7.0", pre = true), release("lupe-android-0.4.0"), release("lupe-android-0.10.0-beta"),
    ).joinToString(",") + "]"

    @Test fun versionsCompareAsNumbers() {
        assertTrue(isNewer("0.10.0", "0.9.1"))
        assertTrue(isNewer("0.4.1", "0.4.0"))
        assertFalse(isNewer("0.4", "0.4.0"))
        assertFalse(isNewer("0.3.0", "0.4.0"))
        assertFalse(isNewer("junk", "0.4.0"))
    }

    @Test fun theNewestPublishedAndroidReleaseIsPicked() {
        // the firmware tag, the draft, the pre-release and a tag that isn't a plain version don't count
        assertEquals(AppRelease("0.5.0", "https://github.com/sgerstl/fm1-ipad/releases/tag/lupe-android-0.5.0"), newerAndroidRelease(list, "0.4.0"))
        assertNull(newerAndroidRelease(list, "0.5.0"))
        assertNull(newerAndroidRelease("not json", "0.4.0"))
        assertNull(newerAndroidRelease("""{"message":"API rate limit exceeded"}""", "0.4.0"))
    }

    @Test fun onceADayAndNotAgainAfterItsHandled() = runBlocking {
        var t = 1_000_000_000L
        val prefs = MemoryPrefs()
        val c = UpdateCheck(prefs) { t }
        assertEquals("0.5.0", c.run("0.4.0") { list }?.version)
        assertNull(c.run("0.4.0") { list })                       // within the day: not asked again
        t += UpdateCheck.DAY_MS
        c.handled("0.5.0")
        assertNull(c.run("0.4.0") { list })                       // dismissed: not offered again
        t += UpdateCheck.DAY_MS
        assertNull(c.run("0.4.0") { null })                       // offline: nothing, and the day isn't used up
        assertTrue(c.due())
        c.setEnabled(false)
        assertFalse(c.due())
    }
}

/** A SharedPreferences in memory, for the JVM tests. */
private class MemoryPrefs : SharedPreferences {
    val m = mutableMapOf<String, Any?>()
    override fun getAll() = m
    override fun getString(k: String, d: String?) = m[k] as String? ?: d
    override fun getStringSet(k: String, d: MutableSet<String>?) = d
    override fun getInt(k: String, d: Int) = m[k] as Int? ?: d
    override fun getLong(k: String, d: Long) = m[k] as Long? ?: d
    override fun getFloat(k: String, d: Float) = m[k] as Float? ?: d
    override fun getBoolean(k: String, d: Boolean) = m[k] as Boolean? ?: d
    override fun contains(k: String) = k in m
    override fun registerOnSharedPreferenceChangeListener(l: SharedPreferences.OnSharedPreferenceChangeListener?) {}
    override fun unregisterOnSharedPreferenceChangeListener(l: SharedPreferences.OnSharedPreferenceChangeListener?) {}
    override fun edit(): SharedPreferences.Editor = object : SharedPreferences.Editor {
        override fun putString(k: String, v: String?) = apply { m[k] = v }
        override fun putStringSet(k: String, v: MutableSet<String>?) = apply { m[k] = v }
        override fun putInt(k: String, v: Int) = apply { m[k] = v }
        override fun putLong(k: String, v: Long) = apply { m[k] = v }
        override fun putFloat(k: String, v: Float) = apply { m[k] = v }
        override fun putBoolean(k: String, v: Boolean) = apply { m[k] = v }
        override fun remove(k: String) = apply { m.remove(k) }
        override fun clear() = apply { m.clear() }
        override fun commit() = true
        override fun apply() {}
    }
}
