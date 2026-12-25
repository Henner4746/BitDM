// mac_farben.dart — was GlasKanal.swift auf macOS 27.3.1 meldet, hell und dunkel, mit
// blauem Akzent. Abgelesen am 24.12.2026.

const _hell = <String, int>{
  'inhalt': 0xffffffff, 'fenster': 0xffffffff, 'text': 0xd8000000, 'text2': 0x7f000000,
  'trenner': 0x1a000000, 'akzent': 0xff007aff, 'auswahl': 0xff0064e1, 'auswahlMatt': 0xffdcdcdc,
  'textwahl': 0xffb3d7ff, 'rot': 0xffff383c, 'orange': 0xffff8d28, 'gruen': 0xff34c759,
  'fuell1': 0x19000000, 'fuell2': 0x14000000, 'fuell3': 0x0c000000, 'fuell4': 0x07000000,
  'fuell5': 0x02000000,
};

const _dunkel = <String, int>{
  'inhalt': 0xff1e1e1e, 'fenster': 0xff1e1e1e, 'text': 0xd8ffffff, 'text2': 0x8cffffff,
  'trenner': 0x1fffffff, 'akzent': 0xff007aff, 'auswahl': 0xff0059d1, 'auswahlMatt': 0xff464646,
  'textwahl': 0xff3f638b, 'rot': 0xffff4245, 'orange': 0xffff9230, 'gruen': 0xff30d158,
  'fuell1': 0x19ffffff, 'fuell2': 0x14ffffff, 'fuell3': 0x0cffffff, 'fuell4': 0x07ffffff,
  'fuell5': 0x02ffffff,
};

/// Apples acht Akzentfarben, wie sie in den Systemeinstellungen stehen.
const macAkzente = <String, int>{
  'Blau': 0xff007aff, 'Lila': 0xffa550a7, 'Pink': 0xfff74f9e, 'Rot': 0xffff5257,
  'Orange': 0xfff7821b, 'Gelb': 0xffffc600, 'Gruen': 0xff62ba46, 'Graphit': 0xff8c8c8c,
};

/// Eine Meldung des Macs, wie sie ueber den Kanal kommt.
Map<String, Object?> macStand(
        {bool moeglich = true,
        bool dunkel = false,
        bool ohneTransparenz = false,
        bool mehrKontrast = false,
        bool aktiv = true,
        bool buendig = false,
        int? akzent}) =>
    {
      'moeglich': moeglich,
      'dunkel': dunkel,
      'farben': {...dunkel ? _dunkel : _hell, 'akzent': ?akzent},
      'ohneTransparenz': ohneTransparenz,
      'mehrKontrast': mehrKontrast,
      'aktiv': aktiv,
      'oben': 52.0,
      'ecke': 16.0,
      'buendig': buendig,
    };
