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
     * Ob ein Start ohne Oberflaeche etwas bringt. Mit einer App-Sperre, die
     * nach einer Frist zugeht, nicht: ein neuer Prozess ist gesperrt und kann
     * nichts abholen. Dann bleibt der Wecker stumm, statt alle 15 Minuten
     * umsonst eine Flutter-Maschine hochzufahren.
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
            .apply()
    }

    companion object {
        const val KLEINSTER_ABSTAND = 15

        private const val DATEI = "bitdm_empfang"

        private fun ablage(context: Context) =
            context.applicationContext.getSharedPreferences(DATEI, Context.MODE_PRIVATE)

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
            )
        }
    }
}
