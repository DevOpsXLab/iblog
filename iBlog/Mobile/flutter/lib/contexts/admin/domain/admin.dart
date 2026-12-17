import '../../../shared/http/page.dart';

/// Effective permissions: union of role permissions as "resource.action".
class PermissionSet {
  const PermissionSet({this.all = false, this.codes = const {}});
  final bool all;
  final Set<String> codes;

  static const none = PermissionSet();

  /// GET /guard/auth/me → `{roles: [{wildcard, permissions: [{resource, action}]}]}`.
  factory PermissionSet.fromGuard(Object? data) {
    final roles = asMap(data)['roles'];
    if (roles is! List) return none;
    var all = false;
    final codes = <String>{};
    for (final r in roles.whereType<Map<String, dynamic>>()) {
      if (r['wildcard'] == true) all = true;
      for (final p in asList(r['permissions'], (m) => m)) {
        codes.add('${asStr(p['resource'])}.${asStr(p['action'])}');
      }
    }
    return PermissionSet(all: all, codes: codes);
  }

  bool can(String code) => all || codes.contains(code);
  bool canAny(Iterable<String> list) => list.isEmpty || list.any(can);

  /// Holding any admin permission makes the account an admin-panel user.
  bool get isAdmin => canAny(adminPermissions);
}

/// Same list as the web admin (Frontend/Admin/react identity/domain/permissions.ts).
const adminPermissions = [
  'stats.read',
  'report.moderate',
  'comment.moderate',
  'user.read',
  'user.ban',
  'category.write',
  'label.write',
  'role.read',
  'policy.read',
  'audit.read',
  'session.read',
];

class SiteStats {
  const SiteStats({this.posts = 0, this.comments = 0, this.likes = 0, this.categories = 0, this.users = 0});
  factory SiteStats.fromJson(Map<String, dynamic> j) => SiteStats(
        posts: asInt(j['posts']),
        comments: asInt(j['comments']),
        likes: asInt(j['likes']),
        categories: asInt(j['categories']),
        users: asInt(j['users']),
      );
  final int posts, comments, likes, categories, users;
}

typedef DayCount = ({String day, int count});
typedef KeyCount = ({String key, int count});

/// GET /admin/analytics: DAU, funnel, retention and read time.
class ProductReport {
  const ProductReport({
    this.dau = const [],
    this.wau = 0,
    this.mau = 0,
    this.signups = const [],
    this.avgReadSeconds = 0,
    this.funnel = const {},
    this.retention = const (cohort: 0, d1: 0.0, d7: 0.0, d30: 0.0),
    this.topPaths = const [],
  });

  factory ProductReport.fromJson(Map<String, dynamic> j) {
    List<DayCount> days(Object? v) => asList(v, (m) => (day: asStr(m['day']), count: asInt(m['count'])));
    final r = asMap(j['retention']);
    return ProductReport(
      dau: days(j['dau']),
      wau: asInt(j['wau']),
      mau: asInt(j['mau']),
      signups: days(j['signups']),
      avgReadSeconds: asDouble(j['avg_read_seconds']),
      funnel: {for (final f in asList(j['funnel'], (m) => m)) asStr(f['step']): asInt(f['count'])},
      retention: (cohort: asInt(r['cohort']), d1: asDouble(r['d1']), d7: asDouble(r['d7']), d30: asDouble(r['d30'])),
      topPaths: asList(j['top_paths'], (m) => (key: asStr(m['key']), count: asInt(m['count']))),
    );
  }

  final List<DayCount> dau;
  final int wau, mau;
  final List<DayCount> signups;
  final double avgReadSeconds;
  final Map<String, int> funnel;
  final ({int cohort, double d1, double d7, double d30}) retention;
  final List<KeyCount> topPaths;

  /// DAU/MAU stickiness, percent.
  int get stickiness => mau == 0 || dau.isEmpty ? 0 : (dau.last.count * 100 / mau).round();
}

const funnelSteps = ['visit', 'signup_open', 'signup', 'first_publish'];

/// Each funnel step with conversion from the previous step (percent, 0 for the first).
List<({String step, int count, int rate})> funnelRates(Map<String, int> funnel) => [
      for (var i = 0; i < funnelSteps.length; i++)
        (
          step: funnelSteps[i],
          count: funnel[funnelSteps[i]] ?? 0,
          rate: i == 0 || (funnel[funnelSteps[i - 1]] ?? 0) == 0
              ? 0
              : ((funnel[funnelSteps[i]] ?? 0) * 100 / funnel[funnelSteps[i - 1]]!).round(),
        ),
    ];

/// "2m 05s" style read time.
String readSeconds(double seconds) {
  final s = seconds.round();
  final m = s ~/ 60;
  return m > 0 ? '${m}m ${(s % 60).toString().padLeft(2, '0')}s' : '${s}s';
}

class Report {
  const Report({
    required this.id,
    this.reporter = '',
    required this.targetType,
    required this.targetId,
    this.reason = '',
    this.note = '',
    this.status = 'open',
    this.createdAt = '',
    this.reports = 0,
  });

  factory Report.fromJson(Map<String, dynamic> j) => Report(
        id: asInt(j['id']),
        reporter: asStr(j['reporter']),
        targetType: asStr(j['target_type']),
        targetId: asInt(j['target_id']),
        reason: asStr(j['reason']),
        note: asStr(j['note']),
        status: asStr(j['status'], 'open'),
        createdAt: asStr(j['created_at']),
        reports: asInt(j['reports']),
      );

  final int id;
  final String reporter, targetType;
  final int targetId;
  final String reason, note, status, createdAt;

  /// Open reports on the same target.
  final int reports;

  bool get canDecide => status == 'open';

  /// Content removal only for posts and comments when resolving.
  bool canRemoveContent(String decision) => decision == 'resolved' && targetType != 'user';

  /// PUT /admin/reports/{id} body; never removes on dismiss.
  Map<String, Object> decision(String status, bool removeContent) =>
      {'status': status, 'remove_content': removeContent && canRemoveContent(status)};
}

class AdminUser {
  const AdminUser({required this.id, required this.username, this.displayName = '', this.email = '', this.avatarUrl = '', this.roles = const [], this.createdAt = ''});
  factory AdminUser.fromJson(Map<String, dynamic> j) => AdminUser(
        id: asInt(j['id']),
        username: asStr(j['username']),
        displayName: asStr(j['display_name']),
        email: asStr(j['email']),
        avatarUrl: asStr(j['avatar_url']),
        roles: asStrings(j['roles']),
        createdAt: asStr(j['created_at']),
      );
  final int id;
  final String username, displayName, email, avatarUrl;
  final List<String> roles;
  final String createdAt;
  String get name => displayName.trim().isEmpty ? username : displayName.trim();
}

class Sanction {
  const Sanction({required this.userId, this.username = '', required this.kind, this.reason = '', this.until, this.createdAt = ''});
  factory Sanction.fromJson(Map<String, dynamic> j) => Sanction(
        userId: asInt(j['user_id']),
        username: asStr(j['username']),
        kind: asStr(j['kind'], 'banned'),
        reason: asStr(j['reason']),
        until: asStrOrNull(j['until']),
        createdAt: asStr(j['created_at']),
      );
  final int userId;
  final String username;

  /// banned | suspended
  final String kind;
  final String reason;
  final String? until;
  final String createdAt;

  bool isActive(DateTime now) {
    if (kind != 'suspended' || until == null) return true;
    final u = DateTime.tryParse(until!);
    return u == null || u.isAfter(now);
  }
}

/// Mirrors sanction.New on the server. null means valid.
String? validateSanction(String kind, String reason, DateTime? until, [DateTime? now]) {
  final r = reason.trim();
  if (r.isEmpty) return 'Give a reason';
  if (r.length > 500) return 'Reason is too long';
  if (kind == 'suspended') {
    if (until == null) return 'Pick an end date';
    if (!until.isAfter(now ?? DateTime.now())) return 'End date must be in the future';
  }
  return null;
}
