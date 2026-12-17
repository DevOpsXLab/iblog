import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iblog_mobile/app/app.dart';
import 'package:iblog_mobile/contexts/admin/domain/admin.dart';
import 'package:iblog_mobile/shared/http/client.dart';
import 'package:iblog_mobile/shared/providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Serves a fixed JSON body per path; unknown paths get an empty page.
class _Api implements HttpClientAdapter {
  _Api(this.routes);
  final Map<String, Object> routes;

  @override
  Future<ResponseBody> fetch(RequestOptions o, Stream<Uint8List>? body, Future<void>? cancel) async {
    final hit = routes[o.uri.path.replaceFirst('/api', '')];
    return ResponseBody.fromString(jsonEncode(hit ?? {'data': [], 'meta': {}}), 200, headers: {
      Headers.contentTypeHeader: ['application/json'],
    });
  }

  @override
  void close({bool force = false}) {}
}

Map<String, Object> _guard(List<Map<String, Object>> perms, {bool wildcard = false}) => {
      'data': {
        'roles': [
          {'name': 'r', 'wildcard': wildcard, 'permissions': perms},
        ],
      },
    };

const _me = {
  'data': {'id': 1, 'username': 'ali', 'created_at': '2026-01-01T00:00:00Z'},
};

Future<void> _boot(WidgetTester tester, Map<String, Object> guard) async {
  SharedPreferences.setMockInitialValues({'iblog.lang': 'en'});
  final prefs = await SharedPreferences.getInstance();
  final tokens = TokenStore(MemoryTokenPersistence(), const StoredToken('t', 'x'));
  final api = _Api({
    '/me': _me,
    '/guard/auth/me': guard,
    '/admin/stats': {
      'data': {'users': 12, 'posts': 34, 'comments': 5, 'likes': 1200},
    },
    '/admin/analytics': {
      'data': {'days': 30, 'wau': 7, 'mau': 20},
    },
    '/me/notifications': {'data': [], 'meta': {'unread': 0}},
  });
  await tester.pumpWidget(ProviderScope(
    overrides: [
      sharedPrefsProvider.overrideWithValue(prefs),
      tokenStoreProvider.overrideWithValue(tokens),
      httpProvider.overrideWithValue(HttpClient(tokens: tokens, locale: () => 'en', baseUrl: 'http://t/api', dio: Dio()..httpClientAdapter = api)),
    ],
    child: const IBlogApp(),
  ));
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  group('permissions', () {
    test('admin needs one admin permission; wildcard grants all', () {
      expect(PermissionSet.fromGuard(_guard([{'resource': 'post', 'action': 'create'}])['data']).isAdmin, isFalse);
      expect(PermissionSet.fromGuard(_guard([{'resource': 'report', 'action': 'moderate'}])['data']).isAdmin, isTrue);
      final all = PermissionSet.fromGuard(_guard([], wildcard: true)['data']);
      expect(all.can('anything.at_all'), isTrue);
      expect(PermissionSet.fromGuard(null).isAdmin, isFalse);
    });

    test('report decisions never remove on dismiss or for users', () {
      const post = Report(id: 1, targetType: 'post', targetId: 4);
      const user = Report(id: 2, targetType: 'user', targetId: 9);
      expect(post.decision('resolved', true), {'status': 'resolved', 'remove_content': true});
      expect(post.decision('dismissed', true)['remove_content'], false);
      expect(user.decision('resolved', true)['remove_content'], false);
    });

    test('funnel, read time and sanction rules', () {
      final f = funnelRates({'visit': 100, 'signup_open': 20, 'signup': 5});
      expect(f[1].rate, 20);
      expect(f[2].rate, 25);
      expect(f[3].rate, 0);
      expect(readSeconds(125), '2m 05s');
      expect(validateSanction('banned', ' ', null), isNotNull);
      expect(validateSanction('suspended', 'spam', DateTime(2000)), isNotNull);
      expect(validateSanction('banned', 'spam', null), isNull);
    });
  });

  testWidgets('admin role opens the admin panel', (tester) async {
    await _boot(tester, _guard([{'resource': 'stats', 'action': 'read'}]));
    expect(find.text('Admin · Dashboard'), findsOneWidget);
    expect(find.text('34'), findsOneWidget); // stories tile
  });

  testWidgets('reader role opens the client app', (tester) async {
    await _boot(tester, _guard([{'resource': 'post', 'action': 'create'}]));
    expect(find.textContaining('Admin'), findsNothing);
    expect(find.text('For you'), findsOneWidget);
  });
}
