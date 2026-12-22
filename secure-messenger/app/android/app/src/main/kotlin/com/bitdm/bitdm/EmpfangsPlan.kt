package com.bitdm.bitdm

import android.content.Context

/**
 * Was Android ueber den Empfang im Hintergrund wissen muss, OHNE Dart zu
 * fragen — denn genau dann, wenn es darauf ankommt, laeuft kein Dart: nach
 * einem Neustart des Handys, nach einem Update, oder weil das System den
 * Prozess beendet hat.
 *
 * Dart schreibt ihn bei jeder Aenderung (lib/core/empfangswecker.dart). Er
 * liegt im privaten Bereich der App und enthaelt nichts Geheimes: keinen
 * Namen, keine Adresse, keine Zahl von Nachrichten.
 */
data class EmpfangsPlan(
    /** Abstand des Weckers in Minuten. 0 heisst: niemand soll wecken. */
    val minuten: Int = 0,
    /**
     * Ob die Flutter-Maschine das Schliessen der App ueberlebt. Nur, wenn sie
     * danach auch empfangen KANN — bei "sofort sperren" also nicht.
     */
    val behalten: Boolean = false,
    /**
     * Ob ein Start ohne Oberflaeche etwas bringt. Mit einer App-Sperre nicht:
     * ein neuer Prozess ist gesperrt und kann nichts abholen — auch bei "nie
     * sperren", denn das gilt nur fuer eine App, die laeuft. Dann bleibt der
     * Wecker stumm, statt alle 15 Minuten umsonst eine Flutter-Maschine
     * hochzufahren. Gesagt wird es mit [hinweis].
     */
    val kaltstart: Boolean = false,
    /** Ob der Vordergrunddienst dazugehoert. Beim Anstoss (Push) nicht. */
    val dienst: Boolean = false,
    /** Was in der dauerhaften Benachrichtigung steht, fertig uebersetzt. */
    val titel: String = "BitDM",
    val text: String = "",
    /** 'de' oder 'en'. Bei gesperrter App ist die Einstellung nicht lesbar. */
    val sprache: String? = null,
    /** Ruhezeit in Minuten nach Mitternacht, oder -1 fuer "keine". */
    val ruheVon: Int = -1,
    val ruheBis: Int = -1,
    /**
     * Was dasteht, wenn nach einem Neustart nichts ankommen kann, weil BitDM
     * mit einem Passwort zu ist. Fertig uebersetzt; leer heisst: nichts sagen
     * (keine Sperre, Empfang aus, oder der Anstoss sagt es selbst).
     */
    val hinweis: String = "",
    /**
     * Wann die naechste geplante Nachricht hinaus soll (Epoche, ms), 0 fuer
     * keine. Der Zeitpunkt und sonst nichts: weder an wen noch was.
     */
    val geplantUm: Long = 0,
    /** Ob Dart sie schicken kann, solange es laeuft: BitDM ist nicht gesperrt. */
    val offenJetzt: Boolean = false,
    /** Ob auch ein neuer Prozess es kann: es gibt keine Sperre. */
    val offenNeu: Boolean = false,
    /** Was dasteht, wenn sie faellig ist und BitDM gesperrt. */
    val geplantHinweis: String = "",
) {
    val weckt: Boolean get() = minuten > 0

    /** Nie dichter als [KLEINSTER_ABSTAND]: das kostet Akku fuer nichts. */
    val abstandMs: Long get() = maxOf(minuten, KLEINSTER_ABSTAND) * 60_000L

    /** Ob ein Wecker jetzt etwas ausrichten kann. */
    fun weckerLohnt(maschineDa: Boolean): Boolean = weckt && (maschineDa || kaltstart)

    /**
     * Ob der Dienst ohne Dart anfangen darf: nach einem Neustart des Handys,
     * einem Update, oder weil Android ihn von selbst zurueckbringt.
     */
    fun dienstVonSelbst(): Boolean = dienst && kaltstart

    /**
     * Ob jetzt gesagt werden muss, dass nichts ankommt: der Empfang ist an,
     * aber ein neuer Prozess waere gesperrt.
     */
    fun mussOeffnen(maschineDa: Boolean): Boolean =
        hinweis.isNotEmpty() && !maschineDa && !kaltstart

    /** Ob die geplante Nachricht jetzt hinausgehen kann. */
    fun geplantGeht(maschineDa: Boolean): Boolean =
        offenNeu || (maschineDa && offenJetzt)

    /** Ob eine geplante Nachricht hinaus sollte und noch da ist. */
    fun geplantFaellig(jetzt: Long): Boolean = geplantUm in 1..jetzt

    /**
     * Wann fuer sie geweckt wird (Epoche, ms), 0 fuer gar nicht.
     *
     * Ist ihre Zeit schon vorbei, ging sie nicht hinaus — kein Netz, der Relay
     * weg. Dann noch einmal, aber in wachsendem Abstand: nach einer Nacht im
     * Flugmodus soll nicht jede Viertelstunde etwas aufgewacht sein.
     */
    fun geplantWeckerUm(jetzt: Long): Long = when {
        geplantUm <= 0 -> 0
        geplantUm > jetzt -> geplantUm
        else -> jetzt + ((jetzt - geplantUm) / 2)
            .coerceIn(KLEINSTER_ABSTAND * 60_000L, 240 * 60_000L)
    }

    /** Wie AppPreferences.inRuhezeit in Dart. [minute] seit Mitternacht. */
    fun inRuhezeit(minute: Int): Boolean = when {
        ruheVon < 0 || ruheBis < 0 || ruheVon == ruheBis -> false
        ruheVon < ruheBis -> minute in ruheVon until ruheBis
        else -> minute >= ruheVon || minute < ruheBis
    }

    fun schreibe(context: Context) {
        ablage(context).edit()
            .putInt("minuten", minuten)
            .putBoolean("behalten", behalten)
            .putBoolean("kaltstart", kaltstart)
            .putBoolean("dienst", dienst)
            .putString("titel", titel)
            .putString("text", text)
            .putString("sprache", sprache)
            .putInt("ruheVon", ruheVon)
            .putInt("ruheBis", ruheBis)
            .putString("hinweis", hinweis)
            .putLong("geplantUm", geplantUm)
            .putBoolean("offenJetzt", offenJetzt)
            .putBoolean("offenNeu", offenNeu)
            .putString("geplantHinweis", geplantHinweis)
            .apply()
    }

    companion object {
        const val KLEINSTER_ABSTAND = 15

        private const val DATEI = "bitdm_empfang"

        private fun ablage(context: Context) =
            context.applicationContext.getSharedPreferences(DATEI, Context.MODE_PRIVATE)

        /**
         * Ob Dart schon einmal einen geschrieben hat. Bis 2.2.0 gab es ihn
         * nicht; nach dem Update von dort weiss Android also noch nichts.
         */
        fun da(context: Context): Boolean = ablage(context).contains("minuten")

        fun lies(context: Context): EmpfangsPlan {
            val a = ablage(context)
            return EmpfangsPlan(
                minuten = a.getInt("minuten", 0),
                behalten = a.getBoolean("behalten", false),
                kaltstart = a.getBoolean("kaltstart", false),
                dienst = a.getBoolean("dienst", false),
                titel = a.getString("titel", null) ?: "BitDM",
                text = a.getString("text", null) ?: "",
                sprache = a.getString("sprache", null),
                ruheVon = a.getInt("ruheVon", -1),
                ruheBis = a.getInt("ruheBis", -1),
                hinweis = a.getString("hinweis", null) ?: "",
                geplantUm = a.getLong("geplantUm", 0),
                offenJetzt = a.getBoolean("offenJetzt", false),
                offenNeu = a.getBoolean("offenNeu", false),
                geplantHinweis = a.getString("geplantHinweis", null) ?: "",
            )
        }
    }
}
