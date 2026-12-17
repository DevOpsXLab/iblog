/// Markdown formatting for the plain-text editor toolbar.
/// Pure: text + selection in, text + selection out.
library;

enum Format { bold, italic, h2, h3, quote, code, codeblock, ul, ol, link }

typedef Sel = ({int start, int end});
typedef Edit = ({String text, Sel selection});

Edit _wrap(String t, Sel s, String left, String right, String placeholder) {
  final sel = t.substring(s.start, s.end);
  final inner = sel.isEmpty ? placeholder : sel;
  final text = t.substring(0, s.start) + left + inner + right + t.substring(s.end);
  final a = s.start + left.length;
  return (text: text, selection: (start: a, end: a + inner.length));
}

final _anyPrefix = RegExp(r'^(#{1,6} |> |- |\d+\. )');

/// Prefixes every line touched by the selection (toggles off when all lines already have it).
Edit _prefixLines(String t, Sel s, String Function(int) prefix, RegExp re) {
  final from = s.start == 0 ? 0 : t.lastIndexOf('\n', s.start - 1) + 1;
  final nl = t.indexOf('\n', s.end);
  final to = nl == -1 ? t.length : nl;
  final lines = t.substring(from, to).split('\n');
  final on = lines.every(re.hasMatch);
  final next = [
    for (var i = 0; i < lines.length; i++) on ? lines[i].replaceFirst(re, '') : prefix(i) + lines[i].replaceFirst(_anyPrefix, ''),
  ].join('\n');
  final text = t.substring(0, from) + next + t.substring(to);
  return (text: text, selection: (start: from, end: from + next.length));
}

Edit applyFormat(String text, Sel sel, Format f) {
  final lo = sel.start < sel.end ? sel.start : sel.end;
  final hi = sel.start < sel.end ? sel.end : sel.start;
  final Sel s = (start: lo < 0 ? 0 : lo, end: hi > text.length ? text.length : hi);
  switch (f) {
    case Format.bold:
      return _wrap(text, s, '**', '**', 'bold text');
    case Format.italic:
      return _wrap(text, s, '_', '_', 'italic text');
    case Format.code:
      return _wrap(text, s, '`', '`', 'code');
    case Format.codeblock:
      final before = s.start > 0 && text[s.start - 1] != '\n' ? '\n' : '';
      return _wrap(text, s, '$before```\n', '\n```\n', 'code');
    case Format.link:
      final picked = text.substring(s.start, s.end);
      final label = picked.isEmpty ? 'link text' : picked;
      final ins = '[$label](https://)';
      final t = text.substring(0, s.start) + ins + text.substring(s.end);
      final urlStart = s.start + label.length + 3;
      return (text: t, selection: (start: urlStart, end: urlStart + 8));
    case Format.h2:
      return _prefixLines(text, s, (_) => '## ', RegExp(r'^## '));
    case Format.h3:
      return _prefixLines(text, s, (_) => '### ', RegExp(r'^### '));
    case Format.quote:
      return _prefixLines(text, s, (_) => '> ', RegExp(r'^> '));
    case Format.ul:
      return _prefixLines(text, s, (_) => '- ', RegExp(r'^- '));
    case Format.ol:
      return _prefixLines(text, s, (i) => '${i + 1}. ', RegExp(r'^\d+\. '));
  }
}

/// Inserts an image at the cursor on its own line.
Edit insertImage(String text, Sel sel, String url, [String alt = 'image']) {
  final before = sel.start > 0 && text[sel.start - 1] != '\n' ? '\n' : '';
  final ins = '$before![$alt]($url)\n';
  final t = text.substring(0, sel.start) + ins + text.substring(sel.end);
  final at = sel.start + ins.length;
  return (text: t, selection: (start: at, end: at));
}

int wordCount(String s) => s.trim().isEmpty ? 0 : s.trim().split(RegExp(r'\s+')).length;
