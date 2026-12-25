package com.bitdm.bitdm

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import java.util.Calendar

/**
 * "BitDM einmal oeffnen, damit Nachrichten ankommen" — nach einem Neustart des
 * Handys oder einem Update, wenn BitDM mit einem Passwort zu ist.
 *
 * WARUM OHNE DART. Ein neuer Prozess waere gesperrt und koennte nichts abholen.
 * Eine Flutter-Maschine hochzufahren, nur damit sie diesen einen Satz sagt,
 * kostet Speicher und Zeit fuer nichts. Der Satz steht fertig uebersetzt im
 * [EmpfangsPlan].
 *
 * NEUTRAL: kein Name, keine Zahl, nicht einmal, ob ueberhaupt etwas wartet —
 * das weiss BitDM gesperrt nicht.
 */
object Oeffnungshinweis {

    /**
     * Kennung und Kanal wie bei "Vielleicht wartet eine Nachricht"
     * (lib/core/benachrichtigungen.dart, _vielleicht und _kanalId). So steht
     * nie mehr als eine der beiden da, und Dart nimmt sie beim Oeffnen weg.
     */
    private const val MELDUNG_ID = 4
    private const val KANAL_ID = "bitdm_nachrichten"

    /** Fuer die Ruhezeit: derselbe Satz, ohne Ton. */
    private const val KANAL_LEISE = "bitdm_leise"

    fun zeige(context: Context, plan: EmpfangsPlan, text: String) {
        val app = context.applicationContext
        val verwalter = app.getSystemService(NotificationManager::class.java) ?: return
        val englisch = plan.sprache == "en"
        val jetzt = Calendar.getInstance()
        val leise = plan.inRuhezeit(
            jetzt.get(Calendar.HOUR_OF_DAY) * 60 + jetzt.get(Calendar.MINUTE))
        if (leise) {
            verwalter.createNotificationChannel(NotificationChannel(
                KANAL_LEISE,
                if (englisch) "Quiet hours" else "In der Ruhezeit",
                NotificationManager.IMPORTANCE_LOW,
            ))
        } else if (verwalter.getNotificationChannel(KANAL_ID) == null) {
            // Dart legt ihn bei jedem Start an; hier nur, falls er fehlt.
            verwalter.createNotificationChannel(NotificationChannel(
                KANAL_ID,
                if (englisch) "Messages" else "Nachrichten",
                NotificationManager.IMPORTANCE_HIGH,
            ))
        }
        val oeffnen = PendingIntent.getActivity(
            app,
            1,
            Intent(app, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
            },
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        val meldung = Notification.Builder(app, if (leise) KANAL_LEISE else KANAL_ID)
            .setContentTitle(plan.titel)
            .setContentText(text)
            .setStyle(Notification.BigTextStyle().bigText(text))
            .setSmallIcon(R.drawable.ic_meldung)
            .setContentIntent(oeffnen)
            .setAutoCancel(true)
            .setOnlyAlertOnce(true)
            // Lesbar auch auf dem Sperrbildschirm, wie die andere: der Satz
            // verraet nichts.
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .build()
        try {
            verwalter.notify(MELDUNG_ID, meldung)
        } catch (_: Exception) {
            // Keine Erlaubnis. Dann steht der Hinweis in den Einstellungen.
        }
    }
}
