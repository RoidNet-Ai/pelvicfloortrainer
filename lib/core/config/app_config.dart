/// Central app configuration. All app-wide values flow through here;
/// nothing is hardcoded in widgets.
class AppConfig {
  AppConfig._();

  // Identity
  static const String packageName = 'com.roidnet.pelvicfloortrainer';
  static const String packageSuffix = 'pelvicfloortrainer';
  static const String appNameEn = 'Pelvic Floor Trainer: Kegel';
  static const String appNameAr = 'تمارين كيجل: قاع الحوض';
  static const String appNameTr = 'Pelvik Taban Egzersizleri';
  static const String developerName = 'RoidNet';

  /// Health app: the disclaimer screen is required before first use.
  static const bool isHealthApp = true;
  static const bool isReligiousApp = false;

  // Links (all external links carry UTM tracking).
  static String get website =>
      'https://roidnet.com/?utm_source=$packageSuffix';
  static String get playStoreUrl =>
      'https://play.google.com/store/apps/details?id=$packageName&utm_source=$packageSuffix';
  static String get privacyPolicyUrl =>
      'https://roidnet.com/links/app-privacy.html?utm_source=$packageSuffix';
  static String get termsOfUseUrl =>
      'https://roidnet.com/links/app-terms.html?utm_source=$packageSuffix';
  static String get ourAppsUrl =>
      'https://roidnet.com/links/apps.html?utm_source=$packageSuffix';
  static String get whatsappChannelUrl =>
      'https://roidnet.com/l/wa-channel/?utm_source=$packageSuffix';

  /// The clinical source the programme is built on. Quoted verbatim in the
  /// sources screen; never paraphrased into a stronger claim.
  static const String niceNg123Url =
      'https://www.nice.org.uk/guidance/ng123/chapter/Recommendations';
  static const String nhsBladderUrl =
      'https://www.nice.org.uk/guidance/ng123/chapter/Recommendations';

  /// In-app contact: WhatsApp button only, on the owner's Syrian number.
  /// The number is never displayed as text in the UI (owner rule 2026-12-15).
  static String get whatsapp => 'https://wa.me/$whatsappNumber';
  static const String roidnetUrl = 'https://roidnet.com/';
  static const String supportEmail = 'info@roidnet.com';
  static const String whatsappNumber = '963933025098';

  /// Contact by market (owner rule 2026-12-18): Arabic UI gets the
  /// WhatsApp button with the development-services message; English and
  /// Turkish UI lead with support email, WhatsApp only secondary in
  /// settings with an app-support message. The number is never shown.
  static String getWhatsappUrl(String languageCode) {
    final isArabic = languageCode == 'ar';
    final appName = isArabic ? appNameAr : appNameEn;
    final message = isArabic
        ? 'السلام عليكم، أنا قادم من تطبيق ($appName) وأرغب في الاستفسار عن خدمات تطوير التطبيقات المخصصة.'
        : 'Hello, I need help with the $appName app.';
    return 'https://wa.me/$whatsappNumber?text=${Uri.encodeComponent(message)}';
  }

  static String get supportEmailUrl =>
      'mailto:$supportEmail?subject=${Uri.encodeComponent('$appNameEn support')}';
}
