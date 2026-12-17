import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../shared/media/pick_image.dart';
import '../../../shared/providers.dart';
import '../../../shared/ui/paged_list.dart';
import '../../../shared/ui/theme.dart';
import '../../../shared/ui/widgets.dart';
import '../../reading/domain/post.dart';
import '../../reading/ui/post_card.dart';
import '../domain/collections.dart';
import '../infrastructure/collections_repository.dart';

class MyPublicationsScreen extends ConsumerWidget {
  const MyPublicationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(tProvider);
    return Scaffold(
      appBar: AppBar(title: Text(t('nav.publications'))),
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.add),
        label: const Text('New publication'),
        onPressed: () async {
          final created = await showModalBottomSheet<Publication>(
            context: context,
            isScrollControlled: true,
            builder: (_) => const _CreatePublication(),
          );
          if (created == null) return;
          ref.invalidate(myPublicationsProvider);
          if (context.mounted) context.push('/pub/${created.slug}');
        },
      ),
      body: AsyncView(
        ref.watch(myPublicationsProvider),
        onRetry: () => ref.invalidate(myPublicationsProvider),
        data: (list) => list.isEmpty
            ? const EmptyView('Publications let several writers publish under one name.')
            : ListView(children: [
                for (final p in list)
                  ListTile(
                    leading: Avatar(name: p.name, url: p.avatarUrl),
                    title: Text(p.name),
                    subtitle: Text('${p.myRole} · ${p.members} members · ${p.posts} stories'),
                    onTap: () => context.push('/pub/${p.slug}'),
                  ),
              ]),
      ),
    );
  }
}

class _CreatePublication extends ConsumerStatefulWidget {
  const _CreatePublication();
  @override
  ConsumerState<_CreatePublication> createState() => _CreatePublicationState();
}

class _CreatePublicationState extends ConsumerState<_CreatePublication> {
  final form = GlobalKey<FormState>();
  final name = TextEditingController();
  final slug = TextEditingController();
  final desc = TextEditingController();
  bool slugEdited = false;

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.viewInsetsOf(context).bottom),
        child: Form(
          key: form,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('New publication', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            TextFormField(
              controller: name,
              decoration: const InputDecoration(labelText: 'Name'),
              onChanged: (v) {
                if (!slugEdited) slug.text = slugify(v);
              },
              validator: (v) {
                final t = (v ?? '').trim();
                if (t.isEmpty) return 'Required';
                return t.length > 80 ? 'At most 80 characters' : null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: slug,
              decoration: const InputDecoration(labelText: 'Address', prefixText: '/pub/'),
              onChanged: (_) => slugEdited = true,
              validator: validatePublicationSlug,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: desc,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Description'),
              validator: (v) => (v ?? '').trim().length > 500 ? 'At most 500 characters' : null,
            ),
            const SizedBox(height: 16),
            BusyButton(
              label: 'Create',
              onPressed: () async {
                if (!form.currentState!.validate()) return;
                final p = await ref.read(collectionsRepositoryProvider).createPublication(slug.text, name.text, desc.text);
                if (context.mounted) Navigator.pop(context, p);
              },
            ),
          ]),
        ),
      );
}

class PublicationScreen extends ConsumerWidget {
  const PublicationScreen({super.key, required this.slug});
  final String slug;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.read(collectionsRepositoryProvider);
    return AsyncView(
      ref.watch(publicationProvider(slug)),
      onRetry: () => ref.invalidate(publicationProvider(slug)),
      data: (p) {
        final member = p.myRole.isNotEmpty;
        return DefaultTabController(
          length: member ? 2 : 1,
          child: Scaffold(
            appBar: AppBar(
              title: Text(p.name),
              actions: [
                if (p.myRole == 'owner' || p.myRole == 'editor')
                  IconButton(
                    icon: const Icon(Icons.edit_outlined),
                    onPressed: () => showModalBottomSheet<void>(
                      context: context,
                      isScrollControlled: true,
                      builder: (_) => _EditPublication(p),
                    ),
                  ),
              ],
              bottom: member ? const TabBar(tabs: [Tab(text: 'Stories'), Tab(text: 'Members')]) : null,
            ),
            body: TabBarView(children: [
              PagedList<Post>(
                load: (r) => repo.publicationPosts(p.slug, r),
                empty: 'No stories yet.',
                header: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(children: [
                    Avatar(name: p.name, url: p.avatarUrl, size: 56),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        if (p.description.isNotEmpty) Text(p.description),
                        Text('${p.members} members · ${p.posts} stories', style: TextStyle(color: context.c.muted, fontSize: 13)),
                      ]),
                    ),
                  ]),
                ),
                itemBuilder: (_, x, _) => PostCard(x),
              ),
              if (member) _Members(p),
            ]),
          ),
        );
      },
    );
  }
}

class _Members extends ConsumerWidget {
  const _Members(this.pub);
  final Publication pub;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.read(collectionsRepositoryProvider);
    Future<void> act(Future<void> Function() f) async {
      try {
        await f();
        ref.invalidate(membersProvider(pub.slug));
        ref.invalidate(publicationProvider(pub.slug));
      } catch (e) {
        if (context.mounted) toastError(context, e);
      }
    }

    final canInvite = pub.myRole == 'owner' || pub.myRole == 'editor';
    return AsyncView(
      ref.watch(membersProvider(pub.slug)),
      onRetry: () => ref.invalidate(membersProvider(pub.slug)),
      data: (list) => ListView(children: [
        if (canInvite)
          ListTile(
            leading: const Icon(Icons.person_add_alt),
            title: const Text('Add a member'),
            onTap: () async {
              final u = await prompt(context, 'Username to add', hint: 'username');
              if (u == null || u.trim().isEmpty) return;
              await act(() => repo.setMember(pub.slug, u.trim().replaceFirst('@', ''), 'writer'));
            },
          ),
        for (final m in list)
          ListTile(
            leading: Avatar(name: m.displayName.isEmpty ? m.username : m.displayName, url: m.avatarUrl),
            title: Text(m.displayName.isEmpty ? m.username : m.displayName),
            subtitle: Text('@${m.username} · ${m.role}'),
            onTap: () => context.push('/@${m.username}'),
            trailing: canManage(pub.myRole, m.role)
                ? PopupMenuButton<String>(
                    onSelected: (v) async {
                      if (v == 'remove') {
                        if (await confirm(context, 'Remove ${m.username}?', ok: 'Remove', danger: true)) {
                          await act(() => repo.removeMember(pub.slug, m.username));
                        }
                      } else {
                        await act(() => repo.setMember(pub.slug, m.username, v));
                      }
                    },
                    itemBuilder: (_) => [
                      if (pub.myRole == 'owner' && m.role != 'editor') const PopupMenuItem(value: 'editor', child: Text('Make editor')),
                      if (m.role != 'writer') const PopupMenuItem(value: 'writer', child: Text('Make writer')),
                      const PopupMenuItem(value: 'remove', child: Text('Remove')),
                    ],
                  )
                : null,
          ),
      ]),
    );
  }
}

class _EditPublication extends ConsumerStatefulWidget {
  const _EditPublication(this.pub);
  final Publication pub;
  @override
  ConsumerState<_EditPublication> createState() => _EditPublicationState();
}

class _EditPublicationState extends ConsumerState<_EditPublication> {
  late final name = TextEditingController(text: widget.pub.name);
  late final desc = TextEditingController(text: widget.pub.description);
  late String avatar = widget.pub.avatarUrl;

  @override
  Widget build(BuildContext context) {
    final repo = ref.read(collectionsRepositoryProvider);
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Avatar(name: name.text, url: avatar, size: 56),
          TextButton(
            onPressed: () async {
              try {
                final url = await pickAndUpload(ref.read(httpProvider), maxWidth: 512);
                if (url != null) setState(() => avatar = url);
              } catch (e) {
                if (context.mounted) toastError(context, e);
              }
            },
            child: const Text('Change logo'),
          ),
        ]),
        TextField(controller: name, decoration: const InputDecoration(labelText: 'Name')),
        const SizedBox(height: 12),
        TextField(controller: desc, maxLines: 3, decoration: const InputDecoration(labelText: 'Description')),
        const SizedBox(height: 16),
        BusyButton(
          label: 'Save',
          onPressed: () async {
            await repo.updatePublication(widget.pub.slug, name.text, desc.text, avatar);
            ref.invalidate(publicationProvider(widget.pub.slug));
            ref.invalidate(myPublicationsProvider);
            if (context.mounted) Navigator.pop(context);
          },
        ),
        if (widget.pub.myRole == 'owner') ...[
          const SizedBox(height: 8),
          BusyButton(
            danger: true,
            label: 'Delete publication',
            onPressed: () async {
              if (!await confirm(context, 'Delete ${widget.pub.name}?', body: 'Stories stay with their writers.', ok: 'Delete', danger: true)) return;
              await repo.removePublication(widget.pub.slug);
              ref.invalidate(myPublicationsProvider);
              if (!context.mounted) return;
              Navigator.pop(context);
              context.pop();
            },
          ),
        ],
      ]),
    );
  }
}
