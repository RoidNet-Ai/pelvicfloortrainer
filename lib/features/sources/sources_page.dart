import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/art/art.dart';
import '../../core/data/sources.dart';
import '../../core/l10n/strings.dart';
import '../../core/state/country.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_widgets.dart';

/// Where every claim comes from, quoted as published, with the link, for the
/// country the user is in. A health app that cannot show its sources is asking
/// to be trusted.
class SourcesPage extends ConsumerWidget {
  const SourcesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final p = AppPalette.of(context);
    final code = ref.watch(countryProvider);
    final profile = countryProfileFor(code);
    final isKnown = profile.code != 'XX';
    final countryName = context.tr(profile.nameKey);

    return Scaffold(
      appBar: AppBar(title: Text(context.tr('sourcesTitle'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
        children: [
          Text(context.tr('sourcesSub'), style: theme.textTheme.bodyLarge),
          const SizedBox(height: 4),
          const BookArt(height: 88),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: p.card,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: p.line),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.tr('countryLabel'),
                  style: theme.textTheme.labelMedium?.copyWith(color: p.sea),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final item in countryProfiles)
                      _CountryChip(
                        label: context.tr(item.nameKey),
                        selected: item.code == profile.code,
                        onTap: () =>
                            ref.read(countryProvider.notifier).choose(item.code),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  isKnown
                      ? context.tr(profile.doseKey, {'c': countryName})
                      : context.tr('countryNothingRead', {'c': countryName}),
                  style: theme.textTheme.bodyMedium,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text(context.tr('sourcesIntro'), style: theme.textTheme.bodyMedium),
          const SizedBox(height: 16),
          for (final doc in profile.docs)
            _DocCard(doc: doc),
          SectionCard(
            title: context.tr('sourcesHow'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(context.tr('sourcesDisclaimer'),
                    style: theme.textTheme.bodyMedium),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CountryChip extends StatelessWidget {
  const _CountryChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = AppPalette.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? p.seaSoft : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: selected ? p.sea : p.line),
        ),
        child: Text(
          label,
          style: theme.textTheme.labelLarge?.copyWith(
            color: selected ? p.sea : p.inkSoft,
          ),
        ),
      ),
    );
  }
}

class _DocCard extends StatelessWidget {
  const _DocCard({required this.doc});

  final CountryDoc doc;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = AppPalette.of(context);
    final item = doc.isQuoted ? sourceFor(doc.sourceId) : null;
    final label = item == null ? context.tr(doc.labelKey) : context.tr(item.labelKey);
    final quote = item == null ? doc.quote : item.quote;
    final url = item == null ? doc.url : item.url;
    final summary = doc.summaryKey.isEmpty ? '' : context.tr(doc.summaryKey);
    final dateLine = context.tr(
      doc.published ? 'docPublishedOn' : 'docReadOn',
      {'d': doc.date},
    );

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          if (quote.isNotEmpty)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: p.cardDeep,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                quote,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: p.ink,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ),
          if (summary.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Text(summary, style: theme.textTheme.bodyMedium),
            ),
          const SizedBox(height: 6),
          Row(
            children: [
              Text(
                dateLine,
                style: theme.textTheme.labelSmall?.copyWith(color: p.inkSoft),
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: () => launchUrl(
                  Uri.parse(url),
                  mode: LaunchMode.externalApplication,
                ),
                icon: const Icon(Icons.open_in_new_rounded, size: 16),
                label: Text(context.tr('openSource')),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
