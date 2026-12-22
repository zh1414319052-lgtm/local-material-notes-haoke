package com.maelchiotti.localmaterialnotes.updates

import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import org.json.JSONArray
import org.json.JSONObject
import java.io.ByteArrayOutputStream
import java.net.HttpURLConnection
import java.net.URL
import java.net.URLEncoder
import java.security.MessageDigest
import java.text.SimpleDateFormat
import java.util.Locale
import java.util.TimeZone
import java.util.concurrent.atomic.AtomicBoolean

/**
 * Haoke signed Android v2 client update checker.
 *
 * Wire contract matches haoke.org `/api/client-updates/v2/Android/{applicationId}/{channel}`:
 * - HTTPS only, no redirects, bounded timeout (12s) and payload sizes (64 KiB envelope / 32 KiB payload).
 * - Ed25519 signature verification over exact decoded payload bytes against pinned Haoke public keys.
 * - Verifies schemaVersion=2, platform=Android, softwareId, applicationId, channel, android certificateSha256,
 *   lifetime (<= 48h + 5m clock skew), canonical business digest (excluding issuedAt/expiresAt for hourly renewal),
 *   monotonic revision/version rollback checkpoints, immutable haoke.org URLs, minOS, and ABI compatibility.
 * - Zero telemetry, zero user note upload, zero auto-install.
 */
class HaokeUpdateClient(private val context: Context) {
    companion object {
        const val SOFTWARE_ID = "dcb8f16d3df318f5"
        const val PLATFORM = "Android"
        const val FEED_BASE_URL = "https://haoke.org/api/client-updates/v2/Android"
        private const val PREFS_NAME = "haoke_client_updates_v2"
        private const val MAX_ENVELOPE_BYTES = 65_536
        private const val MAX_PAYLOAD_BYTES = 32_768
        private const val TIMEOUT_MS = 12_000
        private const val AUTO_DEBOUNCE_MS = 60_000L
        private const val SNOOZE_MS = 24L * 60L * 60L * 1000L
        private const val MAX_LIFETIME_MS = 48L * 60L * 60L * 1000L
        private const val CLOCK_SKEW_MS = 5L * 60L * 1000L
        private val HEX_64 = Regex("^[a-f0-9]{64}$")
        private val ID_PATTERN = Regex("^[A-Za-z0-9][A-Za-z0-9_-]{0,79}$")
        private val ALLOWED_ANDROID_ABIS = setOf("arm64-v8a", "armeabi-v7a", "x86", "x86_64")

        /** Pinned Haoke Ed25519 notification verification public keys (never private keys). */
        val PINNED_PUBLIC_KEYS: Map<String, String> = mapOf(
            "haoke-updates-000ef7a45a5a58d5" to "+8cSV1C+t+6GipgPi3a2zjZ4T3W/Z+tZDKzzO4tQXOY=",
        )

        /**
         * Pure canonical JSON serializer (sorted object keys) matching haoke-updates.mjs `canonical()`.
         */
        fun canonicalJson(value: Any?): String = when (value) {
            null, JSONObject.NULL -> "null"
            is JSONObject -> {
                val sortedKeys = value.keys().asSequence().toList().sorted()
                sortedKeys.joinToString(prefix = "{", postfix = "}", separator = ",") { k ->
                    "${JSONObject.quote(k)}:${canonicalJson(value.get(k))}"
                }
            }
            is JSONArray -> {
                (0 until value.length()).joinToString(prefix = "[", postfix = "]", separator = ",") { idx ->
                    canonicalJson(value.get(idx))
                }
            }
            is String -> JSONObject.quote(value)
            is Boolean, is Number -> value.toString()
            else -> JSONObject.quote(value.toString())
        }

        fun businessDigestSha256(payloadJson: JSONObject): String {
            val business = JSONObject()
            val it = payloadJson.keys()
            while (it.hasNext()) {
                val key = it.next()
                if (key == "issuedAt" || key == "expiresAt") continue
                business.put(key, payloadJson.get(key))
            }
            return sha256Hex(canonicalJson(business).toByteArray(Charsets.UTF_8))
        }

        fun sha256Hex(bytes: ByteArray): String {
            val digest = MessageDigest.getInstance("SHA-256").digest(bytes)
            return digest.joinToString("") { "%02x".format(it) }
        }

        fun parseIsoUtc(value: String): Long? {
            if (value.isBlank()) return null
            val patterns = listOf("yyyy-MM-dd'T'HH:mm:ss.SSS'Z'", "yyyy-MM-dd'T'HH:mm:ss'Z'")
            for (pattern in patterns) {
                try {
                    val fmt = SimpleDateFormat(pattern, Locale.US).apply {
                        timeZone = TimeZone.getTimeZone("UTC")
                        isLenient = false
                    }
                    val parsed = fmt.parse(value)
                    if (parsed != null) return parsed.time
                } catch (_: Exception) {
                    // try next pattern
                }
            }
            return null
        }

        private const val B64_ALPHABET = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
        private val B64_REVERSE = IntArray(128) { -1 }.apply {
            for (i in B64_ALPHABET.indices) this[B64_ALPHABET[i].code] = i
        }

        /**
         * Strict RFC 4648 standard padded Base64 decoder (zero Android SDK dependency; API 24+ & JVM).
         */
        fun decodeBase64Strict(value: String, exactLen: Int? = null, maxLen: Int): ByteArray? {
            val len = value.length
            if (len == 0 || len % 4 != 0 || len > ((maxLen + 2) / 3) * 4) return null
            var pad = 0
            if (value[len - 1] == '=') pad++
            if (value[len - 2] == '=') pad++
            val outLen = (len / 4) * 3 - pad
            if (outLen > maxLen) return null
            if (exactLen != null && outLen != exactLen) return null
            val out = ByteArray(outLen)
            var outIdx = 0
            var i = 0
            while (i < len) {
                val c0 = value[i].code
                val c1 = value[i + 1].code
                val c2 = value[i + 2].code
                val c3 = value[i + 3].code
                val v0 = if (c0 < 128) B64_REVERSE[c0] else -1
                val v1 = if (c1 < 128) B64_REVERSE[c1] else -1
                if (v0 < 0 || v1 < 0) return null
                val isLast = (i + 4 == len)
                val v2 = if (isLast && pad == 2 && c2 == '='.code) 0 else if (c2 < 128) B64_REVERSE[c2] else -1
                val v3 = if (isLast && pad >= 1 && c3 == '='.code) 0 else if (c3 < 128) B64_REVERSE[c3] else -1
                if (v2 < 0 || v3 < 0) return null
                // Canonical zero-bit check on trailing padding bits
                if (isLast && pad == 2 && (v1 and 0x0F) != 0) return null
                if (isLast && pad == 1 && (v2 and 0x03) != 0) return null
                val triple = (v0 shl 18) or (v1 shl 12) or (v2 shl 6) or v3
                out[outIdx++] = ((triple ushr 16) and 0xFF).toByte()
                if (outIdx < outLen) out[outIdx++] = ((triple ushr 8) and 0xFF).toByte()
                if (outIdx < outLen) out[outIdx++] = (triple and 0xFF).toByte()
                i += 4
            }
            return out
        }

        /**
         * Pure stateless v2 Android envelope verification (callable directly from JVM tests & Android runtime).
         */
        fun verifyEnvelopePure(
            envelopeText: String,
            identity: InstalledIdentity,
            nowMs: Long,
            overridePublicKeys: Map<String, String>? = null,
            prevRevision: Long = -1L,
            prevDigest: String? = null,
            prevMaxVersionCode: Long = 0L,
        ): Map<String, Any?> {
            if (envelopeText.toByteArray(Charsets.UTF_8).size > MAX_ENVELOPE_BYTES) {
                return mapOf("status" to "error", "code" to "ENVELOPE_TOO_LARGE")
            }
            val envelope = try {
                JSONObject(envelopeText)
            } catch (_: Exception) {
                return mapOf("status" to "error", "code" to "INVALID_ENVELOPE")
            }
            if (envelope.length() != 4 ||
                !envelope.has("algorithm") || !envelope.has("keyId") ||
                !envelope.has("payload") || !envelope.has("signature")
            ) {
                return mapOf("status" to "error", "code" to "INVALID_FIELDS")
            }

            val algorithm = envelope.optString("algorithm", "")
            val keyId = envelope.optString("keyId", "")
            val payloadB64 = envelope.optString("payload", "")
            val signatureB64 = envelope.optString("signature", "")

            val trustKeys = overridePublicKeys ?: PINNED_PUBLIC_KEYS
            if (algorithm != "Ed25519" || !trustKeys.containsKey(keyId)) {
                return mapOf("status" to "error", "code" to "UNTRUSTED_KEY")
            }

            val payloadBytes = decodeBase64Strict(payloadB64, maxLen = MAX_PAYLOAD_BYTES)
                ?: return mapOf("status" to "error", "code" to "INVALID_BASE64")
            val signatureBytes = decodeBase64Strict(signatureB64, exactLen = 64, maxLen = 64)
                ?: return mapOf("status" to "error", "code" to "INVALID_BASE64")
            val pubKeyBytes = decodeBase64Strict(trustKeys.getValue(keyId), exactLen = 32, maxLen = 32)
                ?: return mapOf("status" to "error", "code" to "INVALID_KEY")

            if (payloadBytes.isEmpty()) {
                return mapOf("status" to "error", "code" to "INVALID_PAYLOAD_BOUNDS")
            }

            // Verify signature over exact decoded payload bytes BEFORE parsing JSON.
            if (!Ed25519Verifier.verify(pubKeyBytes, payloadBytes, signatureBytes)) {
                return mapOf("status" to "error", "code" to "INVALID_SIGNATURE")
            }

            val payloadJson = try {
                JSONObject(String(payloadBytes, Charsets.UTF_8))
            } catch (_: Exception) {
                return mapOf("status" to "error", "code" to "INVALID_PAYLOAD")
            }

            if (payloadJson.optInt("schemaVersion", -1) != 2) {
                return mapOf("status" to "error", "code" to "UNKNOWN_SCHEMA")
            }
            if (payloadJson.optString("platform") != PLATFORM ||
                payloadJson.optString("softwareId") != identity.softwareId ||
                payloadJson.optString("applicationId") != identity.applicationId ||
                payloadJson.optString("channel") != identity.channel
            ) {
                return mapOf("status" to "error", "code" to "IDENTITY_MISMATCH")
            }

            val payloadIdentity = payloadJson.optJSONObject("identity")
                ?: return mapOf("status" to "error", "code" to "INVALID_IDENTITY")
            val idKind = payloadIdentity.optString("kind", "")
            val idCert = payloadIdentity.optString("certificateSha256", "").lowercase(Locale.US)
            if (payloadIdentity.length() != 2 || idKind != "android" || !HEX_64.matches(idCert)) {
                return mapOf("status" to "error", "code" to "INVALID_IDENTITY")
            }
            if (identity.certificateSha256.isEmpty() || idCert != identity.certificateSha256.lowercase(Locale.US)) {
                return mapOf("status" to "error", "code" to "IDENTITY_MISMATCH")
            }

            val issuedAt = parseIsoUtc(payloadJson.optString("issuedAt"))
                ?: return mapOf("status" to "error", "code" to "INVALID_TIME")
            val expiresAt = parseIsoUtc(payloadJson.optString("expiresAt"))
                ?: return mapOf("status" to "error", "code" to "INVALID_TIME")
            if (expiresAt <= issuedAt || (expiresAt - issuedAt) > MAX_LIFETIME_MS) {
                return mapOf("status" to "error", "code" to "EXPIRED_OR_FUTURE")
            }
            if (nowMs + CLOCK_SKEW_MS < issuedAt || nowMs >= expiresAt) {
                return mapOf("status" to "error", "code" to "EXPIRED_OR_FUTURE")
            }

            val revision = payloadJson.optLong("revision", -1L)
            val status = payloadJson.optString("status", "")
            if (revision < 0L || status !in setOf("published", "withdrawn", "none")) {
                return mapOf("status" to "error", "code" to "INVALID_STATE")
            }

            val releaseObj = if (payloadJson.isNull("release")) null else payloadJson.optJSONObject("release")
            if (status == "none" && (revision != 0L || releaseObj != null)) {
                return mapOf("status" to "error", "code" to "INVALID_STATE")
            }
            if (status == "withdrawn" && (revision <= 0L || releaseObj != null)) {
                return mapOf("status" to "error", "code" to "INVALID_STATE")
            }
            if (status == "published" && (revision <= 0L || releaseObj == null)) {
                return mapOf("status" to "error", "code" to "INVALID_STATE")
            }

            var relVersionCode = 0L
            var relVersionName = ""
            var notesZh = ""
            var notesEn = ""
            var pageUrl = ""
            var compatible = true
            var incompatibilityReason: String? = null

            if (status == "published" && releaseObj != null) {
                val releaseId = releaseObj.optString("releaseId", "")
                val relSoftwareId = releaseObj.optString("softwareId", "")
                relVersionCode = releaseObj.optLong("versionCode", -1L)
                relVersionName = releaseObj.optString("versionName", "")
                val publishedAt = parseIsoUtc(releaseObj.optString("publishedAt", ""))
                if (!ID_PATTERN.matches(releaseId) || relSoftwareId != identity.softwareId ||
                    relVersionCode < 1L || relVersionName.isBlank() || relVersionName.length > 80
                ) {
                    return mapOf("status" to "error", "code" to "INVALID_RELEASE")
                }
                if (publishedAt == null || publishedAt > issuedAt + CLOCK_SKEW_MS) {
                    return mapOf("status" to "error", "code" to "INVALID_TIME")
                }

                val notesObj = releaseObj.optJSONObject("notes")
                    ?: return mapOf("status" to "error", "code" to "INVALID_NOTES")
                if (!notesObj.has("zh") || !notesObj.has("en")) {
                    return mapOf("status" to "error", "code" to "INVALID_NOTES")
                }
                notesZh = notesObj.optString("zh", "")
                notesEn = notesObj.optString("en", "")

                val artifact = releaseObj.optJSONObject("artifact")
                    ?: return mapOf("status" to "error", "code" to "INVALID_ARTIFACT")
                val distribution = artifact.optString("distribution", "")
                val artifactSha = artifact.optString("sha256", "")
                val sizeBytes = artifact.optLong("sizeBytes", -1L)
                val minOsStr = artifact.optString("minOS", "")
                val archArray = artifact.optJSONArray("architectures")
                val actionUrl = artifact.optString("actionUrl", "")
                pageUrl = releaseObj.optString("pageUrl", "")

                val encSoft = URLEncoder.encode(identity.softwareId, Charsets.UTF_8.name())
                val encChan = URLEncoder.encode(identity.channel, Charsets.UTF_8.name())
                val encRel = URLEncoder.encode(releaseId, Charsets.UTF_8.name())
                val expectedPageUrl = "https://haoke.org/software/$encSoft/releases/v2/$PLATFORM/$encChan/$encRel"
                val expectedActionUrl = "https://haoke.org/api/client-updates/v2/releases/$encSoft/$PLATFORM/$encChan/$encRel/download"

                if (pageUrl != expectedPageUrl || actionUrl != expectedActionUrl) {
                    return mapOf("status" to "error", "code" to "UNTRUSTED_URL")
                }
                if (distribution != "direct") {
                    return mapOf("status" to "error", "code" to "DISTRIBUTION_MISMATCH")
                }
                if (!HEX_64.matches(artifactSha) || sizeBytes < 1L) {
                    return mapOf("status" to "error", "code" to "INVALID_ARTIFACT")
                }
                val minSdk = minOsStr.toIntOrNull()
                if (minSdk == null || minSdk < 1 || minOsStr.length > 3) {
                    return mapOf("status" to "error", "code" to "INVALID_OS_VERSION")
                }
                if (archArray == null || archArray.length() == 0) {
                    return mapOf("status" to "error", "code" to "INVALID_ARCHITECTURE")
                }
                val allowedAbis = LinkedHashSet<String>()
                for (i in 0 until archArray.length()) {
                    val abi = archArray.optString(i, "")
                    if (abi !in ALLOWED_ANDROID_ABIS || !allowedAbis.add(abi)) {
                        return mapOf("status" to "error", "code" to "INVALID_ARCHITECTURE")
                    }
                }

                if (identity.sdkInt < minSdk) {
                    compatible = false
                    incompatibilityReason = "INCOMPATIBLE_SDK"
                } else if (identity.abis.none { it in allowedAbis }) {
                    compatible = false
                    incompatibilityReason = "INCOMPATIBLE_ABI"
                }
            }

            val businessDigest = businessDigestSha256(payloadJson)
            if (prevRevision >= 0L) {
                if (revision < prevRevision) {
                    return mapOf("status" to "error", "code" to "REVISION_ROLLBACK")
                }
                if (revision == prevRevision && prevDigest != null && prevDigest != businessDigest) {
                    return mapOf("status" to "error", "code" to "REVISION_CONTENT_CHANGED")
                }
            }
            if (releaseObj != null && relVersionCode < prevMaxVersionCode) {
                return mapOf("status" to "error", "code" to "VERSION_ROLLBACK")
            }

            val nextMaxVer = maxOf(prevMaxVersionCode, relVersionCode)
            if (status != "published" || releaseObj == null) {
                return mapOf(
                    "status" to "up_to_date",
                    "feedStatus" to status,
                    "revision" to revision,
                    "businessDigest" to businessDigest,
                    "maxVersionCode" to nextMaxVer,
                )
            }
            if (relVersionCode <= identity.versionCode) {
                return mapOf(
                    "status" to "up_to_date",
                    "revision" to revision,
                    "businessDigest" to businessDigest,
                    "maxVersionCode" to nextMaxVer,
                )
            }
            if (!compatible) {
                return mapOf(
                    "status" to "up_to_date",
                    "reason" to (incompatibilityReason ?: "INCOMPATIBLE"),
                    "revision" to revision,
                    "businessDigest" to businessDigest,
                    "maxVersionCode" to nextMaxVer,
                )
            }

            return mapOf(
                "status" to "update_available",
                "versionCode" to relVersionCode,
                "versionName" to relVersionName,
                "notesZh" to notesZh,
                "notesEn" to notesEn,
                "pageUrl" to pageUrl,
                "revision" to revision,
                "businessDigest" to businessDigest,
                "maxVersionCode" to nextMaxVer,
            )
        }
    }

    private val inFlight = AtomicBoolean(false)

    data class InstalledIdentity(
        val softwareId: String,
        val applicationId: String,
        val channel: String,
        val versionCode: Long,
        val versionName: String,
        val certificateSha256: String,
        val sdkInt: Int,
        val abis: List<String>,
    )

    fun readInstalledIdentity(): InstalledIdentity {
        val pkg = context.packageName
        val channel = if (pkg.endsWith(".qa")) "qa" else "stable"
        val pm = context.packageManager
        val pkgInfo = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            pm.getPackageInfo(pkg, PackageManager.GET_SIGNING_CERTIFICATES)
        } else {
            @Suppress("DEPRECATION")
            pm.getPackageInfo(pkg, PackageManager.GET_SIGNATURES)
        }
        val versionCode = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            pkgInfo.longVersionCode
        } else {
            @Suppress("DEPRECATION")
            pkgInfo.versionCode.toLong()
        }
        val versionName = pkgInfo.versionName ?: "0.0.0"
        val certBytes = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            val signingInfo = pkgInfo.signingInfo
            val sigs = if (signingInfo?.hasMultipleSigners() == true) {
                signingInfo.apkContentsSigners
            } else {
                signingInfo?.signingCertificateHistory
            }
            sigs?.firstOrNull()?.toByteArray() ?: ByteArray(0)
        } else {
            @Suppress("DEPRECATION")
            pkgInfo.signatures?.firstOrNull()?.toByteArray() ?: ByteArray(0)
        }
        val certSha = sha256Hex(certBytes)
        return InstalledIdentity(
            softwareId = SOFTWARE_ID,
            applicationId = pkg,
            channel = channel,
            versionCode = versionCode,
            versionName = versionName,
            certificateSha256 = certSha,
            sdkInt = Build.VERSION.SDK_INT,
            abis = Build.SUPPORTED_ABIS.toList(),
        )
    }

    fun checkForUpdates(manual: Boolean, nowMs: Long = System.currentTimeMillis()): Map<String, Any?> {
        if (!inFlight.compareAndSet(false, true)) {
            return mapOf("status" to "busy")
        }
        try {
            val identity = readInstalledIdentity()
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val scopeKey = scopeFor(identity)

            if (!manual) {
                val lastAttempt = prefs.getLong("last_attempt_$scopeKey", 0L)
                if (nowMs - lastAttempt in 0 until AUTO_DEBOUNCE_MS) {
                    return mapOf("status" to "debounced")
                }
            }
            prefs.edit().putLong("last_attempt_$scopeKey", nowMs).apply()

            val encodedAppId = URLEncoder.encode(identity.applicationId, Charsets.UTF_8.name())
            val feedUrl = "$FEED_BASE_URL/$encodedAppId/${identity.channel}"
            val rawEnvelope = fetchHttpsBounded(feedUrl)
                ?: return mapOf("status" to "network_error", "code" to "FETCH_FAILED")

            return verifyAndEvaluateEnvelope(
                envelopeText = rawEnvelope,
                identity = identity,
                manual = manual,
                nowMs = nowMs,
                persistCheckpoint = true,
            )
        } catch (e: Exception) {
            return mapOf("status" to "error", "code" to (e.message ?: "UNKNOWN_ERROR"))
        } finally {
            inFlight.set(false)
        }
    }

    private fun scopeFor(identity: InstalledIdentity): String =
        "${identity.softwareId}|$PLATFORM|${identity.applicationId}|${identity.channel}|${identity.certificateSha256}"

    fun verifyAndEvaluateEnvelope(
        envelopeText: String,
        identity: InstalledIdentity,
        manual: Boolean,
        nowMs: Long = System.currentTimeMillis(),
        persistCheckpoint: Boolean = false,
        overridePublicKeys: Map<String, String>? = null,
    ): Map<String, Any?> {
        val scopeKey = scopeFor(identity)
        val prefs = if (persistCheckpoint) context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE) else null
        val prevRev = prefs?.getLong("cp_rev_$scopeKey", -1L) ?: -1L
        val prevDigest = prefs?.getString("cp_dig_$scopeKey", null)
        val prevMaxVer = prefs?.getLong("cp_maxver_$scopeKey", 0L) ?: 0L

        val result = verifyEnvelopePure(
            envelopeText = envelopeText,
            identity = identity,
            nowMs = nowMs,
            overridePublicKeys = overridePublicKeys,
            prevRevision = prevRev,
            prevDigest = prevDigest,
            prevMaxVersionCode = prevMaxVer,
        )
        val resStatus = result["status"]?.toString() ?: "error"
        if (resStatus == "error") {
            return result
        }

        val revision = (result["revision"] as? Long) ?: -1L
        val businessDigest = result["businessDigest"]?.toString()
        val maxVer = (result["maxVersionCode"] as? Long) ?: prevMaxVer
        if (prefs != null && revision >= 0L && businessDigest != null) {
            prefs.edit()
                .putLong("cp_rev_$scopeKey", revision)
                .putString("cp_dig_$scopeKey", businessDigest)
                .putLong("cp_maxver_$scopeKey", maxVer)
                .apply()
        }

        if (resStatus == "update_available" && !manual && prefs != null) {
            val relVersionCode = (result["versionCode"] as? Long) ?: 0L
            val ignoredVer = prefs.getLong("ignored_ver_$scopeKey", -1L)
            if (ignoredVer == relVersionCode) {
                return mapOf("status" to "suppressed", "reason" to "IGNORED")
            }
            val ackVer = prefs.getLong("ack_ver_$scopeKey", -1L)
            val snoozeVer = prefs.getLong("snooze_ver_$scopeKey", -1L)
            val snoozeUntil = prefs.getLong("snooze_until_$scopeKey", 0L)
            if (snoozeVer == relVersionCode) {
                if (nowMs < snoozeUntil) {
                    return mapOf("status" to "suppressed", "reason" to "SNOOZED")
                }
            } else if (ackVer == relVersionCode) {
                return mapOf("status" to "suppressed", "reason" to "ACKNOWLEDGED")
            }
        }
        return result
    }

    fun acknowledgeVersion(versionCode: Long) {
        val identity = readInstalledIdentity()
        val scopeKey = scopeFor(identity)
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        prefs.edit()
            .putLong("ack_ver_$scopeKey", versionCode)
            .remove("snooze_ver_$scopeKey")
            .remove("snooze_until_$scopeKey")
            .apply()
    }

    fun snoozeVersion(versionCode: Long, nowMs: Long = System.currentTimeMillis()) {
        val identity = readInstalledIdentity()
        val scopeKey = scopeFor(identity)
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        prefs.edit()
            .putLong("snooze_ver_$scopeKey", versionCode)
            .putLong("snooze_until_$scopeKey", nowMs + SNOOZE_MS)
            .apply()
    }

    fun ignoreVersion(versionCode: Long) {
        val identity = readInstalledIdentity()
        val scopeKey = scopeFor(identity)
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        prefs.edit()
            .putLong("ignored_ver_$scopeKey", versionCode)
            .apply()
    }

    private fun fetchHttpsBounded(urlString: String): String? {
        val parsed = try {
            URL(urlString)
        } catch (_: Exception) {
            return null
        }
        if (parsed.protocol != "https" || parsed.host != "haoke.org" || parsed.port != -1 ||
            parsed.query != null || !parsed.path.startsWith("/api/client-updates/v2/Android/")
        ) {
            return null
        }
        val conn = (parsed.openConnection() as? HttpURLConnection) ?: return null
        return try {
            conn.instanceFollowRedirects = false
            conn.connectTimeout = TIMEOUT_MS
            conn.readTimeout = TIMEOUT_MS
            conn.requestMethod = "GET"
            conn.setRequestProperty("Accept", "application/json")
            val code = conn.responseCode
            if (code != HttpURLConnection.HTTP_OK) {
                return null
            }
            val contentLength = conn.contentLengthLong
            if (contentLength > MAX_ENVELOPE_BYTES) {
                return null
            }
            val input = conn.inputStream
            val out = ByteArrayOutputStream()
            val buf = ByteArray(4096)
            var total = 0
            while (true) {
                val n = input.read(buf)
                if (n <= 0) break
                total += n
                if (total > MAX_ENVELOPE_BYTES) return null
                out.write(buf, 0, n)
            }
            out.toString(Charsets.UTF_8.name())
        } finally {
            conn.disconnect()
        }
    }
}
