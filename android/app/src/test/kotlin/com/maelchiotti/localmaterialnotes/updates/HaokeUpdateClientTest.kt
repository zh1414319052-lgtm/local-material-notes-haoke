package com.maelchiotti.localmaterialnotes.updates

import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class HaokeUpdateClientTest {
    private val testKeyId = "haoke-v2-isolated-test"
    private val testKeys = mapOf(testKeyId to "8K/areUIrRnmHuxk/2IV6E2F714KSsrFl5r71luewbc=")
    private val testNow = 1791158400000L // 2026-10-05T00:00:00.000Z
    private val testCert = "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"

    private val baseIdentity = HaokeUpdateClient.InstalledIdentity(
        softwareId = "v2-muuqbrwg-product",
        applicationId = "org.haoke.v2muuqbrwg",
        channel = "stable",
        versionCode = 5L,
        versionName = "0.9.0",
        certificateSha256 = testCert,
        sdkInt = 35,
        abis = listOf("arm64-v8a", "armeabi-v7a"),
    )

    // Real server-signed isolated v2 test fixtures (test keys only, never production keys)
    private val androidNoneEnvelope = """
        {
          "algorithm": "Ed25519",
          "keyId": "haoke-v2-isolated-test",
          "payload": "eyJzY2hlbWFWZXJzaW9uIjoyLCJwbGF0Zm9ybSI6IkFuZHJvaWQiLCJzb2Z0d2FyZUlkIjoidjItbXV1cWJyd2ctcHJvZHVjdCIsImFwcGxpY2F0aW9uSWQiOiJvcmcuaGFva2UudjJtdXVxYnJ3ZyIsImNoYW5uZWwiOiJzdGFibGUiLCJpZGVudGl0eSI6eyJraW5kIjoiYW5kcm9pZCIsImNlcnRpZmljYXRlU2hhMjU2IjoiYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYSJ9LCJyZXZpc2lvbiI6MCwiaXNzdWVkQXQiOiIyMDI2LTEwLTA1VDAwOjAwOjAwLjAwMFoiLCJleHBpcmVzQXQiOiIyMDI2LTEwLTA2VDAwOjAwOjAwLjAwMFoiLCJzdGF0dXMiOiJub25lIiwicmVsZWFzZSI6bnVsbH0=",
          "signature": "xpwkdRUWpwBWHHIij1SeX0RcQruAEQOw/tB9z4b9AnhG8Bj2hD4O86J2fMV3I3L/mVZ/CNZzeTs5vAm+xF52AA=="
        }
    """.trimIndent()

    private val androidPublishedEnvelope = """
        {
          "algorithm": "Ed25519",
          "keyId": "haoke-v2-isolated-test",
          "payload": "eyJzY2hlbWFWZXJzaW9uIjoyLCJwbGF0Zm9ybSI6IkFuZHJvaWQiLCJzb2Z0d2FyZUlkIjoidjItbXV1cWJyd2ctcHJvZHVjdCIsImFwcGxpY2F0aW9uSWQiOiJvcmcuaGFva2UudjJtdXVxYnJ3ZyIsImNoYW5uZWwiOiJzdGFibGUiLCJpZGVudGl0eSI6eyJraW5kIjoiYW5kcm9pZCIsImNlcnRpZmljYXRlU2hhMjU2IjoiYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYSJ9LCJyZXZpc2lvbiI6MSwiaXNzdWVkQXQiOiIyMDI2LTEwLTA1VDAwOjAwOjAwLjAwMFoiLCJleHBpcmVzQXQiOiIyMDI2LTEwLTA2VDAwOjAwOjAwLjAwMFoiLCJzdGF0dXMiOiJwdWJsaXNoZWQiLCJyZWxlYXNlIjp7InJlbGVhc2VJZCI6InJlbGVhc2UtMSIsInNvZnR3YXJlSWQiOiJ2Mi1tdXVxYnJ3Zy1wcm9kdWN0IiwidmVyc2lvbkNvZGUiOjEwLCJ2ZXJzaW9uTmFtZSI6IjEuMCIsInB1Ymxpc2hlZEF0IjoiMjAyNi0xMC0wNVQwMDowMDowMC4wMDBaIiwibm90ZXMiOnsiemgiOiLpmpTnprvmtYvor5XniYjmnKwiLCJlbiI6Iklzb2xhdGVkIHRlc3QgcmVsZWFzZSJ9LCJwYWdlVXJsIjoiaHR0cHM6Ly9oYW9rZS5vcmcvc29mdHdhcmUvdjItbXV1cWJyd2ctcHJvZHVjdC9yZWxlYXNlcy92Mi9BbmRyb2lkL3N0YWJsZS9yZWxlYXNlLTEiLCJhcnRpZmFjdCI6eyJkaXN0cmlidXRpb24iOiJkaXJlY3QiLCJzaGEyNTYiOiJiYmJiYmJiYmJiYmJiYmJiYmJiYmJiYmJiYmJiYmJiYmJiYmJiYmJiYmJiYmJiYmJiYmJiYmJiYmJiYmJiYmJiIiwic2l6ZUJ5dGVzIjoxMjM0NTYsIm1pbk9TIjoiMjMiLCJhcmNoaXRlY3R1cmVzIjpbImFybTY0LXY4YSJdLCJhY3Rpb25VcmwiOiJodHRwczovL2hhb2tlLm9yZy9hcGkvY2xpZW50LXVwZGF0ZXMvdjIvcmVsZWFzZXMvdjItbXV1cWJyd2ctcHJvZHVjdC9BbmRyb2lkL3N0YWJsZS9yZWxlYXNlLTEvZG93bmxvYWQifX19",
          "signature": "vVmJDWXjbDwGW5hbh1F9/B8NHnDnp3b+V4KvahONou0ulCb5E+jPiXbzAj8+yqsKkNiAMdRD+wBq/OeYuC8HAQ=="
        }
    """.trimIndent()

    private val androidWithdrawnEnvelope = """
        {
          "algorithm": "Ed25519",
          "keyId": "haoke-v2-isolated-test",
          "payload": "eyJzY2hlbWFWZXJzaW9uIjoyLCJwbGF0Zm9ybSI6IkFuZHJvaWQiLCJzb2Z0d2FyZUlkIjoidjItbXV1cWJyd2ctcHJvZHVjdCIsImFwcGxpY2F0aW9uSWQiOiJvcmcuaGFva2UudjJtdXVxYnJ3ZyIsImNoYW5uZWwiOiJzdGFibGUiLCJpZGVudGl0eSI6eyJraW5kIjoiYW5kcm9pZCIsImNlcnRpZmljYXRlU2hhMjU2IjoiYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYSJ9LCJyZXZpc2lvbiI6MiwiaXNzdWVkQXQiOiIyMDI2LTEwLTA1VDAwOjAwOjAwLjAwMFoiLCJleHBpcmVzQXQiOiIyMDI2LTEwLTA2VDAwOjAwOjAwLjAwMFoiLCJzdGF0dXMiOiJ3aXRoZHJhd24iLCJyZWxlYXNlIjpudWxsfQ==",
          "signature": "G6oI3UXXdFllIK+Q2OiaAM/BJjsnvIm7MR48cxzEl+K6LYmIgXXv201+Mxh6wEsB779WrXrf/iJQI+SJ24msAA=="
        }
    """.trimIndent()

    private val windowsPublishedEnvelope = """
        {
          "algorithm": "Ed25519",
          "keyId": "haoke-v2-isolated-test",
          "payload": "eyJzY2hlbWFWZXJzaW9uIjoyLCJwbGF0Zm9ybSI6IldpbmRvd3MiLCJzb2Z0d2FyZUlkIjoidjItbXV1cWJyd2ctcHJvZHVjdCIsImFwcGxpY2F0aW9uSWQiOiJvcmcuaGFva2UudjJtdXVxYnJ3ZyIsImNoYW5uZWwiOiJzdGFibGUiLCJpZGVudGl0eSI6eyJraW5kIjoiYXV0aGVudGljb2RlIiwicHVibGlzaGVyIjoiQ049SGFva2UgVGVzdCIsImNlcnRpZmljYXRlU2hhMjU2IjoiYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYSJ9LCJyZXZpc2lvbiI6MSwiaXNzdWVkQXQiOiIyMDI2LTEwLTA1VDAwOjAwOjAwLjAwMFoiLCJleHBpcmVzQXQiOiIyMDI2LTEwLTA2VDAwOjAwOjAwLjAwMFoiLCJzdGF0dXMiOiJwdWJsaXNoZWQiLCJyZWxlYXNlIjp7InJlbGVhc2VJZCI6InJlbGVhc2UtMSIsInNvZnR3YXJlSWQiOiJ2Mi1tdXVxYnJ3Zy1wcm9kdWN0IiwidmVyc2lvbkNvZGUiOjEwLCJ2ZXJzaW9uTmFtZSI6IjEuMCIsInB1Ymxpc2hlZEF0IjoiMjAyNi0xMC0wNVQwMDowMDowMC4wMDBaIiwibm90ZXMiOnsiemgiOiLpmpTnprvmtYvor5XniYjmnKwiLCJlbiI6Iklzb2xhdGVkIHRlc3QgcmVsZWFzZSJ9LCJwYWdlVXJsIjoiaHR0cHM6Ly9oYW9rZS5vcmcvc29mdHdhcmUvdjItbXV1cWJyd2ctcHJvZHVjdC9yZWxlYXNlcy92Mi9XaW5kb3dzL3N0YWJsZS9yZWxlYXNlLTEiLCJhcnRpZmFjdCI6eyJkaXN0cmlidXRpb24iOiJkaXJlY3QiLCJzaGEyNTYiOiJiYmJiYmJiYmJiYmJiYmJiYmJiYmJiYmJiYmJiYmJiYmJiYmJiYmJiYmJiYmJiYmJiYmJiYmJiYmJiYmJiYmJiIiwic2l6ZUJ5dGVzIjoxMjM0NTYsIm1pbk9TIjoiMTAuMC4xOTA0MSIsImFyY2hpdGVjdHVyZXMiOlsieDY0Il0sImFjdGlvblVybCI6Imh0dHBzOi8vaGFva2Uub3JnL2FwaS9jbGllbnQtdXBkYXRlcy92Mi9yZWxlYXNlcy92Mi1tdXVxYnJ3Zy1wcm9kdWN0L1dpbmRvd3Mvc3RhYmxlL3JlbGVhc2UtMS9kb3dubG9hZCJ9fX0=",
          "signature": "aGAtTFC/EF7T34XfbCcEOLv/t5I9UfJnyBMf7yJq6eOh8BayVY4RS588r3MWEdNectJxYWlXXWQCQ+DQsJcXDQ=="
        }
    """.trimIndent()

    private fun hex(s: String): ByteArray {
        val clean = s.replace(" ", "")
        return ByteArray(clean.length / 2) { i ->
            clean.substring(i * 2, i * 2 + 2).toInt(16).toByte()
        }
    }

    @Test
    fun rfc8032VectorsVerifyAndRejectBitFlip() {
        // RFC 8032 Section 7.1 TEST 1 (empty message)
        val pk1 = hex("d75a980182b10ab7d54bfed3c964073a0ee172f3daa62325af021a68f707511a")
        val sig1 = hex(
            "e5564300c360ac729086e2cc806e828a84877f1eb8e5d974d873e06522490155" +
                "5fb8821590a33bacc61e39701cf9b46bd25bf5f0595bbe24655141438e7a100b"
        )
        assertTrue(Ed25519Verifier.verify(pk1, ByteArray(0), sig1))
        val badSig1 = sig1.copyOf().apply { this[0] = (this[0].toInt() xor 1).toByte() }
        assertFalse(Ed25519Verifier.verify(pk1, ByteArray(0), badSig1))

        // RFC 8032 Section 7.1 TEST 2 (1-byte message 0x72)
        val pk2 = hex("3d4017c3e843895a92b70aa74d1b7ebc9c982ccf2ec4968cc0cd55f12af4660c")
        val sig2 = hex(
            "92a009a9f0d4cab8720e820b5f642540a2b27b5416503f8fb3762223ebdb69da" +
                "085ac1e43e15996e458f3613d0f11d8c387b2eaeb4302aeeb00d291612bb0c00"
        )
        assertTrue(Ed25519Verifier.verify(pk2, byteArrayOf(0x72), sig2))
        assertFalse(Ed25519Verifier.verify(pk2, byteArrayOf(0x73), sig2))
    }

    @Test
    fun serverV2AndroidLifecycleFixturesPass() {
        val noneRes = HaokeUpdateClient.verifyEnvelopePure(androidNoneEnvelope, baseIdentity, testNow, testKeys)
        assertEquals("up_to_date", noneRes["status"])
        assertEquals("none", noneRes["feedStatus"])
        assertEquals(0L, noneRes["revision"])

        val pubRes = HaokeUpdateClient.verifyEnvelopePure(
            androidPublishedEnvelope,
            baseIdentity,
            testNow,
            testKeys,
            prevRevision = 0L,
            prevDigest = noneRes["businessDigest"] as String,
            prevMaxVersionCode = 0L,
        )
        assertEquals("update_available", pubRes["status"])
        assertEquals(10L, pubRes["versionCode"])
        assertEquals("1.0", pubRes["versionName"])
        assertEquals("隔离测试版本", pubRes["notesZh"])
        assertEquals("Isolated test release", pubRes["notesEn"])
        assertEquals(
            "https://haoke.org/software/v2-muuqbrwg-product/releases/v2/Android/stable/release-1",
            pubRes["pageUrl"],
        )

        val withdrawnRes = HaokeUpdateClient.verifyEnvelopePure(
            androidWithdrawnEnvelope,
            baseIdentity,
            testNow,
            testKeys,
            prevRevision = 1L,
            prevDigest = pubRes["businessDigest"] as String,
            prevMaxVersionCode = 10L,
        )
        assertEquals("up_to_date", withdrawnRes["status"])
        assertEquals("withdrawn", withdrawnRes["feedStatus"])
        assertEquals(2L, withdrawnRes["revision"])
    }

    @Test
    fun securityRejectionsCrossPlatformIdentityExpiryRollback() {
        // Cross-platform Windows envelope rejected on Android
        val winRes = HaokeUpdateClient.verifyEnvelopePure(windowsPublishedEnvelope, baseIdentity, testNow, testKeys)
        assertEquals("IDENTITY_MISMATCH", winRes["code"])

        // Wrong softwareId / channel / signing cert rejected
        assertEquals(
            "IDENTITY_MISMATCH",
            HaokeUpdateClient.verifyEnvelopePure(
                androidPublishedEnvelope,
                baseIdentity.copy(softwareId = "other-product"),
                testNow,
                testKeys,
            )["code"],
        )
        assertEquals(
            "IDENTITY_MISMATCH",
            HaokeUpdateClient.verifyEnvelopePure(
                androidPublishedEnvelope,
                baseIdentity.copy(channel = "qa"),
                testNow,
                testKeys,
            )["code"],
        )
        assertEquals(
            "IDENTITY_MISMATCH",
            HaokeUpdateClient.verifyEnvelopePure(
                androidPublishedEnvelope,
                baseIdentity.copy(certificateSha256 = "c".repeat(64)),
                testNow,
                testKeys,
            )["code"],
        )

        // Untrusted keyId (production pinned key rejects test fixture)
        assertEquals(
            "UNTRUSTED_KEY",
            HaokeUpdateClient.verifyEnvelopePure(androidPublishedEnvelope, baseIdentity, testNow)["code"],
        )

        // Tampered signature rejected
        val tampered = androidPublishedEnvelope.replace("vVmJD", "wVmJD")
        assertEquals(
            "INVALID_SIGNATURE",
            HaokeUpdateClient.verifyEnvelopePure(tampered, baseIdentity, testNow, testKeys)["code"],
        )

        // Expiry & future check
        assertEquals(
            "EXPIRED_OR_FUTURE",
            HaokeUpdateClient.verifyEnvelopePure(
                androidPublishedEnvelope,
                baseIdentity,
                testNow + 25L * 3600L * 1000L,
                testKeys,
            )["code"],
        )
        assertEquals(
            "EXPIRED_OR_FUTURE",
            HaokeUpdateClient.verifyEnvelopePure(
                androidPublishedEnvelope,
                baseIdentity,
                testNow - 10L * 60L * 1000L,
                testKeys,
            )["code"],
        )

        // Revision rollback & same-revision tampered business content & version rollback
        assertEquals(
            "REVISION_ROLLBACK",
            HaokeUpdateClient.verifyEnvelopePure(
                androidPublishedEnvelope,
                baseIdentity,
                testNow,
                testKeys,
                prevRevision = 2L,
            )["code"],
        )
        assertEquals(
            "REVISION_CONTENT_CHANGED",
            HaokeUpdateClient.verifyEnvelopePure(
                androidPublishedEnvelope,
                baseIdentity,
                testNow,
                testKeys,
                prevRevision = 1L,
                prevDigest = "0".repeat(64),
            )["code"],
        )
        assertEquals(
            "VERSION_ROLLBACK",
            HaokeUpdateClient.verifyEnvelopePure(
                androidPublishedEnvelope,
                baseIdentity,
                testNow,
                testKeys,
                prevRevision = 0L,
                prevMaxVersionCode = 20L,
            )["code"],
        )

        // Already up-to-date, incompatible SDK, incompatible ABI
        assertEquals(
            "up_to_date",
            HaokeUpdateClient.verifyEnvelopePure(
                androidPublishedEnvelope,
                baseIdentity.copy(versionCode = 10L),
                testNow,
                testKeys,
            )["status"],
        )
        assertEquals(
            "INCOMPATIBLE_SDK",
            HaokeUpdateClient.verifyEnvelopePure(
                androidPublishedEnvelope,
                baseIdentity.copy(sdkInt = 21),
                testNow,
                testKeys,
            )["reason"],
        )
        assertEquals(
            "INCOMPATIBLE_ABI",
            HaokeUpdateClient.verifyEnvelopePure(
                androidPublishedEnvelope,
                baseIdentity.copy(abis = listOf("x86_64")),
                testNow,
                testKeys,
            )["reason"],
        )
    }

    @Test
    fun businessDigestIgnoresHourlyRenewalTimestamps() {
        val p1 = JSONObject("""{"revision":1,"issuedAt":"2026-10-05T00:00:00.000Z","expiresAt":"2026-10-06T00:00:00.000Z","status":"none","release":null}""")
        val p2 = JSONObject("""{"status":"none","release":null,"revision":1,"issuedAt":"2026-10-05T01:00:00.000Z","expiresAt":"2026-10-06T01:00:00.000Z"}""")
        assertEquals(HaokeUpdateClient.businessDigestSha256(p1), HaokeUpdateClient.businessDigestSha256(p2))
    }
}
