import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../shared/providers.dart';
import '../../../shared/ui/widgets.dart';
import '../domain/post.dart';
import '../infrastructure/reading_repository.dart';
import 'post_card.dart';

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key, this.initial = ''});
  final String initial;

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  late final _ctl = TextEditingController(text: widget.initial);
  late String _q = widget.initial.trim();
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _ctl.dispose();
    super.dispose();
  }

  void _changed(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () => setState(() => _q = v.trim()));
  }

  @override
  Widget build(BuildContext context) {
    final t = ref.watch(tProvider);
    return Scaffold(
      appBar: AppBar(
        title: TextField(
          controller: _ctl,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: t('search.placeholder'),
            prefixIcon: const Icon(Icons.search),
            suffixIcon: _ctl.text.isEmpty
                ? null
                : IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () {
                      _ctl.clear();
                      setState(() => _q = '');
                    },
                  ),
          ),
          onChanged: _changed,
          onSubmitted: (v) => setState(() => _q = v.trim()),
        ),
      ),
      body: _q.isEmpty ? const _Topics() : FeedList(SearchFeed(_q), empty: 'No stories match “$_q”.'),
    );
  }
}

class _Topics extends ConsumerWidget {
  const _Topics();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(tProvider);
    return AsyncView(
      ref.watch(tagsProvider),
      onRetry: () => ref.invalidate(tagsProvider),
      data: (tags) => ListView(children: [
        SectionTitle(t('search.topics')),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Wrap(spacing: 8, runSpacing: 8, children: [
            for (final tag in tags)
              ActionChip(
                label: Text(tag.count > 0 ? '${tag.name} · ${tag.count}' : tag.name),
                onPressed: () => context.push('/tag/${Uri.encodeComponent(tag.name)}'),
              ),
          ]),
        ),
      ]),
    );
  }
}
