import 'package:material_ui/material_ui.dart';

import '../l10n/strings.dart';
import '../motion/motion.dart';
import '../theme/app_theme.dart';

/// Shared page pieces, so every screen keeps the same rhythm: a small label,
/// a serif heading, a line of plain text, then cards.

class PageHeader extends StatelessWidget {
  const PageHeader({super.key, required this.kicker, required this.title});
  final String kicker;
  final String title;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = AppPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          kicker.toUpperCase(),
          style: theme.textTheme.labelMedium?.copyWith(
            color: p.sea,
            letterSpacing: 1.1,
          ),
        ),
        const SizedBox(height: 6),
        // A single Arabic word has no space to wrap at, so when it does not fit
              // the line Flutter breaks it between letters, and the joined
              // glyphs make «الإعدادات» read as «الاعداد» plus a stray «ت».
              // Scale down instead: the word stays whole, and the scale only
              // applies where it would otherwise have broken.
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Text(title, style: theme.textTheme.headlineMedium),
              ),
      ],
    );
  }
}

/// A plain card with a title and children.
class SectionCard extends StatelessWidget {
  const SectionCard({
    super.key,
    this.title,
    this.trailing,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.color,
  });

  final String? title;
  final Widget? trailing;
  final Widget child;
  final EdgeInsets padding;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = AppPalette.of(context);
    return Container(
      decoration: BoxDecoration(
        color: color ?? p.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: p.line),
      ),
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                children: [
                  Expanded(
                    child: Text(title!, style: theme.textTheme.titleMedium),
                  ),
                  ?trailing,
                ],
              ),
            ),
          child,
        ],
      ),
    );
  }
}

/// One figure with its label: the app's unit of progress.
class StatTile extends StatelessWidget {
  const StatTile({
    super.key,
    required this.value,
    required this.label,
    this.accent,
    this.count,
    this.format,
  });

  final String value;
  final String label;
  final Color? accent;

  /// When both are given the number counts up to its new value instead of
  /// jumping; [value] stays as the plain fallback.
  final double? count;
  final String Function(double)? format;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = AppPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (count != null && format != null)
          AnimatedCount(
            value: count!,
            format: format!,
            style: theme.textTheme.headlineMedium?.copyWith(
              color: accent ?? p.sea,
              fontSize: 30,
            ),
          )
        else
          Text(
            value,
            style: theme.textTheme.headlineMedium?.copyWith(
              color: accent ?? p.sea,
              fontSize: 30,
            ),
          ),
        const SizedBox(height: 2),
        Text(label, style: theme.textTheme.bodySmall),
      ],
    );
  }
}

/// A row that navigates: label, optional value, chevron.
class NavRow extends StatelessWidget {
  const NavRow({
    super.key,
    required this.label,
    this.value,
    this.icon,
    this.onTap,
  });

  final String label;
  final String? value;
  final IconData? icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = AppPalette.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
        child: Row(
          children: [
            if (icon != null) ...[
              Icon(icon, size: 20, color: p.sea),
              const SizedBox(width: 12),
            ],
            Expanded(child: Text(label, style: theme.textTheme.bodyLarge)),
            if (value != null)
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 8),
                child: Text(value!, style: theme.textTheme.bodyMedium),
              ),
            Icon(
              Directionality.of(context) == TextDirection.rtl
                  ? Icons.chevron_left_rounded
                  : Icons.chevron_right_rounded,
              color: p.inkSoft,
            ),
          ],
        ),
      ),
    );
  }
}

/// A quiet line of text that carries a caveat or a source.
class NoteLine extends StatelessWidget {
  const NoteLine(this.text, {super.key, this.icon = Icons.info_outline});

  final String text;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = AppPalette.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: p.inkSoft),
        const SizedBox(width: 8),
        Expanded(
          child: Text(text, style: theme.textTheme.bodySmall),
        ),
      ],
    );
  }
}

/// A labelled choice used in onboarding and settings.
class ChoiceCard extends StatelessWidget {
  const ChoiceCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = AppPalette.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        decoration: BoxDecoration(
          color: selected ? p.seaSoft : p.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: selected ? p.sea : p.line, width: 1.4),
        ),
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Icon(
              selected
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_off_rounded,
              color: selected ? p.sea : p.inkSoft,
              size: 20,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: theme.textTheme.titleMedium),
                  const SizedBox(height: 2),
                  Text(subtitle, style: theme.textTheme.bodySmall),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A small pill: used for the path, the week, and the dose.
class Pill extends StatelessWidget {
  const Pill(this.text, {super.key, this.color});

  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final c = color ?? p.sea;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: Theme.of(context)
            .textTheme
            .labelMedium
            ?.copyWith(color: c, fontSize: 11.5),
      ),
    );
  }
}

/// Latin digits everywhere, including Arabic (owner rule 2026-12-15).
String numText(BuildContext context, String value) => context.d(value);
