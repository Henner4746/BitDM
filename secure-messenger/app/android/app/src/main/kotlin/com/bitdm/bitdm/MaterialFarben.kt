package com.bitdm.bitdm

import android.content.Context
import android.os.Build
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Die Farben des Systems fuer das Thema "Material" (lib/core/material_farben.dart).
 *
 * UEBER DEN NAMEN UND NICHT UEBER android.R.color.system_primary_light: den Namen gibt es ab
 * Android 14, die Tonreihen (system_accent1_600) ab Android 12. Was dieses Android nicht kennt,
 * fehlt in der Antwort, und Dart rechnet es aus den Tonreihen aus.
 *
 * Es sind reine Farbwerte. Kein Recht noetig, nichts verlaesst das Geraet.
 */
internal class MaterialFarben(private val app: Context) : MethodChannel.MethodCallHandler {

    companion object {
        const val KANAL = "bitdm/farben"

        private val REIHEN = listOf("accent1", "accent2", "accent3", "neutral1", "neutral2")
        private val STUFEN = listOf(0, 10, 50, 100, 200, 300, 400, 500, 600, 700, 800, 900, 1000)
        private val ROLLEN = listOf(
            "primary", "on_primary", "primary_container", "on_primary_container",
            "secondary", "on_secondary", "secondary_container", "on_secondary_container",
            "tertiary", "on_tertiary", "tertiary_container", "on_tertiary_container",
            "error", "on_error", "error_container", "on_error_container",
            "surface", "on_surface", "on_surface_variant", "outline", "outline_variant",
            "surface_dim", "surface_bright", "surface_container_lowest", "surface_container_low",
            "surface_container", "surface_container_high", "surface_container_highest",
        )
    }

    override fun onMethodCall(aufruf: MethodCall, ergebnis: MethodChannel.Result) {
        if (aufruf.method != "farben") return ergebnis.notImplemented()
        val aus = HashMap<String, Int>()
        if (Build.VERSION.SDK_INT >= 31) {
            for (reihe in REIHEN) for (stufe in STUFEN) nimm("${reihe}_$stufe", aus)
            if (Build.VERSION.SDK_INT >= 34) {
                for (rolle in ROLLEN) for (art in listOf("light", "dark")) nimm("${rolle}_$art", aus)
            }
        }
        ergebnis.success(aus)
    }

    private fun nimm(name: String, aus: HashMap<String, Int>) {
        // Hersteller lassen einzelne weg: dann fehlt eben diese.
        try {
            val id = app.resources.getIdentifier("system_$name", "color", "android")
            if (id != 0) aus[name] = app.getColor(id)
        } catch (_: Exception) {
        }
    }
}
