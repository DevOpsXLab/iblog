/// Reading preferences: palette, typeface, text size, bold text, bionic
/// reading and focus mode. Pure data and rules only (mirrors the RN app).
library;

class Palette {
  const Palette(this.id, this.label, this.dark, this.lightC, this.lightgray, this.gray, this.darkC, this.secondary);
  final String id;
  final String label;

  /// true for dark palettes.
  final bool dark;

  /// Quartz tokens: lightC = page, darkC = ink, secondary = accent.
  final int lightC;
  final int lightgray;
  final int gray;
  final int darkC;
  final int secondary;
}

const palettes = <Palette>[
  Palette('galaxy', 'Galaxy', true, 0xff010208, 0xff1f2346, 0xffa6abd6, 0xffeceeff, 0xff9aa6ff),
  Palette('daylight', 'Daylight', false, 0xffeef1ff, 0xffd5dbf5, 0xff454d7a, 0xff0b1030, 0xff4b55d6),
  Palette('paper', 'Paper', false, 0xfff5f5f5, 0xffd4d4d4, 0xff525252, 0xff0a0a0a, 0xff171717),
  Palette('sepia', 'Sepia', false, 0xfff4ecd8, 0xffded0b0, 0xff6e624c, 0xff1f1a12, 0xff96601c),
  Palette('solarized', 'Solarized', false, 0xfffdf6e3, 0xffe6dcc3, 0xff5f6b6b, 0xff073642, 0xff8a6800),
  Palette('slate', 'Slate', false, 0xfff7f8fa, 0xffe2e5ea, 0xff5f6672, 0xff14171c, 0xff2f6f5e),
  Palette('cream', 'Cream', false, 0xfffbf7ef, 0xffe8e0d2, 0xff6b6255, 0xff1b1811, 0xff8a5a2b),
  Palette('linen', 'Linen', false, 0xfff6f4f0, 0xffe3e0d9, 0xff67645e, 0xff171613, 0xff5a5f52),
  Palette('sage', 'Sage', false, 0xfff0f4ee, 0xffdae2d6, 0xff5c6858, 0xff131a12, 0xff3f6b4f),
  Palette('graphite', 'Graphite', false, 0xffe5e5e5, 0xffc4c4c4, 0xff4a4a4a, 0xff0a0a0a, 0xff262626),
  Palette('newsprint', 'Newsprint', false, 0xfff2f2f0, 0xffdedede, 0xff626266, 0xff131315, 0xff2f4f7a),
  Palette('ink', 'Ink', true, 0xff0a0a0a, 0xff2e2e2e, 0xffa3a3a3, 0xffededed, 0xfff5f5f5),
  Palette('gruvbox', 'Gruvbox', true, 0xff1d2021, 0xff3c3836, 0xffa89984, 0xfffbf1c7, 0xfffabd2f),
  Palette('nord', 'Nord', true, 0xff2e3440, 0xff3b4252, 0xffa3adc2, 0xffeceff4, 0xff88c0d0),
  Palette('carbon', 'Carbon', true, 0xff171717, 0xff333333, 0xffa8a8a8, 0xfff5f5f5, 0xffe5e5e5),
  Palette('solarized-dark', 'Solarized Dark', true, 0xff002b36, 0xff0d3d49, 0xff93a8ae, 0xffeee8d5, 0xffb58900),
  Palette('one-dark', 'One Dark', true, 0xff282c34, 0xff3b414d, 0xffa2a9b6, 0xfff0f2f6, 0xff61afef),
  Palette('midnight', 'Midnight', true, 0xff10151f, 0xff232b3a, 0xff97a2b6, 0xffeef1f7, 0xff7aa2f7),
  Palette('mocha', 'Mocha', true, 0xff1e1a17, 0xff332c27, 0xffb0a090, 0xfff5ede4, 0xffd8a25e),
];

class Typeface {
  const Typeface(this.id, this.label, this.group, this.families);
  final String id;
  final String label;
  final String group;

  /// Platform font families tried in order (system fonts only; nothing is downloaded).
  final List<String> families;
}

const typefaces = <Typeface>[
  Typeface('source-serif', 'Serif', 'Serif', ['Georgia', 'Noto Serif', 'serif']),
  Typeface('newsreader', 'Times', 'Serif', ['Times New Roman', 'serif']),
  Typeface('system-sans', 'System Sans', 'Sans', []),
  Typeface('rounded', 'Rounded', 'Sans', ['SF Pro Rounded', 'sans-serif']),
  Typeface('mono', 'Monospace', 'Mono', ['Menlo', 'monospace']),
];

const typeStepMin = -2, typeStepMax = 4;

int _clamp(int n, int min, int max) => n < min ? min : (n > max ? max : n);

class ReadingPrefs {
  const ReadingPrefs({
    this.palette = 'galaxy',
    this.typeface = 'source-serif',
    this.typeStep = 0,
    this.bold = false,
    this.bionic = false,
    this.focus = false,
  });

  final String palette;
  final String typeface;
  final int typeStep;
  final bool bold;
  final bool bionic;
  final bool focus;

  static const defaults = ReadingPrefs();

  /// Repairs stored prefs: unknown ids fall back, steps clamp, flags coerce.
  static ReadingPrefs normalize(Object? raw) {
    final r = raw is Map ? raw : const {};
    final p = r['palette'];
    final f = r['typeface'];
    final s = r['typeStep'];
    return ReadingPrefs(
      palette: palettes.any((x) => x.id == p) ? p as String : defaults.palette,
      typeface: typefaces.any((x) => x.id == f) ? f as String : defaults.typeface,
      typeStep: _clamp(s is num ? s.truncate() : 0, typeStepMin, typeStepMax),
      bold: r['bold'] == true,
      bionic: r['bionic'] == true,
      focus: r['focus'] == true,
    );
  }

  ReadingPrefs copyWith({String? palette, String? typeface, int? typeStep, bool? bold, bool? bionic, bool? focus}) =>
      ReadingPrefs(
        palette: palette ?? this.palette,
        typeface: typeface ?? this.typeface,
        typeStep: _clamp(typeStep ?? this.typeStep, typeStepMin, typeStepMax),
        bold: bold ?? this.bold,
        bionic: bionic ?? this.bionic,
        focus: focus ?? this.focus,
      );

  Map<String, Object> toJson() =>
      {'palette': palette, 'typeface': typeface, 'typeStep': typeStep, 'bold': bold, 'bionic': bionic, 'focus': focus};
}

Palette paletteOf(String id) => palettes.firstWhere((p) => p.id == id, orElse: () => palettes.first);
Typeface typefaceOf(String id) => typefaces.firstWhere((t) => t.id == id, orElse: () => typefaces.first);

/// Article font size for a step (base 18 logical px on phones).
double articleFontSize(int step) => 18.0 + _clamp(step, typeStepMin, typeStepMax);

/// Characters to embolden in a word: 1 for ≤3, else the leading 40%.
int fixationLength(String word) => word.length <= 1 ? word.length : (word.length <= 3 ? 1 : (word.length * 0.4).ceil());

/// Bionic reading: wraps the leading part of each word (≥ `min` letters) in `**`.
/// Skips fenced code and leaves markdown syntax intact.
String bionicMarkdown(String md, {int min = 3}) {
  final out = StringBuffer();
  var inFence = false;
  final word = RegExp(r"(?<![\w*`\[(/#:.@])([\p{L}\p{N}][\p{L}\p{N}'’-]*)", unicode: true);
  for (final line in md.split('\n')) {
    if (line.trimLeft().startsWith('```')) inFence = !inFence;
    if (inFence || line.trimLeft().startsWith('```') || line.contains('](') || line.startsWith('    ')) {
      out.writeln(line);
      continue;
    }
    out.writeln(line.replaceAllMapped(word, (m) {
      final w = m[1]!;
      if (w.runes.length < min) return w;
      final cut = fixationLength(w);
      return '**${w.substring(0, cut)}**${w.substring(cut)}';
    }));
  }
  final s = out.toString();
  return md.endsWith('\n') ? s : s.substring(0, s.length - 1);
}
