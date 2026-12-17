import 'en.dart';
import 'ru.dart';
import 'uz.dart';

const langs = ['uz', 'ru', 'en'];
const langLabels = {'uz': 'O‘zbekcha', 'ru': 'Русский', 'en': 'English'};

const _dicts = {'en': en, 'ru': ru, 'uz': uz};

/// Normalises a device or stored locale to a supported language.
String pickLang(String? raw) {
  final l = (raw ?? '').toLowerCase().split(RegExp('[-_]')).first;
  return langs.contains(l) ? l : 'uz';
}

/// Looks up `key` in `lang`, falling back to English, then the key itself.
/// `{name}` placeholders are filled from `vars`.
String translate(String lang, String key, [Map<String, Object> vars = const {}]) {
  var s = _dicts[lang]?[key] ?? en[key] ?? key;
  vars.forEach((k, v) => s = s.replaceAll('{$k}', '$v'));
  return s;
}
