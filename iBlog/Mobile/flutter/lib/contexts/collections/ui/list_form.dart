import 'package:flutter/material.dart';

import '../domain/collections.dart';

typedef ListInput = ({String name, String description, bool private});

/// Create or edit a reading list; null when cancelled.
Future<ListInput?> showListForm(BuildContext context, {ReadingList? initial}) => showDialog<ListInput>(
      context: context,
      builder: (_) => _ListForm(initial),
    );

class _ListForm extends StatefulWidget {
  const _ListForm(this.initial);
  final ReadingList? initial;

  @override
  State<_ListForm> createState() => _ListFormState();
}

class _ListFormState extends State<_ListForm> {
  final form = GlobalKey<FormState>();
  late final name = TextEditingController(text: widget.initial?.name);
  late final desc = TextEditingController(text: widget.initial?.description);
  late bool private = widget.initial?.private ?? false;

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.initial == null ? 'New list' : 'Edit list'),
        content: Form(
          key: form,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextFormField(controller: name, autofocus: true, decoration: const InputDecoration(labelText: 'Name'), validator: validateListName),
            const SizedBox(height: 12),
            TextFormField(
              controller: desc,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Description'),
              validator: (v) => (v ?? '').trim().length > 280 ? 'At most 280 characters' : null,
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Private'),
              value: private,
              onChanged: (v) => setState(() => private = v),
            ),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate()) {
                Navigator.pop(context, (name: name.text, description: desc.text, private: private));
              }
            },
            child: const Text('Save'),
          ),
        ],
      );
}
