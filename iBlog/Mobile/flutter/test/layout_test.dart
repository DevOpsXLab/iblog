import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_api.dart';

/// Every main screen on a small phone (320×640) and with large text must lay
/// out without overflow; an overflow fails the test.
void main() {
  const routes = [
    '/', '/search', '/me', '/@bob', '/@bob/hello', '/tag/go', '/new-story', '/me/settings', '/me/stories',
    '/me/library', '/me/notifications', '/me/stats', '/me/publications', '/terms', '/auth/login', '/auth/register',
    '/forgot-password', '/verify-email', '/admin',
  ];
  for (final r in routes) {
    testWidgets('fits a small phone: $r', (tester) async {
      final api = readerApi(perms: ['stats.read', 'report.moderate', 'comment.moderate', 'user.ban']);
      api.json('GET /admin/stats', data({'users': 123456, 'posts': 99999, 'comments': 5, 'likes': 1200000}));
      api.json('GET /admin/analytics', data({'days': 30, 'wau': 7, 'mau': 20}));
      api.json('GET /me/2fa', data({'enabled': true, 'backup_codes_left': 8}));
      await boot(tester, api, size: const Size(320, 640), prefs: {'iblog.appMode': 'client'});
      if (r != '/') await go(tester, r);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('article with 1.3x text scale', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await boot(tester, readerApi(), size: const Size(360, 720));
    await go(tester, '/@bob/hello');
    expect(find.text('Post 10 title'), findsOneWidget);
  });
}
