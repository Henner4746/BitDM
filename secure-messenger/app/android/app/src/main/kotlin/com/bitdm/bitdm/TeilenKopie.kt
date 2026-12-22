package com.bitdm.bitdm

import java.io.InputStream
import java.io.OutputStream

/**
 * Das Kopieren einer geteilten Datei in den Zwischenspeicher, und was dabei
 * die Grenze ist.
 *
 * EIGENES OBJEKT ohne Android darin, damit der JVM-Test es fassen kann
 * (TeilenKopieTest.kt) — wie Anhangkopien neben DateiKanal.
 *
 * STUECKWEISE: es liegt nie mehr als ein Puffer im Speicher, auch nicht bei
 * einem Video von einem Gigabyte.
 */
internal object TeilenKopie {
    /**
     * So gross darf eine geteilte Datei sein. Sie liegt bis zum Senden als
     * Kopie auf dem Geraet. Groessere gehen ueber das Plus im Chat: dort wird gar nicht kopiert.
     *
     * Dieselbe Zahl steht in lib/core/teilen.dart (Geteiltes.hoechstGroesse).
     */
    const val HOECHSTENS = 1024L * 1024 * 1024

    /** So viel bleibt neben einer grossen Datei frei. Ein volles Geraet nimmt
     *  keine Nachrichten mehr an. */
    const val RESERVE = 200L * 1024 * 1024
    private const val LUFT = 20L * 1024 * 1024

    /**
     * Was neben einer Kopie von [groesse] Byte frei bleiben muss: noch einmal
     * so viel (beim Senden liegt kurz eine zweite Fassung daneben) und etwas
     * Luft, hoechstens [RESERVE].
     *
     * NICHT IMMER DIE GANZE RESERVE: auf einem fast vollen Handy liesse sich
     * sonst kein einziges Foto mehr teilen.
     */
    fun reserve(groesse: Long) = minOf(groesse + LUFT, RESERVE)

    /** Zu gross fuer [HOECHSTENS]. */
    class ZuGross : java.io.IOException("zu gross")

    /** Passt nicht mehr auf das Geraet. */
    class KeinPlatz : java.io.IOException("kein Platz")

    /** Der Nutzer hat abgebrochen, oder es wurde etwas Neues geteilt. */
    class Abgebrochen : java.io.IOException("abgebrochen")

    /** Vorab, sofern der Anbieter die Groesse nennt ([groesse] < 0: nicht). */
    fun pruefe(groesse: Long, frei: Long) {
        if (groesse > HOECHSTENS) throw ZuGross()
        if (groesse >= 0 && groesse > frei - reserve(groesse)) throw KeinPlatz()
    }

    /**
     * Kopiert alles und gibt die Groesse zurueck.
     *
     * GEPRUEFT WIRD UNTERWEGS NOCH EINMAL: die Groesse vorab nennt die andere
     * App, und ein Anbieter kann endlos liefern.
     */
    fun kopiere(
        ein: InputStream,
        aus: OutputStream,
        frei: Long,
        hoechstens: Long = HOECHSTENS,
        weiter: () -> Boolean = { true },
    ): Long {
        val puffer = ByteArray(1 shl 16)
        var gesamt = 0L
        while (true) {
            if (!weiter()) throw Abgebrochen()
            val n = ein.read(puffer)
            if (n < 0) return gesamt
            gesamt += n
            if (gesamt > hoechstens) throw ZuGross()
            if (gesamt > frei - reserve(gesamt)) throw KeinPlatz()
            aus.write(puffer, 0, n)
        }
    }
}
