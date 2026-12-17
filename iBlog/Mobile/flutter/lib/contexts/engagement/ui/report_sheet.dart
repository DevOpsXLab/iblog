import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/ui/widgets.dart';
import '../domain/engagement.dart';
import '../infrastructure/engagement_repository.dart';

/// Report a post, comment or user. `type`: post | comment | user.
Future<void> showReportSheet(BuildContext context, String type, int id) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _ReportSheet(type, id),
    );

class _ReportSheet extends ConsumerStatefulWidget {
  const _ReportSheet(this.type, this.id);
  final String type;
  final int id;

  @override
  ConsumerState<_ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends ConsumerState<_ReportSheet> {
  String reason = 'spam';
  final note = TextEditingController();
  String? error;

  @override
  void dispose() {
    note.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    final e = validateReport(reason, note.text);
    setState(() => error = e);
    if (e != null) return;
    await ref.read(engagementRepositoryProvider).report(widget.type, widget.id, reason, note.text);
    if (!mounted) return;
    Navigator.pop(context);
    toast(context, 'Thanks. Our moderators will take a look.');
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.viewInsetsOf(context).bottom),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Report this ${widget.type}', style: Theme.of(context).textTheme.titleMedium),
          RadioGroup<String>(
            groupValue: reason,
            onChanged: (v) => setState(() => reason = v!),
            child: Column(children: [
              for (final e in reportReasons.entries)
                RadioListTile<String>(contentPadding: EdgeInsets.zero, value: e.key, title: Text(e.value)),
            ]),
          ),
          TextField(
            controller: note,
            maxLines: 3,
            maxLength: 1000,
            decoration: InputDecoration(hintText: 'Add details (optional)', errorText: error),
          ),
          const SizedBox(height: 8),
          BusyButton(label: 'Send report', onPressed: submit),
        ]),
      );
}
