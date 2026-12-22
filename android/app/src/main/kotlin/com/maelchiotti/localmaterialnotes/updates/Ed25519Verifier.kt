package com.maelchiotti.localmaterialnotes.updates

import java.math.BigInteger
import java.security.MessageDigest

/**
 * Pure RFC 8032 Ed25519 signature verifier supporting all Android API levels (24+).
 */
object Ed25519Verifier {
    private val P: BigInteger = BigInteger.ONE.shiftLeft(255).subtract(BigInteger.valueOf(19))
    private val L: BigInteger = BigInteger.ONE.shiftLeft(252)
        .add(BigInteger("27742317777372353535851937790883648493"))
    private val D: BigInteger =
        BigInteger("37095705934669439343138083508754565189542113879843219016388785533085940283555")
    private val TWO_D: BigInteger = D.shiftLeft(1).mod(P)
    private val SQRT_M1: BigInteger =
        BigInteger.valueOf(2).modPow(P.subtract(BigInteger.ONE).shiftRight(2), P)
    private val EXP_P_MINUS_5_DIV_8: BigInteger = P.subtract(BigInteger.valueOf(5)).shiftRight(3)

    private val BX: BigInteger =
        BigInteger("15112221349535400772501151409588531511454012693041857206046113283949847762202")
    private val BY: BigInteger =
        BigInteger("46316835694926478169428394003475163141307993866256225615783033603165251855960")
    private val BASE_POINT = ExtPoint(BX, BY, BigInteger.ONE, BX.multiply(BY).mod(P))
    private val IDENTITY = ExtPoint(BigInteger.ZERO, BigInteger.ONE, BigInteger.ONE, BigInteger.ZERO)

    private data class ExtPoint(
        val x: BigInteger,
        val y: BigInteger,
        val z: BigInteger,
        val t: BigInteger,
    )

    fun verify(publicKey: ByteArray, message: ByteArray, signature: ByteArray): Boolean {
        if (publicKey.size != 32 || signature.size != 64) {
            return false
        }
        val rBytes = signature.copyOfRange(0, 32)
        val sBytes = signature.copyOfRange(32, 64)
        val s = fromLittleEndian(sBytes)
        if (s < BigInteger.ZERO || s >= L) {
            return false
        }
        val aPoint = decodePoint(publicKey) ?: return false
        val rPoint = decodePoint(rBytes) ?: return false

        val digest = MessageDigest.getInstance("SHA-512")
        digest.update(rBytes)
        digest.update(publicKey)
        digest.update(message)
        val k = fromLittleEndian(digest.digest()).mod(L)

        val lhs = scalarMul(BASE_POINT, s)
        val rhs = pointAdd(rPoint, scalarMul(aPoint, k))
        return pointEquals(lhs, rhs)
    }

    private fun fromLittleEndian(bytes: ByteArray): BigInteger {
        val reversed = ByteArray(bytes.size)
        for (i in bytes.indices) {
            reversed[bytes.size - 1 - i] = bytes[i]
        }
        return BigInteger(1, reversed)
    }

    private fun decodePoint(encoded: ByteArray): ExtPoint? {
        if (encoded.size != 32) return null
        val copy = encoded.copyOf()
        val xSign = (copy[31].toInt() ushr 7) and 1
        copy[31] = (copy[31].toInt() and 0x7F).toByte()
        val y = fromLittleEndian(copy)
        if (y >= P) return null

        val y2 = y.multiply(y).mod(P)
        val u = y2.subtract(BigInteger.ONE).mod(P)
        val v = D.multiply(y2).add(BigInteger.ONE).mod(P)
        val v3 = v.multiply(v).mod(P).multiply(v).mod(P)
        val v7 = v3.multiply(v3).mod(P).multiply(v).mod(P)
        var x = u.multiply(v3).mod(P)
            .multiply(u.multiply(v7).mod(P).modPow(EXP_P_MINUS_5_DIV_8, P))
            .mod(P)

        val vx2 = v.multiply(x).mod(P).multiply(x).mod(P)
        if (vx2 != u) {
            if (vx2 == P.subtract(u).mod(P)) {
                x = x.multiply(SQRT_M1).mod(P)
            } else {
                return null
            }
        }
        if (x == BigInteger.ZERO && xSign == 1) {
            return null
        }
        if ((x.testBit(0) && xSign == 0) || (!x.testBit(0) && xSign == 1)) {
            x = P.subtract(x).mod(P)
        }
        return ExtPoint(x, y, BigInteger.ONE, x.multiply(y).mod(P))
    }

    private fun pointAdd(p1: ExtPoint, p2: ExtPoint): ExtPoint {
        val a = p1.y.subtract(p1.x).mod(P).multiply(p2.y.subtract(p2.x).mod(P)).mod(P)
        val b = p1.y.add(p1.x).mod(P).multiply(p2.y.add(p2.x).mod(P)).mod(P)
        val c = TWO_D.multiply(p1.t).mod(P).multiply(p2.t).mod(P)
        val d = p1.z.shiftLeft(1).mod(P).multiply(p2.z).mod(P)
        val e = b.subtract(a).mod(P)
        val f = d.subtract(c).mod(P)
        val g = d.add(c).mod(P)
        val h = b.add(a).mod(P)
        val x3 = e.multiply(f).mod(P)
        val y3 = g.multiply(h).mod(P)
        val t3 = e.multiply(h).mod(P)
        val z3 = f.multiply(g).mod(P)
        return ExtPoint(x3, y3, z3, t3)
    }

    private fun pointDouble(p1: ExtPoint): ExtPoint {
        val a = p1.x.multiply(p1.x).mod(P)
        val b = p1.y.multiply(p1.y).mod(P)
        val c = p1.z.multiply(p1.z).mod(P).shiftLeft(1).mod(P)
        val h = a.add(b).mod(P)
        val sum = p1.x.add(p1.y).mod(P)
        val e = h.subtract(sum.multiply(sum).mod(P)).mod(P)
        val g = a.subtract(b).mod(P)
        val f = c.add(g).mod(P)
        val x3 = e.multiply(f).mod(P)
        val y3 = g.multiply(h).mod(P)
        val t3 = e.multiply(h).mod(P)
        val z3 = f.multiply(g).mod(P)
        return ExtPoint(x3, y3, z3, t3)
    }

    private fun scalarMul(base: ExtPoint, scalar: BigInteger): ExtPoint {
        var acc = IDENTITY
        var addend = base
        var k = scalar
        while (k > BigInteger.ZERO) {
            if (k.testBit(0)) {
                acc = pointAdd(acc, addend)
            }
            addend = pointDouble(addend)
            k = k.shiftRight(1)
        }
        return acc
    }

    private fun pointEquals(p1: ExtPoint, p2: ExtPoint): Boolean {
        val xEq = p1.x.multiply(p2.z).mod(P) == p2.x.multiply(p1.z).mod(P)
        val yEq = p1.y.multiply(p2.z).mod(P) == p2.y.multiply(p1.z).mod(P)
        return xEq && yEq
    }
}
