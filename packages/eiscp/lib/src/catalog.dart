/// Command catalogue for the Onkyo TX-NR709 (2011 ISCP command set).
///
/// Codes are taken from Onkyo's public ISCP command reference. Most also
/// work on neighbouring models (TX-NR509/609/809/1009).
class Choice {
  final String code;
  final String label;
  const Choice(this.code, this.label);
}

/// Input selectors (SLI / SLZ). Ordered as on the TX-NR709 front panel.
const inputs = <Choice>[
  Choice('10', 'BD/DVD'),
  Choice('01', 'CBL/SAT'),
  Choice('00', 'STB/DVR'),
  Choice('02', 'GAME'),
  Choice('05', 'PC'),
  Choice('03', 'AUX'),
  Choice('23', 'TV/CD'),
  Choice('22', 'PHONO'),
  Choice('24', 'FM'),
  Choice('25', 'AM'),
  Choice('2B', 'NET'),
  Choice('29', 'USB'),
  Choice('40', 'PORT'),
];

/// Zone 2 inputs: same as main plus "Source" (follow main zone).
const zone2Inputs = <Choice>[
  ...inputs,
  Choice('80', 'SOURCE'),
];

/// Listening modes (LMD) available on the TX-NR709.
const listeningModes = <Choice>[
  Choice('00', 'Stereo'),
  Choice('01', 'Direct'),
  Choice('11', 'Pure Audio'),
  Choice('0C', 'All Ch Stereo'),
  Choice('0F', 'Mono'),
  Choice('13', 'Full Mono'),
  Choice('40', 'Straight Decode'),
  Choice('80', 'Dolby PLIIx Movie'),
  Choice('81', 'Dolby PLIIx Music'),
  Choice('86', 'Dolby PLIIx Game'),
  Choice('82', 'DTS Neo:6 Cinema'),
  Choice('83', 'DTS Neo:6 Music'),
  Choice('41', 'Dolby EX'),
  Choice('16', 'Audyssey DSX'),
  Choice('03', 'Film'),
  Choice('05', 'Action'),
  Choice('06', 'Musical'),
  Choice('08', 'Orchestra'),
  Choice('09', 'Unplugged'),
  Choice('0A', 'Studio-Mix'),
  Choice('0B', 'TV Logic'),
  Choice('0D', 'Theater-Dimensional'),
  Choice('0E', 'Enhance'),
  Choice('02', 'Surround'),
];

/// Extra listening mode names the receiver may report but we don't offer.
const _extraModeNames = <String, String>{
  '04': 'THX',
  '07': 'Game-Ext',
  '42': 'THX Cinema',
  '43': 'THX Surround EX',
  '44': 'THX Music',
  '45': 'THX Games',
  '84': 'PLII THX Cinema',
  '85': 'Neo:6 THX Cinema',
  '87': 'PLII THX Games',
  '88': 'PLII THX Music',
  '89': 'Neo:6 THX Games',
  '8A': 'Neo:6 THX Music',
  '8B': 'PLII THX Games',
  '8C': 'Neo:6 THX Music',
  '90': 'PLIIz Height',
  '94': 'PLIIz + THX Cinema',
  'A0': 'PLIIx/PLII Movie + Audyssey DSX',
  'A1': 'PLIIx/PLII Music + Audyssey DSX',
  'A2': 'PLIIx/PLII Game + Audyssey DSX',
  'A3': 'Neo:6 Cinema + Audyssey DSX',
  'A4': 'Neo:6 Music + Audyssey DSX',
  'A5': 'Neural Surround + Audyssey DSX',
  'A6': 'Neural Digital Music + Audyssey DSX',
  'A7': 'Dolby EX + Audyssey DSX',
  'FF': 'Auto Surround',
};

String labelFor(List<Choice> list, String code) {
  for (final c in list) {
    if (c.code == code) return c.label;
  }
  if (identical(list, listeningModes)) {
    return _extraModeNames[code] ?? 'Mode $code';
  }
  return code;
}

/// Command builders. Each returns an ISCP command string without the
/// "!1" prefix, e.g. `PWR01`.
abstract final class Cmd {
  static String hex2(int v) => v.clamp(0, 255).toRadixString(16).toUpperCase().padLeft(2, '0');

  // Main zone
  static String power(bool on) => on ? 'PWR01' : 'PWR00';
  static String volume(int v) => 'MVL${hex2(v)}';
  static const volumeUp = 'MVLUP';
  static const volumeDown = 'MVLDOWN';
  static String mute(bool on) => on ? 'AMT01' : 'AMT00';
  static String input(String code) => 'SLI$code';
  static String listeningMode(String code) => 'LMD$code';
  static const modeMovie = 'LMDMOVIE';
  static const modeMusic = 'LMDMUSIC';
  static const modeGame = 'LMDGAME';

  // Zone 2
  static String z2Power(bool on) => on ? 'ZPW01' : 'ZPW00';
  static String z2Volume(int v) => 'ZVL${hex2(v)}';
  static const z2VolumeUp = 'ZVLUP';
  static const z2VolumeDown = 'ZVLDOWN';
  static String z2Mute(bool on) => on ? 'ZMT01' : 'ZMT00';
  static String z2Input(String code) => 'SLZ$code';

  // Tuner
  static String preset(int n) => 'PRS${hex2(n)}';
  static const presetUp = 'PRSUP';
  static const presetDown = 'PRSDOWN';
  static const tuneUp = 'TUNUP';
  static const tuneDown = 'TUNDOWN';

  /// Direct frequency. FM in MHz (87.5 -> `TUN08750`), AM in kHz
  /// (1080 -> `TUN01080`).
  static String tuneFm(double mhz) =>
      'TUN${(mhz * 100).round().toString().padLeft(5, '0')}';
  static String tuneAm(int khz) => 'TUN${khz.toString().padLeft(5, '0')}';

  // Network / USB playback
  static const play = 'NTCPLAY';
  static const pause = 'NTCPAUSE';
  static const stop = 'NTCSTOP';
  static const next = 'NTCTRUP';
  static const previous = 'NTCTRDN';

  /// Queries sent after connecting to learn the full state.
  static const initialQueries = <String>[
    'PWRQSTN', 'MVLQSTN', 'AMTQSTN', 'SLIQSTN', 'LMDQSTN',
    'ZPWQSTN', 'ZVLQSTN', 'ZMTQSTN', 'SLZQSTN',
    'TUNQSTN', 'PRSQSTN',
    'NTIQSTN', 'NATQSTN', 'NALQSTN', 'NSTQSTN',
  ];
}
