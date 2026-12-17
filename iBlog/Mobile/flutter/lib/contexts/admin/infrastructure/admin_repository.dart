import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/http/client.dart';
import '../../../shared/providers.dart';
import '../../engagement/domain/engagement.dart';
import '../domain/admin.dart';

final adminRepositoryProvider = Provider((ref) => AdminRepository(ref.watch(httpProvider)));

String _e(String s) => Uri.encodeComponent(s);

class AdminRepository {
  AdminRepository(this.http);
  final HttpClient http;

  Future<PermissionSet> permissions() => http.get('/guard/auth/me', (b) => PermissionSet.fromGuard(dataOf(b)));

  Future<SiteStats> stats() => http.get('/admin/stats', (b) => dataObj(b, SiteStats.fromJson));
  Future<ProductReport> analytics(int days) =>
      http.get('/admin/analytics', (b) => dataObj(b, ProductReport.fromJson), query: {'days': days});

  /// status: open | resolved | dismissed | all
  Future<Paged<Report>> reports(String status, PageRequest r) => http.get(
        '/admin/reports',
        (b) => Paged.parse(b, Report.fromJson),
        query: {...r.query, 'status': status == 'all' ? null : status},
      );
  Future<Report> decide(Report r, String status, bool removeContent) =>
      http.send('/admin/reports/${r.id}', 'PUT', (b) => dataObj(b, Report.fromJson), body: r.decision(status, removeContent));

  Future<Paged<Comment>> comments(PageRequest r) => http.get('/admin/comments', (b) => Paged.parse(b, Comment.fromJson), query: r.query);
  Future<void> deleteComment(int id) => http.call('/comments/$id', method: 'DELETE');

  Future<Paged<AdminUser>> users(String q, PageRequest r) =>
      http.get('/admin/users', (b) => Paged.parse(b, AdminUser.fromJson), query: {...r.query, 'q': q});
  Future<Paged<Sanction>> bans(PageRequest r) => http.get('/admin/bans', (b) => Paged.parse(b, Sanction.fromJson), query: r.query);

  /// Current sanction, or null when the user has none (404).
  Future<Sanction?> ban(String username) async {
    try {
      return await http.get('/admin/users/${_e(username)}/ban', (b) => dataObj(b, Sanction.fromJson));
    } on ApiError catch (e) {
      if (e.isNotFound) return null;
      rethrow;
    }
  }

  /// No `until` is a permanent ban; with `until` it is a suspension.
  Future<Sanction> putBan(String username, String reason, DateTime? until) => http.send(
        '/admin/users/${_e(username)}/ban',
        'PUT',
        (b) => dataObj(b, Sanction.fromJson),
        body: {'reason': reason.trim(), if (until != null) 'until': until.toUtc().toIso8601String()},
      );
  Future<void> liftBan(String username) => http.call('/admin/users/${_e(username)}/ban', method: 'DELETE');
}
