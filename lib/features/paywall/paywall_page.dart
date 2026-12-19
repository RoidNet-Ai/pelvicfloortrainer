import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:purchases_flutter/purchases_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/art/art.dart';
import '../../core/billing/billing.dart';
import '../../core/config/app_config.dart';
import '../../core/l10n/strings.dart';
import '../../core/motion/motion.dart';
import '../../core/state/entitlements.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_widgets.dart';

/// The real paywall (owner decision 2026-12-19). Prices always come
/// from the store in the person's currency; nothing is hardcoded.
/// Closing this page once shows the discount offer with its real
/// discount products; closing that goes back. Restore, Terms and
/// Privacy are on the page. Free weeks 1-2, the daily beginner
/// session, reminders, the log and basic progress stay free.
class PaywallPage extends ConsumerStatefulWidget {
  const PaywallPage({super.key, this.reason, this.discount = false});

  /// 'week' or 'report', so the page opens saying what was locked.
  final String? reason;

  /// True opens the discount offer directly.
  final bool discount;

  @override
  ConsumerState<PaywallPage> createState() => _PaywallPageState();
}

class _PaywallPageState extends ConsumerState<PaywallPage> {
  bool _discountShown = false;

  @override
  void initState() {
    super.initState();
    _discountShown = widget.discount;
    Future.microtask(
        () => ref.read(billingProvider.notifier).refreshOfferings());
  }

  void _close() {
    final paid = ref.read(entitlementsProvider) != Tier.free;
    if (!paid && !_discountShown) {
      setState(() => _discountShown = true);
      return;
    }
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/today');
    }
  }

  Future<void> _buy(Package? package) async {
    if (package == null) return;
    final ok = await ref.read(billingProvider.notifier).buy(package);
    if (!mounted) return;
    if (!ok && ref.read(billingProvider).error != null) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.tr('payBuyError'))));
    }
  }

  Future<void> _restore() async {
    final ok = await ref.read(billingProvider.notifier).restore();
    if (!mounted) return;
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.tr('payRestoredNone'))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = AppPalette.of(context);
    final tier = ref.watch(entitlementsProvider);
    final billing = ref.watch(billingProvider);
    final paid = tier != Tier.free;

    final products = _discountShown
        ? BillingConfig.discountProducts
        : BillingConfig.defaultProducts;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(context.tr(
              _discountShown ? 'payDiscountTitle' : 'payTitle')),
          leading: IconButton(
            icon: const Icon(Icons.close_rounded),
            onPressed: _close,
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
          children: [
            EnterFade(
              index: 0,
              child: Text(
                  context.tr(
                      _discountShown ? 'payDiscountSub' : 'paySub'),
                  style: theme.textTheme.bodyLarge),
            ),
            const SizedBox(height: 12),
            const Live(child: WeeksGateArt(free: 2, currentWeek: 1)),
            const SizedBox(height: 16),
            if (widget.reason == 'week' && !_discountShown)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: NoteLine(context.tr('payLockedWeek')),
              ),
            if (widget.reason == 'report' && !_discountShown)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: NoteLine(context.tr('payLockedReport')),
              ),
            EnterFade(
              index: 1,
              child: _Block(
                title: context.tr('payFreeTitle'),
                color: p.sage,
                items: [
                  context.tr('payFree1'),
                  context.tr('payFree4'),
                  context.tr('payFree2'),
                  context.tr('payFree3'),
                ],
              ),
            ),
            const SizedBox(height: 12),
            EnterFade(
              index: 2,
              child: _Block(
                title: context.tr('payPaidTitle'),
                color: p.sea,
                items: [
                  context.tr('payPaid1'),
                  context.tr('payPaid2'),
                  context.tr('payPaid3'),
                ],
              ),
            ),
            const SizedBox(height: 20),
            if (paid)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: p.seaSoft,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    Icon(Icons.check_circle_rounded, color: p.sea),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        tier == Tier.lifetime
                            ? context.tr('payActiveLife')
                            : context.tr('payActiveSub'),
                        style: theme.textTheme.titleMedium,
                      ),
                    ),
                  ],
                ),
              )
            else ...[
              for (final id in products) ...[
                _planOption(context, billing, id),
                const SizedBox(height: 10),
              ],
              if (billing.loading)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(children: [
                    const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2)),
                    const SizedBox(width: 10),
                    Expanded(child: Text(context.tr('payLoading'))),
                  ]),
                ),
              if (!billing.loading &&
                  products.every(
                      (id) => billing.packageFor(id) == null)) ...[
                NoteLine(context.tr('payError')),
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: () => ref
                      .read(billingProvider.notifier)
                      .refreshOfferings(),
                  child: Text(context.tr('payRetry')),
                ),
                const SizedBox(height: 10),
              ],
              Text(context.tr('payAutoRenew'),
                  style: theme.textTheme.bodySmall),
              const SizedBox(height: 6),
              Text(context.tr('payStoreNote'),
                  style: theme.textTheme.bodySmall),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                children: [
                  TextButton(
                    onPressed: billing.loading ? null : _restore,
                    child: Text(context.tr('payRestore')),
                  ),
                  TextButton(
                    onPressed: () => launchUrl(
                        Uri.parse(AppConfig.termsOfUseUrl),
                        mode: LaunchMode.externalApplication),
                    child: Text(context.tr('payTerms')),
                  ),
                  TextButton(
                    onPressed: () => launchUrl(
                        Uri.parse(AppConfig.privacyPolicyUrl),
                        mode: LaunchMode.externalApplication),
                    child: Text(context.tr('payPrivacy')),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: _close,
              child: Text(context.tr('payKeepFree')),
            ),
          ],
        ),
      ),
    );
  }

  Widget _planOption(
      BuildContext context, BillingState billing, String id) {
    final package = billing.packageFor(id);
    final price = package?.storeProduct.priceString;
    final (titleKey, note) = switch (id) {
      BillingConfig.weekly => (
          'payWeekly',
          price == null ? '' : context.tr('payPerWeek', {'p': price})
        ),
      BillingConfig.monthly => (
          'payMonthly',
          price == null ? '' : context.tr('payPerMonth', {'p': price})
        ),
      BillingConfig.yearly => (
          'payYearly',
          price == null ? '' : context.tr('payTrial', {'p': price})
        ),
      BillingConfig.yearlyDiscount => (
          'payYearly',
          price == null
              ? ''
              : '${context.tr('payPerYear', {'p': price})}'
                  '${_wasNote(context, billing, id)}'
        ),
      BillingConfig.lifetimeDiscount => (
          'payLifetime',
          price == null
              ? ''
              : '${context.tr('payOnce', {'p': price})}'
                  '${_wasNote(context, billing, id)}'
        ),
      _ => (
          'payLifetime',
          price == null ? '' : context.tr('payOnce', {'p': price})
        ),
    };
    return _Option(
      title: context.tr(titleKey),
      note: note,
      badge: id == BillingConfig.yearly ? context.tr('payBest') : '',
      highlighted: id == BillingConfig.yearly ||
          id == BillingConfig.yearlyDiscount,
      onTap: package == null || billing.loading
          ? null
          : () => _buy(package),
    );
  }

  String _wasNote(BuildContext context, BillingState billing, String id) {
    final fullId = BillingConfig.fullPriceFor(id);
    if (fullId == null) return '';
    final full = billing.packageFor(fullId)?.storeProduct.priceString;
    if (full == null) return '';
    return ' · ${context.tr('payWas', {'p': full})}';
  }
}

class _Block extends StatelessWidget {
  const _Block({
    required this.title,
    required this.color,
    required this.items,
  });

  final String title;
  final Color color;
  final List<String> items;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = AppPalette.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: theme.textTheme.titleMedium?.copyWith(color: color)),
          const SizedBox(height: 10),
          for (final item in items)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.circle, size: 7, color: color),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(item, style: theme.textTheme.bodyMedium),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _Option extends StatelessWidget {
  const _Option({
    required this.title,
    required this.note,
    required this.badge,
    required this.highlighted,
    required this.onTap,
  });

  final String title;
  final String note;
  final String badge;
  final bool highlighted;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = AppPalette.of(context);
    return Container(
      decoration: BoxDecoration(
        color: highlighted ? p.seaSoft : p.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: highlighted ? p.sea : p.line),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: theme.textTheme.titleMedium),
                    if (note.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(note, style: theme.textTheme.bodySmall),
                    ],
                  ],
                ),
              ),
              if (badge.isNotEmpty) Pill(badge),
              const SizedBox(width: 8),
              Icon(Icons.chevron_right_rounded, color: p.inkSoft),
            ],
          ),
        ),
      ),
    );
  }
}
