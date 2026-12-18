import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/art/art.dart';
import '../../core/data/sources.dart';
import '../../core/l10n/strings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_widgets.dart';

/// Where every claim comes from, quoted as published, with the link. A
/// health app that cannot show its sources is asking to be trusted.
class SourcesPage extends ConsumerWidget {
  const SourcesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final p = AppPalette.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('sourcesTitle'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
        children: [
          Text(
            context.tr('sourcesSub'),
            style: theme.textTheme.bodyLarge,
          ),
          const SizedBox(height: 4),
          const BookArt(height: 88),
          const SizedBox(height: 8),
          Text(context.tr('sourcesIntro'), style: theme.textTheme.bodyMedium),
          const SizedBox(height: 16),
          for (final source in sources)
            Container(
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
                  Text(context.tr(source.labelKey),
                      style: theme.textTheme.titleMedium),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: p.cardDeep,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      source.quote,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: p.ink,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: TextButton.icon(
                      onPressed: () => launchUrl(
                        Uri.parse(source.url),
                        mode: LaunchMode.externalApplication,
                      ),
                      icon: const Icon(Icons.open_in_new_rounded, size: 16),
                      label: Text(context.tr('openSource')),
                    ),
                  ),
                ],
              ),
            ),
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
