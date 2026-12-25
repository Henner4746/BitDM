// signal_store_repository.dart — die Bruecke zwischen Arbeitsspeicher und Datei.
//
// signal_store.dart haelt den Zustand und merkt sich, was sich geaendert hat.
// Diese Datei laedt ihn beim Start und schreibt ihn zurueck — und zwar in
// genau EINER Transaktion, weil das Entschluesseln einer einzigen Nachricht
// mehrere Speicher gleichzeitig veraendert. Die Begruendung steht ausfuehrlich
// im Kopf von signal_store.dart.

import 'dart:typed_data';

import 'package:sqlite3/common.dart';

import '../crypto/key_derivation.dart';
import '../crypto/signal_identity.dart';
import 'encrypted_database.dart';
import 'signal_store.dart';

class SignalStoreRepository {
  SignalStoreRepository(this.db);

  final EncryptedDatabase db;

  static const _metaRegistrationId = 'registration_id';

  /// Laedt den gesamten Zustand aus der Datei.
  ///
  /// Bewusst vollstaendig statt bei Bedarf. Nachladen waehrend einer laufenden
  /// Transaktion waere schwer richtig zu bekommen, und die Datenmengen sind
  /// klein: eine Sitzung liegt im Bereich weniger Kilobyte, Prekeys darunter.
  /// Erst bei einigen tausend Kontakten waere das neu zu bewerten — dann waere
  /// aber ohnehin ein anderer Zuschnitt faellig.
  SignalStoreState loadState() {
    final raw = db.raw;
    final state = SignalStoreState();

    for (final row in raw.select('SELECT address, key FROM identities')) {
      state.identities[row['address'] as String] = _blob(row['key']);
    }
    for (final row in raw.select('SELECT id, record FROM pre_keys')) {
      state.preKeys[row['id'] as int] = _blob(row['record']);
    }
    for (final row in raw.select('SELECT id, record FROM signed_pre_keys')) {
      state.signedPreKeys[row['id'] as int] = _blob(row['record']);
    }
    for (final row in raw.select(
        'SELECT id, record, letzte_rettung FROM kyber_pre_keys')) {
      state.kyberPreKeys[row['id'] as int] = KyberEintrag(
        _blob(row['record']),
        letzteRettung: (row['letzte_rettung'] as int) != 0,
      );
    }
    for (final row in raw.select('SELECT tripel FROM kyber_benutzt')) {
      state.kyberBenutzt.add(row['tripel'] as String);
    }
    for (final row in raw.select('SELECT address, record FROM sessions')) {
      state.sessions[row['address'] as String] = _blob(row['record']);
    }
    return state;
  }

  /// Die Registrierungsnummer dieses Geraets, beim ersten Aufruf erzeugt.
  ///
  /// Sie wird NICHT aus der Seed-Phrase abgeleitet, obwohl es naheliegt. Sie
  /// bezeichnet ein GERAET, nicht eine Identitaet: wer dieselbe Seed-Phrase auf
  /// einem zweiten Telefon einspielt, soll dort eine andere Nummer bekommen.
  ///
  /// SIE UNTERSCHEIDET TROTZDEM KEINE GERAETE, und hier stand bis zur
  /// Mehrgeraete-Umstellung das Gegenteil ("der Sinn der Nummer — bemerken,
  /// dass die Gegenstelle neu aufgesetzt wurde"). Nachgesehen:
  /// `grep -rn "registrationId" lib/` liefert 18 Fundstellen und keinen
  /// einzigen Vergleich, und in libsignal_protocol_dart 0.8.2 fassen weder
  /// `session_builder.dart` noch `session_cipher.dart` sie an. Es hat also nie
  /// jemand deswegen etwas verworfen — die Aussage war eine Absicht, keine
  /// Wirkung.
  ///
  /// WOFUER SIE JETZT DA IST: libsignal verlangt sie im Prekey-Bundle, mehr
  /// nicht. Was Geraete einer Adresse unterscheidet, ist die `device_id` in
  /// `meta` (real_messenger_core `_ermittleGeraetId`) — und die darf sich bei
  /// einer Wiederherstellung gerade NICHT aendern, waehrend diese hier es tut.
  ///
  /// (Die Aussagen oben zu libsignal_protocol_dart 0.8.2 gelten fuer die
  /// offizielle libsignal genauso: sie liest die Nummer nur aus dem Bundle.)
  int registrationId() {
    final vorhanden = db.meta(_metaRegistrationId);
    if (vorhanden != null) {
      final n = int.tryParse(vorhanden);
      if (n != null) return n;
      // Unbrauchbarer Eintrag: neu erzeugen statt abstuerzen.
    }
    final neu = SignalIdentityBridge.newRegistrationId();
    db.transaction((raw) {
      raw.execute(
        'INSERT INTO meta (key, value) VALUES (?, ?) '
        'ON CONFLICT(key) DO UPDATE SET value = excluded.value',
        [_metaRegistrationId, '$neu'],
      );
    });
    return neu;
  }

  /// Baut den Speicher aus Seed-Schluesseln und dem Inhalt der Datei auf.
  BitdmSignalStore openStore(DerivedKeys derived) {
    final identity = SignalIdentityBridge.fromDerived(
      derived,
      registrationId: registrationId(),
    );
    return BitdmSignalStore(identity: identity, state: loadState());
  }

  /// Schreibt alle offenen Aenderungen — alles oder nichts.
  ///
  /// Ein aufgefuehrter Schluessel bedeutet "angefasst". Ob daraus ein Schreiben
  /// oder ein Loeschen wird, entscheidet sich hier daran, ob er im Zustand noch
  /// vorkommt. Anlegen, Aendern und Loeschen sind damit derselbe Handgriff, und
  /// es gibt keinen Weg, bei dem ein Loeschen vergessen wird.
  ///
  /// [BitdmSignalStore.markClean] wird erst NACH dem Festschreiben gerufen.
  /// Schlaegt die Transaktion fehl, bleibt der Merkzettel stehen und der
  /// naechste Versuch schreibt dasselbe noch einmal.
  void commit(BitdmSignalStore store) {
    if (store.delta.isEmpty) return;
    db.transaction((raw) => schreibeDelta(raw, store));
    store.markClean();
  }

  /// Schreibt die offenen Aenderungen INNERHALB einer bereits laufenden
  /// Transaktion — ohne [BitdmSignalStore.markClean] zu rufen.
  ///
  /// Dafuer gibt es einen bestimmten Grund. Beim Empfang einer Nachricht muss
  /// der Sitzungsfortschritt ZUSAMMEN mit der Nachricht selbst festgeschrieben
  /// werden. Der Ratchet ist beim Entschluesseln weitergerueckt; genau diese
  /// Nachricht laesst sich danach nie wieder entschluesseln. Wuerde der
  /// Fortschritt in einer eigenen Transaktion landen und das Speichern der
  /// Nachricht scheitern, waere sie fuer immer verloren — ohne dass jemand
  /// einen Fehler gesehen haette.
  ///
  /// Siehe ChatRepository.speichereEmpfangen.
  static void schreibeDelta(CommonDatabase raw, BitdmSignalStore store) {
    final delta = store.delta;
    if (delta.isEmpty) return;
    final state = store.state;

    _schreibeText(raw, 'identities', 'address', 'key',
        delta.identities, state.identities);
    _schreibeZahl(raw, 'pre_keys', 'id', 'record',
        delta.preKeys, state.preKeys);
    _schreibeZahl(raw, 'signed_pre_keys', 'id', 'record',
        delta.signedPreKeys, state.signedPreKeys);
    _schreibeKyber(raw, delta.kyberPreKeys, state.kyberPreKeys);
    _schreibeMenge(raw, 'kyber_benutzt', 'tripel',
        delta.kyberBenutzt, state.kyberBenutzt);
    _schreibeText(raw, 'sessions', 'address', 'record',
        delta.sessions, state.sessions);
    for (final u in delta.umschlaege) {
      raw.execute('INSERT OR IGNORE INTO umschlaege (abdruck, zeit) VALUES (?, ?)',
          [u, DateTime.now().toUtc().millisecondsSinceEpoch]);
    }
  }

  /// Ob ein Umschlag mit diesem Abdruck schon verarbeitet wurde.
  bool kenntUmschlag(String abdruck) => db.raw
      .select('SELECT 1 FROM umschlaege WHERE abdruck = ?', [abdruck]).isNotEmpty;

  /// Aeltere stellt der Relay nicht mehr zu.
  void vergissUmschlaege({required DateTime vor}) {
    final grenze = [vor.millisecondsSinceEpoch];
    if (db.raw.select('SELECT 1 FROM umschlaege WHERE zeit < ? LIMIT 1', grenze).isEmpty) {
      return;
    }
    db.transaction((raw) => raw.execute('DELETE FROM umschlaege WHERE zeit < ?', grenze));
  }

  static void _schreibeKyber(
    CommonDatabase raw,
    Set<int> geaendert,
    Map<int, KyberEintrag> zustand,
  ) {
    if (geaendert.isEmpty) return;
    final setzen = raw.prepare(
      'INSERT INTO kyber_pre_keys (id, record, letzte_rettung) VALUES (?, ?, ?) '
      'ON CONFLICT(id) DO UPDATE SET record = excluded.record, '
      'letzte_rettung = excluded.letzte_rettung',
    );
    final loeschen = raw.prepare('DELETE FROM kyber_pre_keys WHERE id = ?');
    try {
      for (final k in geaendert) {
        final e = zustand[k];
        if (e == null) {
          loeschen.execute([k]);
        } else {
          setzen.execute([k, e.record, e.letzteRettung ? 1 : 0]);
        }
      }
    } finally {
      setzen.close();
      loeschen.close();
    }
  }

  /// Fuer Tabellen, die nur aus einem Schluessel bestehen: angefasst und im
  /// Zustand vorhanden heisst eintragen, angefasst und weg heisst loeschen.
  static void _schreibeMenge(
    CommonDatabase raw,
    String tabelle,
    String spalte,
    Set<String> geaendert,
    Set<String> zustand,
  ) {
    if (geaendert.isEmpty) return;
    final setzen =
        raw.prepare('INSERT OR IGNORE INTO $tabelle ($spalte) VALUES (?)');
    final loeschen = raw.prepare('DELETE FROM $tabelle WHERE $spalte = ?');
    try {
      for (final k in geaendert) {
        if (zustand.contains(k)) {
          setzen.execute([k]);
        } else {
          loeschen.execute([k]);
        }
      }
    } finally {
      setzen.close();
      loeschen.close();
    }
  }

  static void _schreibeText(
    CommonDatabase raw,
    String tabelle,
    String schluesselSpalte,
    String wertSpalte,
    Set<String> geaendert,
    Map<String, Uint8List> zustand,
  ) {
    if (geaendert.isEmpty) return;
    // Vorbereitete Anweisungen: bei 100 nachgefuellten Prekeys spart das 100
    // Uebersetzungen des SQL-Texts.
    final setzen = raw.prepare(
      'INSERT INTO $tabelle ($schluesselSpalte, $wertSpalte) VALUES (?, ?) '
      'ON CONFLICT($schluesselSpalte) DO UPDATE SET $wertSpalte = excluded.$wertSpalte',
    );
    final loeschen =
        raw.prepare('DELETE FROM $tabelle WHERE $schluesselSpalte = ?');
    try {
      for (final k in geaendert) {
        final wert = zustand[k];
        if (wert == null) {
          loeschen.execute([k]);
        } else {
          setzen.execute([k, wert]);
        }
      }
    } finally {
      setzen.close();
      loeschen.close();
    }
  }

  static void _schreibeZahl(
    CommonDatabase raw,
    String tabelle,
    String schluesselSpalte,
    String wertSpalte,
    Set<int> geaendert,
    Map<int, Uint8List> zustand,
  ) {
    if (geaendert.isEmpty) return;
    final setzen = raw.prepare(
      'INSERT INTO $tabelle ($schluesselSpalte, $wertSpalte) VALUES (?, ?) '
      'ON CONFLICT($schluesselSpalte) DO UPDATE SET $wertSpalte = excluded.$wertSpalte',
    );
    final loeschen =
        raw.prepare('DELETE FROM $tabelle WHERE $schluesselSpalte = ?');
    try {
      for (final k in geaendert) {
        final wert = zustand[k];
        if (wert == null) {
          loeschen.execute([k]);
        } else {
          setzen.execute([k, wert]);
        }
      }
    } finally {
      setzen.close();
      loeschen.close();
    }
  }

  /// sqlite3 liefert BLOBs als Uint8List; die Umwandlung ist eine Absicherung
  /// gegen Zeilen, die anders in die Datei gekommen sind.
  static Uint8List _blob(Object? wert) {
    if (wert is Uint8List) return wert;
    if (wert is List<int>) return Uint8List.fromList(wert);
    throw StateError('Spalte enthaelt kein BLOB, sondern ${wert.runtimeType}');
  }
}
