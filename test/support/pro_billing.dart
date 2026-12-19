import 'package:pelvicfloortrainer/core/billing/billing.dart';

/// Pro, read the way the app reads it.
///
/// A store screenshot is a picture of the app as the person who pays sees it.
/// It used to be forced with a `pft_tier_v1` prefs key; when the tier moved to
/// the billing state that seed became a no-op, every capture quietly rendered
/// the free tier, and the report screenshot turned into the paywall that sells
/// it. Overriding the billing provider cannot rot that way: if the entitlement
/// stops reading this provider, the capture test that asserts on the screen
/// goes red.
class ProBilling extends BillingNotifier {
  @override
  BillingState build() => const BillingState(configured: true, pro: true);
}

class LifetimeBilling extends BillingNotifier {
  @override
  BillingState build() =>
      const BillingState(configured: true, pro: true, lifetime: true);
}

/// The override list, typed by inference so it needs no riverpod import here.
final proBillingOverrides = [billingProvider.overrideWith(ProBilling.new)];
final lifetimeBillingOverrides = [
  billingProvider.overrideWith(LifetimeBilling.new)
];
