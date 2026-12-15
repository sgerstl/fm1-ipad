package com.scottgerstl.lupe.core

import android.content.SharedPreferences
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.booleanOrNull
import kotlinx.serialization.json.contentOrNull
import kotlinx.serialization.json.jsonPrimitive
import java.net.HttpURLConnection
import java.net.URL

// Is there a newer Lupe for Android? (Scott, 2026-12-15: people running the app had no way to hear about 0.4.0 except by checking the
// repo.) Once a day at most, Lupe reads GitHub's public list of the repo's releases, takes the newest published "lupe-android-X.Y.Z", and
// compares it with the installed version. Nothing is sent but the request. No install: Android only lets the person open the APK.
// Off in Settings › Updates. A version the person dismissed isn't offered again; a newer one is.

/** A newer release: its version ("0.5.0") and its page on GitHub. */
data class AppRelease(val version: String, val url: String)

/** The releases list Lupe reads (public, no sign-in, 60 requests an hour per address: once a day is far inside it). */
const val RELEASES_API = "https://api.github.com/repos/sgerstl/fm1-ipad/releases?per_page=30"

/** "0.4.0" → [0, 4, 0]; anything that isn't numbers and dots → null. */
fun versionParts(v: String): List<Int>? =
    v.trim().removePrefix("v").split('.').map { it.toIntOrNull() ?: return null }.takeIf { it.isNotEmpty() }

/** True when [a] is a later version than [b] ("0.10.0" after "0.9.1"; "0.4" equals "0.4.0"). */
fun isNewer(a: String, b: String): Boolean {
    val x = versionParts(a) ?: return false
    val y = versionParts(b) ?: return false
    for (i in 0 until maxOf(x.size, y.size)) {
        val d = x.getOrElse(i) { 0 } - y.getOrElse(i) { 0 }
        if (d != 0) return d > 0
    }
    return false
}

/**
 * From GitHub's releases list [json], the newest published Android release that is newer than [installed], or null. Drafts, pre-releases
 * and other tags (the firmware's "lupe-firmware-N") don't count. Anything it can't read is null, never an error.
 */
fun newerAndroidRelease(json: String, installed: String): AppRelease? {
    val list = runCatching { lupeJson.parseToJsonElement(json) as? JsonArray }.getOrNull() ?: return null
    return list.mapNotNull { e ->
        val o = e as? JsonObject ?: return@mapNotNull null
        if (o["draft"]?.jsonPrimitive?.booleanOrNull == true || o["prerelease"]?.jsonPrimitive?.booleanOrNull == true) return@mapNotNull null
        val tag = o["tag_name"]?.jsonPrimitive?.contentOrNull ?: return@mapNotNull null
        if (!tag.startsWith(ANDROID_TAG)) return@mapNotNull null
        val v = tag.removePrefix(ANDROID_TAG)
        if (versionParts(v) == null) return@mapNotNull null
        AppRelease(v, o["html_url"]?.jsonPrimitive?.contentOrNull ?: "https://github.com/sgerstl/fm1-ipad/releases/tag/$tag")
    }.filter { isNewer(it.version, installed) }
        .maxWithOrNull { a, b -> if (isNewer(a.version, b.version)) 1 else if (isNewer(b.version, a.version)) -1 else 0 }
}

private const val ANDROID_TAG = "lupe-android-"

/** The check's memory and its switch, in the app's settings file. */
class UpdateCheck(private val prefs: SharedPreferences?, private val now: () -> Long = System::currentTimeMillis) {
    /** Settings › Updates › Check for updates (on unless turned off). */
    val enabled: Boolean get() = prefs?.getBoolean(ON, true) ?: true
    fun setEnabled(on: Boolean) { prefs?.edit()?.putBoolean(ON, on)?.apply() }

    /** Due when it's on and the last check was a day ago or more (or never). */
    fun due(): Boolean = enabled && now() - (prefs?.getLong(LAST, 0L) ?: 0L) >= DAY_MS

    /** The person dismissed or opened the notice for [version]: it isn't offered again. */
    fun handled(version: String) { prefs?.edit()?.putString(HANDLED, version)?.apply() }

    /** [r], unless the person already dealt with that version. */
    fun worthShowing(r: AppRelease?): AppRelease? = r?.takeIf { it.version != prefs?.getString(HANDLED, null) }

    /** One check: the list read (on the IO dispatcher, 10 s at most), the time noted, the newer release if any. Errors are null. */
    suspend fun run(installed: String, force: Boolean = false, fetch: suspend () -> String? = { readReleases() }): AppRelease? {
        if (!force && !due()) return null
        val json = fetch() ?: return null
        prefs?.edit()?.putLong(LAST, now())?.apply()
        return worthShowing(newerAndroidRelease(json, installed))
    }

    companion object {
        const val ON = "update_check_on"
        const val LAST = "update_check_last_ms"
        const val HANDLED = "update_check_handled"
        const val DAY_MS = 24L * 60 * 60 * 1000

        /** GitHub's releases list, or null on any failure (offline, a timeout, a rate limit). */
        suspend fun readReleases(): String? = withContext(Dispatchers.IO) {
            runCatching {
                (URL(RELEASES_API).openConnection() as HttpURLConnection).run {
                    connectTimeout = 10_000; readTimeout = 10_000
                    setRequestProperty("Accept", "application/vnd.github+json")
                    setRequestProperty("User-Agent", "Lupe-Android")
                    try { if (responseCode == 200) inputStream.bufferedReader().readText() else null } finally { disconnect() }
                }
            }.getOrNull()
        }
    }
}
