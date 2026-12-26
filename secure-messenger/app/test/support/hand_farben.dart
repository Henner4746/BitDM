// hand_farben.dart — was GlasKanal.swift auf iOS 27.3 meldet, hell und dunkel. Abgelesen
// am 24.12.2026.

const _hell = <String, int>{
  'akzent': 0xff0088ff, 'text': 0xff000000, 'text2': 0x993c3c43, 'trenner': 0x4a3c3c43,
  'fenster': 0xffffffff, 'inhalt': 0xffffffff, 'gruppengrund': 0xfff2f2f7, 'gruppe': 0xffffffff,
  'auswahl': 0xff0088ff, 'auswahlMatt': 0xffe5e5ea, 'rot': 0xffff383c, 'gruen': 0xff34c759,
  'orange': 0xffff8d28, 'textwahl': 0x470088ff, 'fuell1': 0x33787880, 'fuell2': 0x29787880,
  'fuell3': 0x1f767680, 'fuell4': 0x14747480,
};

const _dunkel = <String, int>{
  'akzent': 0xff0091ff, 'text': 0xffffffff, 'text2': 0x99ebebf5, 'trenner': 0x99545458,
  'fenster': 0xff000000, 'inhalt': 0xff000000, 'gruppengrund': 0xff000000, 'gruppe': 0xff1c1c1e,
  'auswahl': 0xff0091ff, 'auswahlMatt': 0xff2c2c2e, 'rot': 0xffff4245, 'gruen': 0xff30d158,
  'orange': 0xffff9230, 'textwahl': 0x470091ff, 'fuell1': 0x5c787880, 'fuell2': 0x52787880,
  'fuell3': 0x3d767680, 'fuell4': 0x2e747480,
};

/// Eine Meldung des iPhones, wie sie ueber den Kanal kommt. Das Glas macht iOS bei den
/// Bedienungshilfen selbst deckend.
Map<String, Object?> handStand(
        {bool moeglich = true,
        bool dunkel = false,
        bool ohneTransparenz = false,
        bool mehrKontrast = false}) =>
    {
      'moeglich': moeglich,
      'dunkel': dunkel,
      'farben': dunkel ? _dunkel : _hell,
      'ohneTransparenz': ohneTransparenz,
      'mehrKontrast': mehrKontrast,
      'systemDeckt': true,
    };
