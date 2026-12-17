import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/providers.dart';
import '../../../shared/ui/auth_guard.dart';
import '../../../shared/ui/widgets.dart';
import '../../account/infrastructure/account_security_repository.dart';
import '../domain/post.dart';
import 'post_card.dart';

class TagScreen extends ConsumerWidget {
  const TagScreen({super.key, required this.tag});
  final String tag;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final followed = ref.watch(followedTagsProvider).value ?? const [];
    final on = followed.contains(tag);
    final repo = ref.read(accountSecurityRepositoryProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text('#$tag'),
        actions: [
          TextButton(
            onPressed: () => requireAuth(context, ref, () async {
              try {
                await repo.followTag(tag, !on);
                ref.invalidate(followedTagsProvider);
              } catch (e) {
                if (context.mounted) toastError(context, e);
              }
            }),
            child: Text(on ? 'Following' : 'Follow'),
          ),
          if (ref.watch(signedInProvider))
            PopupMenuButton<String>(
              onSelected: (_) async {
                try {
                  await repo.hide('tag', tag);
                  if (context.mounted) toast(context, 'You will see fewer stories about #$tag.');
                } catch (e) {
                  if (context.mounted) toastError(context, e);
                }
              },
              itemBuilder: (_) => const [PopupMenuItem(value: 'hide', child: Text('Show fewer stories like this'))],
            ),
        ],
      ),
      body: FeedList(TagFeed(tag)),
    );
  }
}
