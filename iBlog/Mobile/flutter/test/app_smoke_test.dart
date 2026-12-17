import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iblog_mobile/app/app.dart';
import 'package:iblog_mobile/shared/http/token_store.dart';
import 'package:iblog_mobile/shared/providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('boots signed out into the home tab and opens Me', (tester) async {
    SharedPreferences.setMockInitialValues({'iblog.lang': 'en'});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sharedPrefsProvider.overrideWithValue(prefs),
        tokenStoreProvider.overrideWithValue(TokenStore(MemoryTokenPersistence())),
      ],
      child: const IBlogApp(),
    ));
    await tester.pump();
    expect(find.text('iBlog'), findsWidgets);
    expect(find.text('Sign in'), findsWidgets);

    await tester.tap(find.text('Me'));
    await tester.pumpAndSettle();
    expect(find.text('Join free'), findsOneWidget);
    expect(find.text('O‘zbekcha'), findsOneWidget);
  });
}
