package com.bitdm.bitdm

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder
import java.io.File

/**
 * Reste gewaehlter Dateien verschwinden, alles andere bleibt.
 *
 *   cd app/android && gradlew :app:testDebugUnitTest
 */
class AnhangkopienTest {
    @get:Rule
    val temp = TemporaryFolder()

    @Test
    fun raeumtNurDieEigenenKopien() {
        val ordner = temp.root
        val reste = listOf("d0", "d1", "d17").map { Anhangkopien.datei(ordner, it) }
        reste.forEach { it.writeText("lesbar") }
        val fremde = listOf("teilen-0.bin", "sprache.m4a", "libCachedImageData").map { File(ordner, it) }
        fremde.forEach { it.writeText("bleibt") }

        Anhangkopien.raeume(ordner)

        reste.forEach { assertFalse(it.name, it.exists()) }
        fremde.forEach { assertTrue(it.name, it.exists()) }
    }

    @Test
    fun ohneOrdnerPassiertNichts() {
        Anhangkopien.raeume(File(temp.root, "gibtsNicht"))
    }

    @Test
    fun derNameBleibtWieBisher() {
        // Sonst faende das Raeumen die Reste einer aelteren Fassung nicht.
        assertEquals("anhang-d3.bin", Anhangkopien.datei(temp.root, "d3").name)
    }
}
