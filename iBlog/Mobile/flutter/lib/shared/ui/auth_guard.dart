import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../providers.dart';

/// Runs `action` when signed in; otherwise opens sign in and comes back.
void requireAuth(BuildContext context, WidgetRef ref, VoidCallback action) {
  if (ref.read(signedInProvider)) {
    action();
    return;
  }
  final here = GoRouterState.of(context).uri.toString();
  context.push(Uri(path: '/auth/login', queryParameters: {'next': here}).toString());
}
