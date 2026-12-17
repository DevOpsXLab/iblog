import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../shared/env.dart';
import '../../../shared/format.dart';
import '../../../shared/media/pick_image.dart';
import '../../../shared/providers.dart';
import '../../../shared/ui/theme.dart';
import '../../../shared/ui/widgets.dart';
import '../../../shared/http/problem.dart';
import '../../collections/infrastructure/collections_repository.dart';
import '../../identity/application/session.dart';
import '../../reading/domain/post.dart';
import '../../reading/infrastructure/reading_repository.dart';
import '../../reading/ui/article_body.dart';
import '../domain/markdown_format.dart';
import '../domain/story.dart';
import '../infrastructure/story_repository.dart';
import 'revisions_sheet.dart';

/// New story (`id` null) or edit of an existing one.
class EditorScreen extends ConsumerWidget {
  const EditorScreen({super.key, this.id});
  final int? id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (id == null) return const _Editor(null);
    return AsyncView(
      ref.watch(postByIdProvider(id!)),
      onRetry: () => ref.invalidate(postByIdProvider(id!)),
      data: (p) => _Editor(p, key: ValueKey(p.id)),
    );
  }
}

StoryForm _formOf(Post p) => StoryForm(
      title: p.title,
      subtitle: p.subtitle,
      body: p.body,
      status: p.status == 'draft' ? 'draft' : (p.status == 'scheduled' ? 'scheduled' : 'published'),
      publishAt: p.publishAt == null ? null : DateTime.tryParse(p.publishAt!)?.toLocal(),
      publicationId: p.publicationId,
      coverUrl: p.coverUrl,
      tags: p.tags,
    );

class _Editor extends ConsumerStatefulWidget {
  const _Editor(this.existing, {super.key});
  final Post? existing;

  @override
  ConsumerState<_Editor> createState() => _EditorState();
}

class _EditorState extends ConsumerState<_Editor> {
  late StoryForm form = widget.existing == null ? const StoryForm() : _formOf(widget.existing!);
  late final title = TextEditingController(text: form.title);
  late final subtitle = TextEditingController(text: form.subtitle);
  late final body = TextEditingController(text: form.body);
  final tagInput = TextEditingController();
  late int? postId = widget.existing?.id;
  Map<String, String> errors = const {};
  bool preview = false;
  bool saving = false;
  bool dirty = false;
  Timer? autosave;

  String get key => draftKey(postId);

  @override
  void initState() {
    super.initState();
    for (final c in [title, subtitle, body]) {
      c.addListener(_changed);
    }
    Future.microtask(_offerLocalDraft);
  }

  @override
  void dispose() {
    autosave?.cancel();
    for (final c in [title, subtitle, body, tagInput]) {
      c.dispose();
    }
    super.dispose();
  }

  StoryForm get current => form.copyWith(title: title.text, subtitle: subtitle.text, body: body.text);

  void _changed() {
    dirty = true;
    if (!localDrafts) return;
    autosave?.cancel();
    autosave = Timer(const Duration(milliseconds: 800), () {
      final f = current;
      if (f.hasContent) ref.read(sharedPrefsProvider).setString(key, serializeDraft(postId ?? 0, f));
    });
  }

  void _clearLocal() => ref.read(sharedPrefsProvider).remove(key);

  /// A crash-safe copy newer than the server version is offered back.
  Future<void> _offerLocalDraft() async {
    if (!localDrafts) return;
    final d = parseDraft(ref.read(sharedPrefsProvider).getString(key));
    if (d == null || !d.form.hasContent) return;
    final server = widget.existing == null ? null : DateTime.tryParse(widget.existing!.updatedAt);
    final saved = DateTime.tryParse(d.savedAt);
    if (server != null && saved != null && !saved.isAfter(server)) {
      _clearLocal();
      return;
    }
    if (!mounted) return;
    final lang = ref.read(langProvider);
    final restore = await confirm(context, 'Restore unsaved changes?', body: 'From ${ago(d.savedAt, lang)} ago on this device.', ok: 'Restore');
    if (!mounted) return;
    if (restore) {
      setState(() {
        form = d.form;
        title.text = d.form.title;
        subtitle.text = d.form.subtitle;
        body.text = d.form.body;
      });
    } else {
      _clearLocal();
    }
  }

  void _format(Format f) {
    final s = body.selection;
    final sel = (start: s.isValid ? s.start : body.text.length, end: s.isValid ? s.end : body.text.length);
    final e = applyFormat(body.text, sel, f);
    body.value = TextEditingValue(text: e.text, selection: TextSelection(baseOffset: e.selection.start, extentOffset: e.selection.end));
  }

  Future<void> _image() async {
    try {
      final url = await pickAndUpload(ref.read(httpProvider));
      if (url == null) return;
      final s = body.selection;
      final at = s.isValid ? s.start : body.text.length;
      final e = insertImage(body.text, (start: at, end: s.isValid ? s.end : at), url);
      body.value = TextEditingValue(text: e.text, selection: TextSelection.collapsed(offset: e.selection.start));
    } catch (e) {
      if (mounted) toastError(context, e);
    }
  }

  Future<void> _cover() async {
    try {
      final url = await pickAndUpload(ref.read(httpProvider));
      if (url != null) setState(() => form = form.copyWith(coverUrl: url));
    } catch (e) {
      if (mounted) toastError(context, e);
    }
  }

  void _addTag(String raw) {
    final next = normTags([...form.tags, ...raw.split(',')]);
    setState(() => form = form.copyWith(tags: next));
    tagInput.clear();
  }

  Future<void> _save(String status) async {
    final f = current.copyWith(status: status);
    final errs = f.validate();
    setState(() => errors = errs);
    if (errs.isNotEmpty) {
      toast(context, errs.values.first, error: true);
      return;
    }
    setState(() => saving = true);
    try {
      final repo = ref.read(storyRepositoryProvider);
      final p = postId == null ? await repo.create(f) : await repo.update(postId!, f);
      _clearLocal();
      dirty = false;
      final firstSave = postId == null;
      postId = p.id;
      setState(() => form = f);
      ref.invalidate(postByIdProvider(p.id));
      ref.invalidate(postBySlugProvider(p.slug));
      if (!mounted) return;
      if (status == 'draft') {
        toast(context, 'Draft saved.');
        if (firstSave) context.replace('/p/${p.id}/edit');
      } else {
        toast(context, status == 'scheduled' ? 'Scheduled for ${DateFormat.yMMMd(ref.read(langProvider)).add_Hm().format(f.publishAt!)}.' : 'Published.');
        context.pushReplacement(p.path);
      }
    } catch (e) {
      if (!mounted) return;
      if (e is ApiError && e.code == 'EMAIL_NOT_VERIFIED') {
        ref.invalidate(meProvider);
        toast(context, 'Verify your email before saving stories.', error: true);
      } else {
        toastError(context, e);
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> _schedule() async {
    final now = DateTime.now();
    final seed = form.publishAt ?? DateTime(now.year, now.month, now.day, now.hour + 2);
    final day = await showDatePicker(context: context, initialDate: seed, firstDate: now, lastDate: now.add(const Duration(days: 365)));
    if (day == null || !mounted) return;
    final time = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(seed));
    if (time == null) return;
    setState(() => form = form.copyWith(publishAt: DateTime(day.year, day.month, day.day, time.hour, time.minute)));
    await _save('scheduled');
  }

  Future<void> _delete() async {
    if (postId == null) return;
    if (!await confirm(context, 'Delete this story?', body: 'This cannot be undone.', ok: 'Delete', danger: true)) return;
    try {
      await ref.read(storyRepositoryProvider).remove(postId!);
      _clearLocal();
      if (mounted) context.go('/me/stories');
    } catch (e) {
      if (mounted) toastError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final pubs = ref.watch(myPublicationsProvider).value ?? const [];
    final published = widget.existing?.status == 'published';
    return PopScope(
      canPop: !dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final leave = await confirm(context, 'Leave without saving?',
            body: localDrafts ? 'A copy stays on this device.' : 'Your changes will be lost.', ok: 'Leave');
        if (leave && context.mounted) {
          dirty = false;
          context.pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(postId == null ? 'New story' : 'Edit story', style: const TextStyle(fontSize: 16), overflow: TextOverflow.ellipsis),
          actions: [
            IconButton(
              tooltip: preview ? 'Edit' : 'Preview',
              icon: Icon(preview ? Icons.edit : Icons.visibility_outlined),
              onPressed: () => setState(() => preview = !preview),
            ),
            if (!published)
              IconButton(tooltip: 'Save draft', icon: const Icon(Icons.save_outlined), onPressed: saving ? null : () => _save('draft')),
            FilledButton(
              onPressed: saving ? null : () => _save('published'),
              child: saving
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                  : Text(published ? 'Update' : 'Publish'),
            ),
            PopupMenuButton<String>(
              onSelected: (v) => switch (v) {
                'schedule' => _schedule(),
                'history' => showRevisions(context, postId!),
                'delete' => _delete(),
                _ => null,
              },
              itemBuilder: (_) => [
                if (!published) const PopupMenuItem(value: 'schedule', child: Text('Schedule…')),
                if (postId != null) const PopupMenuItem(value: 'history', child: Text('Revision history')),
                if (postId != null) const PopupMenuItem(value: 'delete', child: Text('Delete')),
              ],
            ),
          ],
        ),
        body: preview
            ? ListView(padding: const EdgeInsets.all(20), children: [
                Text(title.text, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800)),
                if (subtitle.text.isNotEmpty) Text(subtitle.text, style: TextStyle(fontSize: 18, color: c.muted)),
                if (form.coverUrl.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 12), child: NetImage(form.coverUrl)),
                const SizedBox(height: 16),
                ArticleBody(body.text),
              ])
            : Column(children: [
                Expanded(
                  child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 16), children: [
                    if (ref.watch(meProvider).value?.emailVerified == false)
                      Card(
                        margin: const EdgeInsets.only(bottom: 12),
                        child: ListTile(
                          leading: Icon(Icons.mark_email_unread_outlined, color: c.danger),
                          title: const Text('Verify your email to publish'),
                          subtitle: const Text('The server only saves stories from verified accounts.'),
                          trailing: TextButton(onPressed: () => context.push('/verify-email'), child: const Text('Verify')),
                        ),
                      ),
                    if (form.status == 'scheduled' && form.publishAt != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text('Scheduled for ${DateFormat.yMMMd(ref.watch(langProvider)).add_Hm().format(form.publishAt!)}', style: TextStyle(color: c.accent)),
                      ),
                    TextField(
                      controller: title,
                      style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
                      maxLines: null,
                      decoration: InputDecoration(hintText: 'Title', border: InputBorder.none, enabledBorder: InputBorder.none, focusedBorder: InputBorder.none, errorText: errors['title']),
                    ),
                    TextField(
                      controller: subtitle,
                      style: TextStyle(fontSize: 18, color: c.muted),
                      maxLines: null,
                      decoration: InputDecoration(hintText: 'Subtitle (optional)', border: InputBorder.none, enabledBorder: InputBorder.none, focusedBorder: InputBorder.none, errorText: errors['subtitle']),
                    ),
                    const SizedBox(height: 8),
                    _Cover(url: form.coverUrl, onPick: _cover, onRemove: () => setState(() => form = form.copyWith(coverUrl: ''))),
                    const SizedBox(height: 12),
                    TextField(
                      controller: body,
                      maxLines: null,
                      minLines: 12,
                      keyboardType: TextInputType.multiline,
                      style: const TextStyle(fontSize: 17, height: 1.5),
                      decoration: InputDecoration(hintText: 'Tell your story… (Markdown)', errorText: errors['body']),
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: ValueListenableBuilder(
                        valueListenable: body,
                        builder: (_, v, _) => Text('${wordCount(v.text)} words', style: TextStyle(color: c.muted, fontSize: 12)),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(spacing: 6, runSpacing: 6, children: [
                      for (final t in form.tags)
                        InputChip(label: Text(t), onDeleted: () => setState(() => form = form.copyWith(tags: [...form.tags]..remove(t)))),
                    ]),
                    if (form.tags.length < 5)
                      TextField(
                        controller: tagInput,
                        decoration: InputDecoration(hintText: 'Add a topic (up to 5)', errorText: errors['tags']),
                        textInputAction: TextInputAction.done,
                        onSubmitted: _addTag,
                        onChanged: (v) {
                          if (v.endsWith(',')) _addTag(v);
                        },
                      ),
                    if (pubs.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      DropdownButtonFormField<int>(
                        initialValue: pubs.any((p) => p.id == form.publicationId) ? form.publicationId : 0,
                        decoration: const InputDecoration(labelText: 'Publish in'),
                        items: [
                          const DropdownMenuItem(value: 0, child: Text('My profile')),
                          for (final p in pubs) DropdownMenuItem(value: p.id, child: Text(p.name)),
                        ],
                        onChanged: (v) => setState(() => form = form.copyWith(publicationId: v ?? 0)),
                      ),
                    ],
                  ]),
                ),
                _Toolbar(onFormat: _format, onImage: _image),
              ]),
      ),
    );
  }
}

class _Cover extends StatelessWidget {
  const _Cover({required this.url, required this.onPick, required this.onRemove});
  final String url;
  final VoidCallback onPick, onRemove;

  @override
  Widget build(BuildContext context) {
    if (url.isEmpty) {
      return Align(
        alignment: Alignment.centerLeft,
        child: OutlinedButton.icon(onPressed: onPick, icon: const Icon(Icons.image_outlined), label: const Text('Add cover image')),
      );
    }
    return Stack(children: [
      NetImage(absoluteUrl(url), height: 180, width: double.infinity),
      Positioned(
        right: 8,
        top: 8,
        child: Row(children: [
          IconButton.filledTonal(icon: const Icon(Icons.swap_horiz), onPressed: onPick),
          IconButton.filledTonal(icon: const Icon(Icons.close), onPressed: onRemove),
        ]),
      ),
    ]);
  }
}

class _Toolbar extends StatelessWidget {
  const _Toolbar({required this.onFormat, required this.onImage});
  final void Function(Format) onFormat;
  final VoidCallback onImage;

  @override
  Widget build(BuildContext context) {
    final items = <(IconData, String, Format)>[
      (Icons.format_bold, 'Bold', Format.bold),
      (Icons.format_italic, 'Italic', Format.italic),
      (Icons.title, 'Heading', Format.h2),
      (Icons.text_fields, 'Subheading', Format.h3),
      (Icons.format_quote, 'Quote', Format.quote),
      (Icons.code, 'Code', Format.code),
      (Icons.data_object, 'Code block', Format.codeblock),
      (Icons.format_list_bulleted, 'List', Format.ul),
      (Icons.format_list_numbered, 'Numbered list', Format.ol),
      (Icons.link, 'Link', Format.link),
    ];
    return Material(
      color: context.c.card,
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            for (final (icon, label, f) in items) IconButton(tooltip: label, icon: Icon(icon), onPressed: () => onFormat(f)),
            IconButton(tooltip: 'Image', icon: const Icon(Icons.add_photo_alternate_outlined), onPressed: onImage),
          ]),
        ),
      ),
    );
  }
}
