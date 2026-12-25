// fido_probe_screen.dart — was kann dieser Stick?
//
// Ob ein bestimmter Sicherheitsschluessel die Rechenfunktion hmac-secret
// beherrscht, steht in keiner Produktbeschreibung verlaesslich. Die Erweiterung
// ist in CTAP2 optional, und Hersteller werben nicht damit.
//
// Statt zu raten fragt dieser Bildschirm den Stick selbst. Er schickt genau
// einen Befehl — authenticatorGetInfo —, der nichts anlegt, nichts aendert und
// keine PIN verlangt. Danach steht fest, ob sich die App-Sperre auf diesen
// Stick bauen laesst.

import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:nfc_manager/nfc_manager.dart';
import 'package:nfc_manager/nfc_manager_android.dart';

import 'core/fido/ctap.dart';
import 'core/fido/ctap_hid.dart';
import 'core/fido/ctap_nfc.dart';
import 'core/fido/stick_zugang.dart' show KeinStickException;
import 'core/fido/usb_hid_geraet.dart';
import 'data.dart' show Pal;
import 'oberflaeche/stick_meldung.dart';

class FidoProbeScreen extends StatefulWidget {
  const FidoProbeScreen({
    super.key,
    required this.titel,
    required this.anhalten,
    required this.keinNfc,
    required this.schliessen,
    required this.text,
    required this.p,
  });

  final String titel;
  final String anhalten;
  final String keinNfc;
  final String schliessen;

  /// Holt einen Text in der Sprache der App.
  final String Function(String) text;

  /// Die Farben des gewaehlten Themas.
  final Pal p;

  @override
  State<FidoProbeScreen> createState() => _FidoProbeScreenState();
}

class _FidoProbeScreenState extends State<FidoProbeScreen> {
  String? _fehler;
  CtapInfo? _info;
  var _laeuft = false;

  @override
  void initState() {
    super.initState();
    _starteNfc();
  }

  Future<void> _starteNfc() async {
    var an = false;
    try {
      an = await NfcManager.instance.checkAvailability() == NfcAvailability.enabled;
    } on Object {
      // Kein NFC-Teil in diesem Geraet: dasselbe wie "aus".
    }
    if (!an) {
      if (mounted) setState(() => _fehler = widget.keinNfc);
      return;
    }
    setState(() => _laeuft = true);
    await NfcManager.instance.startSession(
      pollingOptions: {NfcPollingOption.iso14443},
      onDiscovered: _lies,
    );
  }

  Future<void> _lies(NfcTag tag) async {
    try {
      final iso = IsoDepAndroid.from(tag);
      if (iso == null) {
        throw const KeinStickException('n_sperre.stick.andereKarte');
      }

      final transport = CtapNfcTransport((Uint8List apdu) => iso.transceive(apdu));
      await transport.verbinde();
      final info = await Ctap2(transport).holeInfo();

      if (mounted) setState(() { _info = info; _fehler = null; });
    } catch (e) {
      if (mounted) setState(() { _fehler = stickMeldung(e, widget.text); _info = null; });
    } finally {
      await NfcManager.instance.stopSession();
      if (mounted) setState(() => _laeuft = false);
    }
  }

  /// Denselben Test ueber ein eingestecktes Kabel.
  ///
  /// USB spricht CTAPHID statt ISO-7816 — voellig andere Verpackung, derselbe
  /// Inhalt. Genau dafuer sitzt die Protokolllogik in ctap.dart und nicht in
  /// den Transporten.
  Future<void> _ueberUsb() async {
    setState(() { _fehler = null; _info = null; _laeuft = true; });
    try {
      final sticks = await UsbHidGeraet.liste();
      if (sticks.isEmpty) {
        throw const KeinStickException('n_sperre.stick.nichtEingesteckt');
      }
      final geraet = await UsbHidGeraet.oeffne(name: sticks.first.name);
      final transport = CtapHidTransport(geraet);
      await transport.verbinde();
      final info = await Ctap2(transport).holeInfo();
      await transport.trenne();
      if (mounted) setState(() { _info = info; _fehler = null; });
    } catch (e) {
      // Die Meldung stand hier bis zum 25.07.2026 auf dem leeren String — bei
      // einem Fehlschlag ueber Kabel blieb der Bildschirm also stumm.
      if (mounted) setState(() { _fehler = stickMeldung(e, widget.text); _info = null; });
    } finally {
      if (mounted) setState(() => _laeuft = false);
    }
  }

  @override
  void dispose() {
    NfcManager.instance.stopSession();
    super.dispose();
  }

  /// [tun] null: gerade nicht zu druecken.
  Widget _knopf(String name, VoidCallback? tun, {bool ruhig = false}) => Semantics(
        container: true,
        button: true,
        enabled: tun != null,
        label: name,
        onTap: tun,
        excludeSemantics: true,
        child: GestureDetector(
          onTap: tun,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 13),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: ruhig ? widget.p.line : widget.p.accent),
            ),
            child: Text(name.toUpperCase(),
                textAlign: TextAlign.center,
                style: TextStyle(
                    color: ruhig ? widget.p.muted : widget.p.ink,
                    fontSize: 12,
                    letterSpacing: 1.2)),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: widget.p.bg,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(widget.titel.toUpperCase(),
                style: TextStyle(color: widget.p.ink, fontSize: 14, letterSpacing: 1.6)),
            const SizedBox(height: 20),

            Expanded(
              child: SingleChildScrollView(child: _inhalt()),
            ),

            const SizedBox(height: 12),
            _knopf(widget.text('n_sperre.probe.kabel'), _laeuft ? null : _ueberUsb),
            const SizedBox(height: 8),
            _knopf(widget.schliessen, () => Navigator.of(context).pop(), ruhig: true),
          ]),
        ),
      ),
    );
  }

  /// Warnend wie [_HomeState._hinweisKasten], sonst ruhig.
  Widget _kasten(String text, {required bool warnend}) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: warnend ? widget.p.tint : widget.p.surf2,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: warnend ? widget.p.tintLine : widget.p.line),
        ),
        child: Text(text,
            style: TextStyle(
                color: warnend ? widget.p.tintInk : widget.p.ink,
                fontSize: 13,
                height: 1.6)),
      );

  Widget _inhalt() {
    final p = widget.p;
    if (_fehler != null) return _kasten(_fehler!, warnend: true);

    final info = _info;
    final t = widget.text;
    if (info == null) {
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (_laeuft)
          SizedBox(width: 20, height: 20,
              child: CircularProgressIndicator(strokeWidth: 1, color: p.muted)),
        const SizedBox(height: 16),
        Text(widget.anhalten,
            style: TextStyle(color: p.muted, fontSize: 13, height: 1.7)),
      ]);
    }

    Widget zeile(String k, String v) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(k.toUpperCase(),
                style: TextStyle(color: p.dim, fontSize: 10, letterSpacing: 1.4)),
            const SizedBox(height: 3),
            Text(v, style: TextStyle(color: p.ink, fontSize: 13, height: 1.4)),
          ]),
        );

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      // Die Antwort auf die eine Frage, um die es geht — ganz oben.
      _kasten(t(info.kannHmacSecret ? 'n_sperre.probe.ja' : 'n_sperre.probe.nein'),
          warnend: !info.kannHmacSecret),
      const SizedBox(height: 20),
      zeile(t('n_sperre.probe.protokoll'), info.versionen.join(', ')),
      zeile(t('n_sperre.probe.erweiterungen'),
          info.erweiterungen.isEmpty
              ? t('n_sperre.probe.keine')
              : info.erweiterungen.join('\n')),
      zeile(t('n_sperre.probe.eigenschaften'),
          info.eigenschaften.entries.map((e) => '${e.key}: ${e.value}').join('\n')),
      zeile(t('n_sperre.probe.kennung'),
          info.aaguid.map((b) => b.toRadixString(16).padLeft(2, '0')).join()),
    ]);
  }
}
