import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/providers.dart';
import '../../../shared/ui/theme.dart';
import '../domain/reading.dart';

/// Bottom sheet with palette, typeface, text size and reading toggles.
void showReadingPanel(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _ReadingPanel(),
    );

class _ReadingPanel extends ConsumerWidget {
  const _ReadingPanel();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(readingPrefsProvider);
    final set = ref.read(readingPrefsProvider.notifier).update;
    final c = context.c;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Palette', style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Wrap(spacing: 10, runSpacing: 10, children: [
            for (final pal in palettes)
              Tooltip(
                message: pal.label,
                child: InkWell(
                  onTap: () => set((x) => x.copyWith(palette: pal.id)),
                  borderRadius: BorderRadius.circular(20),
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Color(pal.lightC),
                      border: Border.all(color: p.palette == pal.id ? c.accent : c.line, width: p.palette == pal.id ? 3 : 1),
                    ),
                    child: Center(child: Container(width: 12, height: 12, decoration: BoxDecoration(shape: BoxShape.circle, color: Color(pal.secondary)))),
                  ),
                ),
              ),
          ]),
          const SizedBox(height: 16),
          const Text('Typeface', style: TextStyle(fontWeight: FontWeight.w600)),
          Wrap(spacing: 8, children: [
            for (final f in typefaces)
              ChoiceChip(
                label: Text(f.label, style: TextStyle(fontFamily: f.families.firstOrNull, fontFamilyFallback: f.families)),
                selected: p.typeface == f.id,
                onSelected: (_) => set((x) => x.copyWith(typeface: f.id)),
              ),
          ]),
          const SizedBox(height: 16),
          Row(children: [
            const Expanded(child: Text('Text size', style: TextStyle(fontWeight: FontWeight.w600))),
            IconButton(
              onPressed: p.typeStep > typeStepMin ? () => set((x) => x.copyWith(typeStep: x.typeStep - 1)) : null,
              icon: const Icon(Icons.text_decrease),
            ),
            Text('${articleFontSize(p.typeStep).round()}'),
            IconButton(
              onPressed: p.typeStep < typeStepMax ? () => set((x) => x.copyWith(typeStep: x.typeStep + 1)) : null,
              icon: const Icon(Icons.text_increase),
            ),
          ]),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Bold text'),
            value: p.bold,
            onChanged: (v) => set((x) => x.copyWith(bold: v)),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Bionic reading'),
            subtitle: const Text('Bold the start of each word'),
            value: p.bionic,
            onChanged: (v) => set((x) => x.copyWith(bionic: v)),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Focus mode'),
            subtitle: const Text('Hide everything but the story'),
            value: p.focus,
            onChanged: (v) => set((x) => x.copyWith(focus: v)),
          ),
        ]),
      ),
    );
  }
}
