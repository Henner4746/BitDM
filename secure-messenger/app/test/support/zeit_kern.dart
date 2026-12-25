// zeit_kern.dart — der Verlaufskern, der auch planen, verschieben, leeren und
// zurueckholen kann (Paket "zeit", Dezember 2026).

import 'dart:async';

import 'package:bitdm/core/messenger_core.dart';

import 'verlauf_hilfe.dart';

class ZeitKern extends VerlaufKern {
  /// Wer beim Senden scheitert (Verteilerliste).
  final Set<String> scheitertBei = {};

  /// Was hinausging: an wen, welcher Text.
  final List<(String, String)> gesendet = [];

  /// Haelt das Senden an, bis der Test es weiterlaufen laesst.
  Completer<void>? halt;

  /// Die Fragen der verschickten Umfragen.
  final List<String> umfragen = [];

  @override
  Future<Message> sendeUmfrage(String contactId, Umfrage umfrage,
      {String? antwortAuf}) async {
    umfragen.add(umfrage.frage);
    await halt?.future;
    return super.sendeUmfrage(contactId, umfrage, antwortAuf: antwortAuf);
  }

  int _stelleVon(String id) => verlauf.indexWhere((m) => m.id == id);

  @override
  Future<Message> sendMessage(String contactId, String text,
      {String? antwortAuf,
      DateTime? um,
      bool geheim = false,
      bool weitergeleitet = false}) async {
    await halt?.future;
    if (scheitertBei.contains(contactId)) throw const NotInitializedException();
    final Message m;
    if (um != null && contactId == partner) {
      m = Message(
          id: 'g${verlauf.length}', chatId: contactId, senderId: 'ich', text: text,
          isMine: true, timestamp: um.toUtc(), geplantFuer: um.toUtc(),
          status: MessageStatus.sending);
      verlauf.add(m);
    } else {
      m = await super.sendMessage(contactId, text,
          antwortAuf: antwortAuf, um: um, geheim: geheim, weitergeleitet: weitergeleitet);
    }
    gesendet.add((contactId, text));
    return m;
  }

  @override
  Future<List<Message>> getGeplante(String contactId) async => contactId != partner
      ? super.getGeplante(contactId)
      : [
          for (final m in verlauf)
            if (m.isMine && m.status == MessageStatus.sending)
              if (m.geplantFuer?.isAfter(DateTime.now()) ?? false) m,
        ];

  /// Der Kern sagt beim Verschieben "zu spaet".
  bool zuSpaet = false;

  @override
  Future<bool> verschiebeGeplante(
      String contactId, String messageId, DateTime? um) async {
    final i = _stelleVon(messageId);
    if (i < 0 || zuSpaet) return false;
    final m = verlauf[i];
    verlauf[i] = Message(
        id: m.id, chatId: m.chatId, senderId: m.senderId, text: m.text,
        isMine: true, timestamp: (um ?? DateTime.now()).toUtc(),
        geplantFuer: um?.toUtc(),
        status: um == null ? MessageStatus.sent : MessageStatus.sending);
    meldeWechsel();
    return true;
  }

  @override
  Future<Message> bearbeite(
      String contactId, String messageId, String neuerText) async {
    final i = _stelleVon(messageId);
    verlauf[i] = verlauf[i].copyWith(text: neuerText);
    meldeWechsel();
    return verlauf[i];
  }

  final List<String> beendet = [];
  final List<String> gestimmt = [];

  @override
  Future<void> beendeUmfrage(String contactId, String umfrageId) async {
    beendet.add(umfrageId);
    final i = _stelleVon(umfrageId);
    verlauf[i] = verlauf[i].copyWith(
        text: Umfrage.lies(verlauf[i].text)!.beendet(DateTime.now()).alsText());
    meldeWechsel();
  }

  @override
  Future<void> stimme(String contactId, String umfrageId, List<int> auswahl) async =>
      gestimmt.add(umfrageId);

  ({int stelle, Message m})? _weg;

  @override
  Future<void> loescheFuerMich(String contactId, String messageId) {
    final i = _stelleVon(messageId);
    _weg = (stelle: i, m: verlauf[i]);
    return super.loescheFuerMich(contactId, messageId);
  }

  @override
  Future<bool> holeGeloeschteZurueck(String contactId, String messageId) async {
    final w = _weg;
    if (w == null || w.m.id != messageId) return false;
    _weg = null;
    verlauf.insert(w.stelle, w.m);
    meldeWechsel();
    return true;
  }

  @override
  Future<void> leereChat(String contactId) async {
    verlauf.clear();
    meldeWechsel();
  }
}
