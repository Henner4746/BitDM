// geprueftes_bild.dart — Bilder zeigen, ohne sich am Entpacken zu verheben.
//
// Wie MemoryImage und FileImage, nur dass die Masse feststehen, bevor der
// Decoder etwas anlegt (core/anhang/bild_masse.dart). Zu gross oder nicht zu
// erkennen: der Fehlerzweig des Bildes (`errorBuilder`).

import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import '../core/anhang/bild_masse.dart';

class BildZuGross implements Exception {
  const BildZuGross();
  @override
  String toString() => 'BildZuGross';
}

/// Fuer Bilder, die niemand auf eine Anzeigegroesse festlegt (Vollbild): kein
/// Telefon und kein Bildschirm zeigt mehr, und ein 200-Megapixel-Foto
/// entpackte sich sonst zu 800 MB.
ImageProvider fuersVollbild(ImageProvider bild) => ResizeImage(bild,
    width: 8192, height: 8192, policy: ResizeImagePolicy.fit);

ImageDecoderCallback _geprueft(
        Future<BildMasse?> Function() masse, ImageDecoderCallback entpacke) =>
    (ui.ImmutableBuffer puffer, {ui.TargetImageSizeCallback? getTargetSize}) async {
      final BildMasse? m;
      try {
        m = await masse();
      } on Object {
        puffer.dispose();
        rethrow;
      }
      if (m == null || !m.zeigbar) {
        puffer.dispose();
        throw const BildZuGross();
      }
      return entpacke(puffer, getTargetSize: getTargetSize);
    };

class GeprueftesSpeicherbild extends MemoryImage {
  const GeprueftesSpeicherbild(super.bytes);

  @override
  ImageStreamCompleter loadImage(MemoryImage key, ImageDecoderCallback decode) =>
      super.loadImage(key, _geprueft(() async => BildMasse.lies(bytes), decode));
}

class GeprueftesDateibild extends FileImage {
  const GeprueftesDateibild(super.file);

  /// So viel reicht fast immer; nur sonst wird weiter gelesen.
  static const int _anfang = 512 * 1024;

  /// Weiter hinten steht der Kopf eines Bildes nicht.
  static const int _kopfHoechstens = 8 * 1024 * 1024;

  /// Eine groessere Datei zeigt BitDM nicht. Ein JPEG mit 200 Megapixeln bleibt
  /// weit darunter.
  static const int hoechstens = 200 * 1024 * 1024;

  /// NICHT UEBER [FileImage.loadImage]: das liest die ganze Datei, bevor jemand
  /// nach den Massen fragt. Bei etwas Grossem, das nur ".jpg" heisst, beendete
  /// das System BitDM (Funktionstest vom 25.12.2026).
  @override
  ImageStreamCompleter loadImage(FileImage key, ImageDecoderCallback decode) =>
      MultiFrameImageStreamCompleter(
        codec: _lade(decode),
        scale: key.scale,
        debugLabel: key.file.path,
      );

  Future<ui.Codec> _lade(ImageDecoderCallback decode) async {
    final m = await _masse();
    if (m == null || !m.zeigbar || await file.length() > hoechstens) {
      throw const BildZuGross();
    }
    // Wie FileImage: im Browser ist [file] keine Datei der Engine.
    return decode(file.runtimeType == File
        ? await ui.ImmutableBuffer.fromFilePath(file.path)
        : await ui.ImmutableBuffer.fromUint8List(await file.readAsBytes()));
  }

  Future<BildMasse?> _masse() async {
    final kopf = await _lies(_anfang);
    return BildMasse.lies(kopf) ??
        (kopf.length < _anfang ? null : BildMasse.lies(await _lies(_kopfHoechstens)));
  }

  Future<Uint8List> _lies(int bis) async {
    final sammler = BytesBuilder(copy: false);
    await for (final s in file.openRead(0, bis)) {
      sammler.add(s);
    }
    return sammler.takeBytes();
  }
}
