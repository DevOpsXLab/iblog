import 'package:intl/intl.dart';

/// "Oct 6" this year, "Oct 6, 2025" otherwise; "" when unparsable.
String shortDate(String? iso, [String lang = 'en', DateTime? now]) {
  final d = iso == null ? null : DateTime.tryParse(iso)?.toLocal();
  if (d == null) return '';
  final n = now ?? DateTime.now();
  return (d.year == n.year ? DateFormat.MMMd(lang) : DateFormat.yMMMd(lang)).format(d);
}

/// "5m", "3h", "2d" for recent times, else [shortDate].
String ago(String? iso, [String lang = 'en', DateTime? now]) {
  final d = iso == null ? null : DateTime.tryParse(iso)?.toLocal();
  if (d == null) return '';
  final diff = (now ?? DateTime.now()).difference(d);
  if (diff.inMinutes < 1) return 'now';
  if (diff.inHours < 1) return '${diff.inMinutes}m';
  if (diff.inDays < 1) return '${diff.inHours}h';
  if (diff.inDays < 7) return '${diff.inDays}d';
  return shortDate(iso, lang, now);
}

/// 1234 -> "1.2K", 2500000 -> "2.5M".
String compact(int n) {
  if (n < 1000) return '$n';
  if (n < 1000000) return '${_one(n / 1000)}K';
  return '${_one(n / 1000000)}M';
}

String _one(double v) {
  final s = v.toStringAsFixed(1);
  return s.endsWith('.0') ? s.substring(0, s.length - 2) : s;
}

String readTime(int minutes) => '${minutes < 1 ? 1 : minutes} min';

/// Plain-text preview of a markdown body, cut at a word boundary.
String excerpt(String md, [int max = 160]) {
  final text = md
      .replaceAll(RegExp(r'```[\s\S]*?```'), ' ')
      .replaceAll(RegExp(r'!\[[^\]]*\]\([^)]*\)'), ' ')
      .replaceAllMapped(RegExp(r'\[([^\]]*)\]\([^)]*\)'), (m) => m[1]!)
      .replaceAll(RegExp(r'[`*_>#~]'), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  if (text.length <= max) return text;
  final cut = text.substring(0, max);
  final sp = cut.lastIndexOf(' ');
  return '${(sp > 0 ? cut.substring(0, sp) : cut).trimRight()}…';
}

/// Up to two initials from a name; "?" when empty.
String initials(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).take(2);
  final s = parts.map((p) => p.characters.first.toUpperCase()).join();
  return s.isEmpty ? '?' : s;
}

extension on String {
  Iterable<String> get characters => runes.map(String.fromCharCode);
}
