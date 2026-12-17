import '../../../shared/http/page.dart';

class MfaStatus {
  const MfaStatus(this.enabled, this.backupCodesLeft);
  factory MfaStatus.fromJson(Map<String, dynamic> j) => MfaStatus(asBool(j['enabled']), asInt(j['backup_codes_left']));
  final bool enabled;
  final int backupCodesLeft;
}

/// Backup codes arrive as `{backup_codes: [...]}` or a bare array.
List<String> parseBackupCodes(Object? data) => data is Map ? asStrings(data['backup_codes']) : asStrings(data);

/// Groups a TOTP secret in fours for manual entry: "ABCD EFGH …".
String groupSecret(String s) {
  final c = s.replaceAll(RegExp(r'\s+'), '');
  final out = StringBuffer();
  for (var i = 0; i < c.length; i += 4) {
    if (i > 0) out.write(' ');
    out.write(c.substring(i, i + 4 > c.length ? c.length : i + 4));
  }
  return out.toString();
}

/// Only render a QR for a well-formed TOTP provisioning URI (otpauth://totp/...?secret=...).
bool isTotpUri(String u) {
  if (u.length > 2048) return false;
  final m = RegExp(r'^otpauth://totp/[^?]+\?(.*)$', caseSensitive: false).firstMatch(u);
  return m != null && RegExp(r'(^|&)secret=[A-Z2-7]+=*(&|$)', caseSensitive: false).hasMatch(m[1] ?? '');
}

class Device {
  const Device({required this.id, this.ip = '', this.userAgent = '', this.createdAt = '', this.lastSeenAt = '', this.current = false});

  factory Device.fromJson(Map<String, dynamic> j) => Device(
        id: asStr(j['id']),
        ip: asStr(j['ip']),
        userAgent: asStr(j['user_agent']),
        createdAt: asStr(j['created_at']),
        lastSeenAt: asStr(j['last_seen_at']),
        current: asBool(j['current']),
      );

  final String id, ip, userAgent, createdAt, lastSeenAt;
  final bool current;
}

/// "Chrome on macOS" from a user agent; falls back to "Unknown device".
String describeDevice(String ua) {
  if (ua.isEmpty) return 'Unknown device';
  bool has(String p) => RegExp(p).hasMatch(ua);
  final browser = has(r'Edg/')
      ? 'Edge'
      : has(r'OPR/')
          ? 'Opera'
          : has(r'Firefox/')
              ? 'Firefox'
              : has(r'Chrome/')
                  ? 'Chrome'
                  : has(r'Safari/')
                      ? 'Safari'
                      : has(r'curl/')
                          ? 'curl'
                          : has(r'Dart/|dart:io')
                              ? 'iBlog app'
                              : '';
  final os = has(r'iPhone|iPad')
      ? 'iOS'
      : has(r'Android')
          ? 'Android'
          : has(r'Mac OS X|Macintosh')
              ? 'macOS'
              : has(r'Windows')
                  ? 'Windows'
                  : has(r'Linux')
                      ? 'Linux'
                      : '';
  if (browser.isNotEmpty && os.isNotEmpty) return '$browser on $os';
  if (browser.isNotEmpty) return browser;
  if (os.isNotEmpty) return os;
  return ua.length > 40 ? ua.substring(0, 40) : ua;
}

/// mobile | tablet | desktop | cli | unknown; drives the session icon.
String deviceKind(String ua) {
  if (ua.isEmpty) return 'unknown';
  if (RegExp(r'curl/|Wget|HTTPie|PostmanRuntime|Go-http-client|python-requests|okhttp|bot|spider', caseSensitive: false).hasMatch(ua)) {
    return 'cli';
  }
  if (RegExp(r'iPad|Tablet|PlayBook|Silk|Android(?!.*Mobile)', caseSensitive: false).hasMatch(ua)) return 'tablet';
  if (RegExp(r'Mobi|iPhone|iPod|Android|Windows Phone', caseSensitive: false).hasMatch(ua)) return 'mobile';
  if (RegExp(r'Windows|Macintosh|Mac OS X|Linux|CrOS|X11').hasMatch(ua)) return 'desktop';
  return 'unknown';
}

class Hidden {
  const Hidden(this.kind, this.target, this.createdAt);
  factory Hidden.fromJson(Map<String, dynamic> j) => Hidden(asStr(j['kind']), asStr(j['target']), asStr(j['created_at']));

  /// post | author | tag
  final String kind;
  final String target, createdAt;
}
