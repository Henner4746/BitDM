package com.bitdm.bitdm

import java.io.ByteArrayInputStream
import java.io.ByteArrayOutputStream
import java.security.MessageDigest
import org.junit.Assert.assertArrayEquals
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

/** Wann BitDM unter Android eine neue Fassung selbst anbieten darf, und wann eine Datei gilt. */
class HerkunftTest {
    private val ich = "com.bitdm.bitdm"

    @Test
    fun `aus einem Laden, dann kuemmert sich der Laden`() {
        for (laden in listOf(
            "org.fdroid.fdroid", "org.fdroid.fdroid.privileged", "org.fdroid.basic",
            "dev.imranr.obtainium", "dev.imranr.obtainium.fdroid", "com.android.vending",
            "com.aurora.store", "com.looker.droidify", "com.machiav3lli.fdroid",
            "com.sec.android.app.samsungapps", "irgendein.neuer.laden", "",
        )) {
            assertFalse(laden, Herkunft.vonHand(laden, null, ich))
        }
    }

    @Test
    fun `von Hand installiert, dann darf BitDM es anbieten`() {
        assertTrue("ueber adb", Herkunft.vonHand(null, null, ich))
        assertTrue(Herkunft.vonHand("com.google.android.packageinstaller", null, ich))
        assertTrue(Herkunft.vonHand("com.android.packageinstaller", null, ich))
        assertTrue("nach dem ersten eigenen Update", Herkunft.vonHand(ich, null, ich))
        assertTrue(Herkunft.vonHand(ich, ich, ich))
    }

    @Test
    fun `hat sich jemand als einziger eingetragen, gilt das`() {
        assertFalse(Herkunft.vonHand("com.google.android.packageinstaller", "org.fdroid.fdroid", ich))
        assertFalse(Herkunft.vonHand(null, "com.android.vending", ich))
    }

    private fun sha(b: ByteArray) =
        MessageDigest.getInstance("SHA-256").digest(b).joinToString("") { "%02x".format(it) }

    private fun kopiere(b: ByteArray, groesse: Long, sha256: String): Pair<Boolean, ByteArray> {
        val aus = ByteArrayOutputStream()
        return Herkunft.kopiereGeprueft(ByteArrayInputStream(b), aus, groesse, sha256) to aus.toByteArray()
    }

    @Test
    fun `nur genau die Datei aus der Liste`() {
        val gut = ByteArray(200_001) { (it * 7 % 251).toByte() }
        val (ja, da) = kopiere(gut, gut.size.toLong(), sha(gut))
        assertTrue(ja)
        assertArrayEquals(gut, da)

        val anders = gut.copyOf().also { it[100_000] = (it[100_000] + 1).toByte() }
        assertFalse(kopiere(anders, gut.size.toLong(), sha(gut)).first)
        assertFalse("abgeschnitten", kopiere(gut.copyOf(200_000), gut.size.toLong(), sha(gut)).first)
        assertFalse(kopiere(gut, gut.size.toLong(), sha(gut).uppercase()).first)
        assertFalse(kopiere(ByteArray(0), 0, "").first)
    }

    @Test
    fun `mehr als angekuendigt wird nicht geschrieben`() {
        val viel = ByteArray(1_000_000)
        val (ja, da) = kopiere(viel, 65_536, sha(viel))
        assertFalse(ja)
        assertEquals(65_536, da.size)
    }
}
