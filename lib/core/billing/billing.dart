import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:purchases_flutter/purchases_flutter.dart';

import '../state/app_state.dart';

/// RevenueCat public SDK keys. They ship in the app (see below); a build can
/// still override them with `--dart-define=RC_ANDROID_KEY=goog_xxx`.
/// Fail-closed: when RevenueCat init fails the free tier stays open and paid
/// weeks stay locked for non-subscribers. A cached entitlement still unlocks.
/// Billing failure must never unlock everything.
class BillingConfig {
  BillingConfig._();

  /// This app's own RevenueCat project proj006ad327 (created 2026-12-19). A public SDK key is made to ship
  /// inside the app: it can only read this project's offerings, never the
  /// account. So a build needs no extra input and no secret, and
  /// `--dart-define` still overrides it for a test-store build.
  static const String _androidDefine = String.fromEnvironment('RC_ANDROID_KEY');
  static const String _iosDefine = String.fromEnvironment('RC_IOS_KEY');
  static const String _androidBuiltIn = 'goog_hDcYqwLsgZgKNAMmoCQqoWVdREL';
  static const String _iosBuiltIn = 'appl_HYLsALoWobJwvMOTqcicCfcoKTO';

  /// An empty `--dart-define` (a workflow passing an unset secret) must not
  /// blank the key: it falls back to the built-in one.
  static const String androidKey =
      _androidDefine == '' ? _androidBuiltIn : _androidDefine;
  static const String iosKey = _iosDefine == '' ? _iosBuiltIn : _iosDefine;

  /// Entitlement identifier configured in RevenueCat.
  static const String entitlement = 'pro';

  /// Offering identifiers in RevenueCat (unified model, owner decision
  /// 2026-12-18): the first paywall reads [defaultOffering], the discount
  /// page reads [discountOffering]. [welcomeOffering] is the old name of
  /// the discount offering and is still accepted as a fallback.
  static const String defaultOffering = 'default';
  static const String discountOffering = 'discount';
  static const String welcomeOffering = 'welcome';

  static String get apiKey {
    if (kIsWeb) return '';
    return defaultTargetPlatform == TargetPlatform.iOS ? iosKey : androidKey;
  }

  /// The unified product model (owner decision 2026-12-19 for this app).
  /// Every plan unlocks weeks 3-12 and the report and removes all ads;
  /// they differ only in how long the unlock lasts and what it costs.
  /// Weeks 1-2, a daily beginner session, reminders, the symptom log and
  /// basic progress stay free forever. Product ids (Play, App Store and
  /// RevenueCat must match):
  ///
  /// Subscriptions, shown on the first paywall:
  static const String weekly = 'pro_weekly'; // USD 2.99 / week
  static const String monthly = 'pro_monthly'; // USD 6.99 / month
  static const String yearly = 'pro_yearly'; // USD 29.99 / year, 7-day trial

  /// One-time lifetime unlock, shown on the first paywall.
  static const String lifetime = 'pro_lifetime'; // USD 59.99 once

  /// The discount products shown when the first paywall is closed
  /// (owner rule 2026-12-15). Same unlock, lower price.
  static const String yearlyDiscount = 'pro_yearly_discount'; // USD 19.99
  static const String lifetimeDiscount = 'pro_lifetime_discount'; // USD 39.99

  /// Backup Apple product ids, in case a plain discount id is ever
  /// burned on App Store Connect. packageFor matches both.
  static const String lifetimeDiscountApple = 'pro_lifetime_offer';
  static const String yearlyDiscountApple = 'pro_yearly_offer';

  /// Plans on the first paywall, best value first.
  static const List<String> defaultProducts = [
    yearly,
    monthly,
    weekly,
    lifetime,
  ];

  /// Plans on the discount page.
  static const List<String> discountProducts = [
    yearlyDiscount,
    lifetimeDiscount,
  ];

  /// The full-price product a discount product is discounted from, so the
  /// discount page can show the old price struck through. Null for a
  /// product that is not a discount.
  static String? fullPriceFor(String productId) => switch (productId) {
        yearlyDiscount => yearly,
        lifetimeDiscount => lifetime,
        _ => null,
      };

  /// The backup Apple id for [productId], if it has one.
  static String? aliasFor(String productId) => switch (productId) {
        lifetimeDiscount => lifetimeDiscountApple,
        yearlyDiscount => yearlyDiscountApple,
        _ => null,
      };
}

class BillingState {
  const BillingState({
    this.configured = false,
    this.pro = false,
    this.lifetime = false,
    this.current,
    this.discount,
    this.allPackages = const [],
    this.loading = false,
    this.error,
  });

  final bool configured;
  final bool pro;
  final bool lifetime;
  final Offering? current;

  /// The discount offering (or the old welcome offering, if that is what
  /// the store setup still serves).
  final Offering? discount;

  /// Every package in every offering, so a product is found wherever the
  /// store setup placed it (default, discount, or a later offering).
  final List<Package> allPackages;
  final bool loading;
  final String? error;

  /// True when free-tier limits and paywalls apply. Fail-closed: gating
  /// does not depend on RevenueCat being configured or reachable.
  bool get gating => !pro;

  /// The package selling [productId], searched in the default and the
  /// discount offerings so a product is found wherever the store setup
  /// placed it. Null means the price is not available yet.
  Package? packageFor(String productId) {
    final pools = <List<Package>>[
      current?.availablePackages ?? const [],
      discount?.availablePackages ?? const [],
      allPackages,
    ];
    final alias = BillingConfig.aliasFor(productId);
    bool matches(String id, String wanted) =>
        // Apple identifiers carry the bundle prefix
        // (com.roidnet.pelvicfloortrainer.pro_lifetime); Play subscription
        // identifiers can carry a base-plan suffix (pro_weekly:weekly).
        id == wanted ||
        id.startsWith('$wanted:') ||
        id.endsWith('.$wanted');
    for (final pool in pools) {
      for (final pkg in pool) {
        final id = pkg.storeProduct.identifier;
        if (matches(id, productId) ||
            (alias != null && matches(id, alias))) {
          return pkg;
        }
      }
    }
    return null;
  }

  BillingState copyWith({
    bool? configured,
    bool? pro,
    bool? lifetime,
    Offering? current,
    Offering? discount,
    List<Package>? allPackages,
    bool? loading,
    String? error,
    bool clearError = false,
  }) =>
      BillingState(
        configured: configured ?? this.configured,
        pro: pro ?? this.pro,
        lifetime: lifetime ?? this.lifetime,
        current: current ?? this.current,
        discount: discount ?? this.discount,
        allPackages: allPackages ?? this.allPackages,
        loading: loading ?? this.loading,
        error: clearError ? null : (error ?? this.error),
      );
}

class BillingNotifier extends Notifier<BillingState> {
  static const _proKey = 'pro_cached';
  static const _lifetimeKey = 'pro_lifetime_cached';

  @override
  BillingState build() {
    final prefs = ref.watch(prefsProvider);
    Future.microtask(_init);
    return BillingState(
        pro: prefs.getBool(_proKey) ?? false,
        lifetime: prefs.getBool(_lifetimeKey) ?? false);
  }

  bool _initializing = false;

  Future<void> _init() async {
    if (_initializing) return;
    final key = BillingConfig.apiKey;
    if (key.isEmpty) {
      state = state.copyWith(error: 'init');
      return;
    }
    _initializing = true;
    try {
      await Purchases.setLogLevel(kDebugMode ? LogLevel.debug : LogLevel.warn);
      await Purchases.configure(PurchasesConfiguration(key))
          .timeout(const Duration(seconds: 15));
      debugPrint('Billing: configured keyPrefix=${key.substring(0, 5)}');
      state = state.copyWith(configured: true, clearError: true);
      Purchases.addCustomerInfoUpdateListener(_apply);
      _apply(await Purchases.getCustomerInfo()
          .timeout(const Duration(seconds: 15)));
      await refreshOfferings();
    } catch (e) {
      debugPrint('Billing: init failed $e');
      state = state.copyWith(configured: false, error: 'init');
    } finally {
      _initializing = false;
    }
  }

  /// One RevenueCat entitlement covers subscriptions and lifetime.
  void _apply(CustomerInfo info) {
    final ent = info.entitlements.active[BillingConfig.entitlement];
    final pro = ent != null;
    final lifetime =
        pro && ent.productIdentifier.contains(BillingConfig.lifetime);
    ref.read(prefsProvider).setBool(_proKey, pro);
    ref.read(prefsProvider).setBool(_lifetimeKey, lifetime);
    state = state.copyWith(pro: pro, lifetime: lifetime);
  }

  /// The paywall Retry button lands here: when init never succeeded it
  /// re-runs init instead of returning silently (owner rule 2026-12-18).
  Future<void> refreshOfferings() async {
    if (!state.configured) {
      await _init();
      return;
    }
    state = state.copyWith(loading: true, clearError: true);
    try {
      final offerings = await Purchases.getOfferings()
          .timeout(const Duration(seconds: 15));
      for (final o in offerings.all.values) {
        for (final pkg in o.availablePackages) {
          debugPrint('Billing: offering=${o.identifier} '
              'product=${pkg.storeProduct.identifier} '
              'price=${pkg.storeProduct.priceString}');
        }
      }
      if (offerings.all.isEmpty) {
        debugPrint('Billing: offerings EMPTY (no packages from store)');
      }
      state = state.copyWith(
        current: offerings.all[BillingConfig.defaultOffering] ??
            offerings.current,
        discount: offerings.all[BillingConfig.discountOffering] ??
            offerings.all[BillingConfig.welcomeOffering],
        allPackages: [
          for (final o in offerings.all.values) ...o.availablePackages,
        ],
        loading: false,
      );
    } catch (e) {
      debugPrint('Billing: offerings failed $e');
      state = state.copyWith(loading: false, error: 'offerings');
    }
  }

  /// Returns true when the purchase unlocked pro.
  Future<bool> buy(Package package) async {
    state = state.copyWith(loading: true, clearError: true);
    try {
      final result = await Purchases.purchase(PurchaseParams.package(package));
      _apply(result.customerInfo);
      state = state.copyWith(loading: false);
      return state.pro;
    } on PlatformException catch (e) {
      final code = PurchasesErrorHelper.getErrorCode(e);
      state = state.copyWith(
        loading: false,
        error: code == PurchasesErrorCode.purchaseCancelledError
            ? null
            : 'purchase',
      );
      return false;
    } catch (_) {
      state = state.copyWith(loading: false, error: 'purchase');
      return false;
    }
  }

  Future<bool> restore() async {
    if (!state.configured) {
      await _init();
      if (!state.configured) return false;
    }
    state = state.copyWith(loading: true, clearError: true);
    try {
      _apply(await Purchases.restorePurchases());
      state = state.copyWith(loading: false);
      return state.pro;
    } catch (_) {
      state = state.copyWith(loading: false, error: 'restore');
      return false;
    }
  }
}

final billingProvider =
    NotifierProvider<BillingNotifier, BillingState>(BillingNotifier.new);
