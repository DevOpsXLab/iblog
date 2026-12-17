import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_api.dart';

void main() {
  group('auth', () {
    testWidgets('signed out sees latest feed and can sign in', (tester) async {
      final api = readerApi();
      api.json('POST /auth/login', data({'token': 'new', 'expires_at': 'x', 'user': user()}));
      final (_, tokens) = await boot(tester, api, signedIn: false);
      expect(find.text('Post 10 title'), findsOneWidget);
      expect(find.text('For you'), findsNothing);

      await tester.tap(find.text('Sign in').first);
      await settle(tester);
      await tester.enterText(find.byType(TextFormField).at(0), 'ali');
      await tester.enterText(find.byType(TextFormField).at(1), 'secret123');
      await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
      await settle(tester);

      expect(api.called('POST', '/auth/login').single.body, {'login': 'ali', 'password': 'secret123'});
      expect(tokens.get()!.token, 'new');
      expect(find.text('For you'), findsOneWidget);
    });

    testWidgets('empty form shows validation, no request', (tester) async {
      final api = readerApi();
      await boot(tester, api, signedIn: false);
      await go(tester, '/auth/login');
      await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
      await settle(tester);
      expect(find.text('Required'), findsNWidgets(2));
      expect(api.called('POST', '/auth/login'), isEmpty);
    });

    testWidgets('wrong password shows a message', (tester) async {
      final api = readerApi();
      api.json('POST /auth/login', {'title': 'Unauthorized', 'status': 401}, 401);
      final (_, tokens) = await boot(tester, api, signedIn: false);
      await go(tester, '/auth/login');
      await tester.enterText(find.byType(TextFormField).at(0), 'ali');
      await tester.enterText(find.byType(TextFormField).at(1), 'bad');
      await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
      await settle(tester);
      expect(find.text('Wrong email/username or password.'), findsOneWidget);
      expect(tokens.get(), isNull);
    });

    testWidgets('two-factor sign in', (tester) async {
      final api = readerApi();
      api.json('POST /auth/login', data({'mfa_required': true, 'mfa_token': 'm1'}));
      api.json('POST /auth/login/2fa', data({'token': 'new', 'expires_at': 'x', 'user': user()}));
      final (_, tokens) = await boot(tester, api, signedIn: false);
      await go(tester, '/auth/login');
      await tester.enterText(find.byType(TextFormField).at(0), 'ali');
      await tester.enterText(find.byType(TextFormField).at(1), 'secret123');
      await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
      await settle(tester);
      expect(find.text('Authentication code'), findsOneWidget);
      await tester.enterText(find.byType(TextFormField).first, '123456');
      await tester.tap(find.widgetWithText(FilledButton, 'Verify'));
      await settle(tester);
      expect(api.called('POST', '/auth/login/2fa').single.body, {'mfa_token': 'm1', 'code': '123456'});
      expect(tokens.get()!.token, 'new');
    });

    testWidgets('register validates then sends honeypot-empty body', (tester) async {
      final api = readerApi();
      api.json('POST /auth/register', data({'token': 'new', 'expires_at': 'x', 'user': user()}));
      final (_, tokens) = await boot(tester, api, signedIn: false);
      await go(tester, '/auth/register');
      await tester.enterText(find.byType(TextFormField).at(0), 'a');
      await tester.enterText(find.byType(TextFormField).at(1), 'nope');
      await tester.enterText(find.byType(TextFormField).at(2), 'short');
      await tester.tap(find.widgetWithText(FilledButton, 'Sign up'));
      await settle(tester);
      expect(find.text('3–32 letters, digits or _'), findsOneWidget);
      expect(find.text('Enter a valid email'), findsOneWidget);
      expect(find.text('At least 8 characters'), findsOneWidget);

      await tester.enterText(find.byType(TextFormField).at(0), 'new_user');
      await tester.enterText(find.byType(TextFormField).at(1), 'n@x.uz');
      await tester.enterText(find.byType(TextFormField).at(2), 'longenough');
      await tester.tap(find.widgetWithText(FilledButton, 'Sign up'));
      await settle(tester);
      expect(api.called('POST', '/auth/register').single.body, {'username': 'new_user', 'email': 'n@x.uz', 'password': 'longenough', 'website': ''});
      expect(tokens.get(), isNotNull);
    });

    testWidgets('protected route sends a signed-out reader to sign in', (tester) async {
      await boot(tester, readerApi(), signedIn: false);
      await go(tester, '/me/settings');
      expect(find.text('Sign in to iBlog'), findsOneWidget);
    });

    testWidgets('expired session signs out after a failed refresh', (tester) async {
      final api = readerApi();
      api.json('GET /me', {'title': 'expired'}, 401);
      api.json('GET /guard/auth/me', {'title': 'expired'}, 401);
      api.json('POST /auth/refresh', {'title': 'no'}, 401);
      final (_, tokens) = await boot(tester, api);
      expect(tokens.get(), isNull);
      expect(api.called('POST', '/auth/refresh'), isNotEmpty);
    });

    testWidgets('sign out clears the token', (tester) async {
      final (api, tokens) = await boot(tester, readerApi());
      await tester.tap(find.text('Me'));
      await settle(tester);
      await tester.scrollUntilVisible(find.text('Sign out'), 300);
      await tester.tap(find.text('Sign out'));
      await settle(tester);
      expect(api.called('POST', '/auth/logout'), hasLength(1));
      expect(tokens.get(), isNull);
    });
  });

  group('reading', () {
    testWidgets('article renders markdown, claps batch, bookmark toggles', (tester) async {
      final api = readerApi();
      api.on('POST /posts/:id/clap', (_, b) => (200, data({...post(), 'claps': 3 + (b!['count'] as int), 'my_claps': b['count']})));
      await boot(tester, api);
      await go(tester, '/@bob/hello');
      expect(find.text('Post 10 title'), findsOneWidget);
      expect(find.text('Heading'), findsOneWidget);
      expect(find.text('Bob'), findsWidgets);
      expect(api.called('POST', '/posts/10/view'), hasLength(1));

      final clap = find.byIcon(Icons.back_hand_outlined);
      await tester.tap(clap);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.byIcon(Icons.back_hand));
      await tester.pump(const Duration(milliseconds: 900));
      await settle(tester);
      expect(api.called('POST', '/posts/10/clap').single.body, {'count': 2});
      expect(find.text('5'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.bookmark_border));
      await settle(tester);
      expect(api.called('POST', '/posts/10/bookmark'), hasLength(1));
      expect(find.byIcon(Icons.bookmark), findsOneWidget);
    });

    testWidgets('signed-out clap asks to sign in', (tester) async {
      final api = readerApi();
      await boot(tester, api, signedIn: false);
      await go(tester, '/p/hello');
      await tester.tap(find.byIcon(Icons.back_hand_outlined));
      await settle(tester);
      expect(find.text('Sign in to iBlog'), findsOneWidget);
      expect(api.called('POST', '/posts/10/clap'), isEmpty);
    });

    testWidgets('missing story shows not found', (tester) async {
      final api = readerApi();
      api.json('GET /slug/:slug', {'title': 'not found'}, 404);
      await boot(tester, api);
      await go(tester, '/p/nope');
      expect(find.text('Page not found'), findsOneWidget);
    });

    testWidgets('responses: thread, post a reply', (tester) async {
      final api = readerApi();
      api.json('GET /posts/:id/comments', page([
        {'id': 1, 'post_id': 10, 'author': 'cat', 'text': 'Great read', 'created_at': '2026-10-02T00:00:00Z'},
        {'id': 2, 'post_id': 10, 'parent_id': 1, 'author': 'bob', 'text': 'Thanks!', 'created_at': '2026-10-03T00:00:00Z'},
      ]));
      api.json('POST /posts/:id/comments', data({'id': 3, 'post_id': 10, 'text': 'Me too', 'created_at': 'x'}));
      await boot(tester, api);
      await go(tester, '/p/hello');
      await tester.tap(find.byIcon(Icons.chat_bubble_outline).first);
      await settle(tester);
      expect(find.text('Great read'), findsOneWidget);
      expect(find.text('Thanks!'), findsOneWidget);
      await tester.enterText(find.widgetWithText(TextField, 'What are your thoughts?'), 'Me too');
      await tester.tap(find.widgetWithText(FilledButton, 'Respond'));
      await settle(tester);
      expect(api.called('POST', '/posts/10/comments').single.body, {'text': 'Me too'});
    });

    testWidgets('search queries the API', (tester) async {
      final api = readerApi();
      await boot(tester, api);
      await tester.tap(find.text('Search'));
      await settle(tester);
      expect(find.textContaining('go'), findsWidgets); // topics
      await tester.enterText(find.byType(TextField).first, 'flutter');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await settle(tester);
      expect(api.calls.where((c) => c.path == '/posts' && c.query['q'] == 'flutter'), isNotEmpty);
    });

    testWidgets('profile follow', (tester) async {
      final api = readerApi();
      await boot(tester, api);
      await go(tester, '/@bob');
      expect(find.text('@bob'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Follow'));
      await settle(tester);
      expect(api.called('POST', '/users/bob/follow'), hasLength(1));
    });

    testWidgets('language switch changes the UI', (tester) async {
      await boot(tester, readerApi());
      await tester.tap(find.text('Me'));
      await settle(tester);
      await tester.scrollUntilVisible(find.text('O‘zbekcha'), 300);
      await tester.tap(find.text('O‘zbekcha'));
      await settle(tester);
      expect(find.text('Qidiruv'), findsOneWidget);
    });
  });

  group('writing', () {
    testWidgets('publish without a body is blocked, draft saves', (tester) async {
      final api = readerApi();
      api.on('POST /posts', (_, b) => (201, data({...post(id: 50, slug: 'mine', author: 'ali', userId: 1, status: 'draft'), 'title': b!['title']})));
      api.json('GET /posts/:id', data(post(id: 50, slug: 'mine', author: 'ali', userId: 1, status: 'draft')));
      await boot(tester, api);
      await tester.tap(find.text('Write'));
      await settle(tester);
      await tester.enterText(find.widgetWithText(TextField, 'Title'), 'My first story');
      await tester.tap(find.widgetWithText(FilledButton, 'Publish'));
      await settle(tester);
      expect(find.text('Write something before publishing'), findsWidgets);
      expect(api.called('POST', '/posts'), isEmpty);

      await tester.tap(find.byTooltip('Save draft'));
      await settle(tester);
      final body = api.called('POST', '/posts').single.body!;
      expect(body['title'], 'My first story');
      expect(body['status'], 'draft');
      expect(body['publish_at'], isNull);
    });

    testWidgets('editor toolbar formats markdown', (tester) async {
      await boot(tester, readerApi());
      await go(tester, '/new-story');
      final bodyField = find.widgetWithText(TextField, 'Tell your story… (Markdown)');
      await tester.enterText(bodyField, 'word');
      final ctl = tester.widget<TextField>(bodyField).controller!;
      ctl.selection = const TextSelection(baseOffset: 0, extentOffset: 4);
      await tester.tap(find.byTooltip('Bold'));
      await settle(tester, 2);
      expect(ctl.text, '**word**');
    });
  });

  group('account', () {
    testWidgets('notifications mark all read', (tester) async {
      final api = readerApi();
      api.json('GET /me/notifications', {
        'data': [
          {'id': 1, 'type': 'follow', 'actor': 'cat', 'created_at': '2026-10-01T00:00:00Z'},
        ],
        'meta': {'unread': 1},
      });
      await boot(tester, api);
      expect(find.text('1'), findsOneWidget); // tab badge
      await go(tester, '/me/notifications');
      expect(find.text('cat followed you'), findsOneWidget);
      await tester.tap(find.text('Mark all read'));
      await settle(tester);
      expect(api.called('POST', '/me/notifications/read').single.body, {'all': true});
    });

    testWidgets('2FA setup shows the key and enables with a code', (tester) async {
      final api = readerApi();
      api.json('GET /me/2fa', data({'enabled': false}));
      api.json('POST /me/2fa/setup', data({'secret': 'JBSWY3DPEHPK3PXP', 'otpauth_url': 'otpauth://totp/iBlog:ali?secret=JBSWY3DPEHPK3PXP'}));
      api.json('POST /me/2fa/enable', data({'backup_codes': ['aaaa-1111', 'bbbb-2222']}));
      await boot(tester, api);
      await go(tester, '/me/settings');
      await tester.tap(find.text('Two-factor authentication'));
      await settle(tester);
      await tester.tap(find.text('Set up'));
      await settle(tester);
      expect(find.text('JBSW Y3DP EHPK 3PXP'), findsOneWidget);
      await tester.enterText(find.widgetWithText(TextField, '6-digit code'), '123456');
      await tester.tap(find.text('Turn on'));
      await settle(tester);
      expect(api.called('POST', '/me/2fa/enable').single.body, {'code': '123456'});
      expect(find.textContaining('aaaa-1111'), findsOneWidget);
    });

    testWidgets('change password validates and rotates the session', (tester) async {
      final api = readerApi();
      api.json('PUT /me/password', data({'token': 'rotated', 'expires_at': 'x', 'user': user()}));
      final (_, tokens) = await boot(tester, api);
      await go(tester, '/me/settings');
      await tester.tap(find.text('Change password'));
      await settle(tester);
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'oldpass12');
      await tester.enterText(fields.at(1), 'newpass12');
      await tester.enterText(fields.at(2), 'different');
      await tester.tap(find.text('Update password'));
      await settle(tester);
      expect(find.text("Passwords don't match"), findsOneWidget);
      await tester.enterText(fields.at(2), 'newpass12');
      await tester.tap(find.text('Update password'));
      await settle(tester);
      expect(api.called('PUT', '/me/password').single.body, {'old_password': 'oldpass12', 'new_password': 'newpass12'});
      expect(tokens.get()!.token, 'rotated');
    });
  });

  group('admin', () {
    testWidgets('moderator resolves a report and removes content', (tester) async {
      final api = readerApi(perms: ['report.moderate']);
      api.json('GET /admin/reports', page([
        {'id': 7, 'reporter': 'cat', 'target_type': 'post', 'target_id': 10, 'reason': 'spam', 'status': 'open', 'created_at': '2026-10-01T00:00:00Z', 'reports': 3},
      ]));
      api.json('PUT /admin/reports/:id', data({'id': 7, 'target_type': 'post', 'target_id': 10, 'status': 'resolved'}));
      await boot(tester, api);
      expect(find.text('Admin · Reports'), findsOneWidget);
      expect(find.text('Dashboard'), findsNothing); // no stats.read
      expect(api.calls.where((c) => c.path == '/admin/reports' && c.query['status'] == 'open'), isNotEmpty);

      await tester.tap(find.textContaining('spam · post #10'));
      await settle(tester);
      await tester.tap(find.text('Also remove the post'));
      await settle(tester, 2);
      await tester.tap(find.text('Resolve'));
      await settle(tester);
      expect(api.called('PUT', '/admin/reports/7').single.body, {'status': 'resolved', 'remove_content': true});
    });

    testWidgets('user.ban can suspend; reason required', (tester) async {
      final api = readerApi(perms: ['user.read', 'user.ban']);
      api.json('GET /admin/users', page([user(id: 9, username: 'spammer')]));
      api.json('GET /admin/users/:u/ban', {'title': 'none'}, 404);
      await boot(tester, api);
      expect(find.text('Admin · Users'), findsOneWidget);
      await tester.tap(find.byTooltip('Sanctions'));
      await settle(tester);
      await tester.tap(find.widgetWithText(FilledButton, 'Suspend'));
      await settle(tester);
      expect(find.text('Give a reason'), findsOneWidget);
      expect(api.called('PUT', '/admin/users/spammer/ban'), isEmpty);
      await tester.tap(find.text('Ban').first); // segment
      await settle(tester, 2);
      await tester.enterText(find.widgetWithText(TextField, 'Reason (shown to the user)'), 'spam links');
      await tester.tap(find.widgetWithText(FilledButton, 'Ban').last);
      await settle(tester);
      expect(api.called('PUT', '/admin/users/spammer/ban').single.body, {'reason': 'spam links'});
    });

    testWidgets('admin switches to the reader app and back', (tester) async {
      final api = readerApi(perms: ['stats.read']);
      api.json('GET /admin/stats', data({'users': 1}));
      api.json('GET /admin/analytics', data({'days': 30}));
      await boot(tester, api);
      expect(find.text('Admin · Dashboard'), findsOneWidget);
      await tester.tap(find.byTooltip('Open the reader app'));
      await settle(tester);
      expect(find.text('For you'), findsOneWidget);
      await tester.tap(find.text('Me'));
      await settle(tester);
      await tester.tap(find.text('Admin panel'));
      await settle(tester);
      expect(find.text('Admin · Dashboard'), findsOneWidget);
    });

    testWidgets('reader cannot open /admin', (tester) async {
      await boot(tester, readerApi());
      await go(tester, '/admin');
      expect(find.textContaining('Admin ·'), findsNothing);
      expect(find.text('For you'), findsOneWidget);
    });
  });
}
