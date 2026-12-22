// stick_meldung.dart — was beim Sicherheitsschluessel schiefging, in der
// Sprache der App.
//
// Die Schichten darunter (core/fido, UsbHidKanal.kt) kennen die Sprache nicht.
// Bis 22.12.2026 reichten sie trotzdem fertige deutsche Saetze nach oben, und
// wer BitDM auf Englisch benutzte, las bei jedem Fehler Deutsch — manchmal mit
// dem Namen der Ausnahme davor.
//
// Aus dem Fehler wird hier ein Textschluessel. Der Code steht nur dort dabei,
// wo es keinen besseren Satz gibt: fuer eine Fehlermeldung an uns ist er dann
// das Einzige, womit sich etwas anfangen laesst.
import 'package:flutter/services.dart' show PlatformException;

import '../core/fido/ctap.dart';
import '../core/fido/stick_zugang.dart';
import '../core/lock/hardware_key_factor.dart';

String stickMeldung(Object e, String Function(String) t) => switch (e) {
      StickUngeeignetException(:final grund) => t(grund),
      KeinStickException(:final grund) => t(grund),
      // Die Zahlen stehen in der CTAP2-Beschreibung der FIDO Alliance unter
      // "Status codes".
      CtapException(:final status) => switch (status) {
          0x21 || 0x23 || 0x24 => t('n_sperre.stick.beschaeftigt'),
          0x27 || 0x2F || 0x3A => t('n_sperre.stick.nichtBeruehrt'),
          0x28 => t('n_sperre.stick.voll'),
          0x2E => t('n_sperre.stick.keinZugang'),
          0x31 => t('stickPinWrong'),
          // PIN_BLOCKED: endgueltig, dagegen hilft auch kein neues Einstecken.
          0x32 => t('n_sperre.stick.gesperrt'),
          // PIN_AUTH_BLOCKED: dagegen schon.
          0x34 => t('n_sperre.stick.neuAnsetzen'),
          0x36 => t('stickPinNeeded'),
          _ => t('n_sperre.stick.code').replaceFirst(
              '{code}', '0x${status.toRadixString(16).padLeft(2, '0')}'),
        },
      PlatformException(code: 'nichtGefunden') =>
        t('n_sperre.stick.nichtEingesteckt'),
      PlatformException(code: 'verweigert') => t('n_sperre.stick.verweigert'),
      PlatformException(code: 'schnittstelle') => t('n_sperre.stick.andereKarte'),
      PlatformException() || FormatException() => t('n_sperre.stick.fehler'),
      _ => '$e',
    };
