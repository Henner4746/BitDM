package com.bitdm.bitdm

import java.io.File

/**
 * Die lesbaren Kopien gewaehlter Dateien im Zwischenspeicher der App
 * (DateiKanal.kt: wo der Weg ohne Kopie an den Rechten scheitert).
 *
 * EIGENES OBJEKT ohne Android darin, damit der JVM-Test es fassen kann
 * (AnhangkopienTest.kt) — wie Stueckchiffre neben KryptoKanal.
 */
internal object Anhangkopien {
    private const val VORSILBE = "anhang-"

    fun datei(ordner: File, zettel: String): File = File(ordner, "$VORSILBE$zettel.bin")

    /**
     * Loescht alle Kopien in [ordner], und nur sie: daneben liegen die
     * geteilten Bilder (TeilenKanal.kt) und Dateien von Flutter.
     */
    fun raeume(ordner: File) {
        try {
            ordner.listFiles { f -> f.name.startsWith(VORSILBE) }?.forEach { it.delete() }
        } catch (_: Exception) {
            // Aufraeumen ist kein Grund, nicht zu starten.
        }
    }
}
