/// The payment page's texts, set on the server (`paymentPageTexts` in the
/// course details and in a bundle's `payment`; the admin changes them with
/// `PATCH system-settings/payment-page`).
///
/// The defaults are the texts the page showed before they moved to the
/// server, the same as the backend's `DEFAULT_PAYMENT_PAGE_TEXTS`: an older
/// server, a missing key or an empty text shows the default, never a blank.
class PaymentPageTexts {
  const PaymentPageTexts({
    this.title = 'الدفع والاشتراك',
    this.stepsTitle = 'خطوات الاشتراك',
    this.courseSteps = defaultCourseSteps,
    this.bundleSteps = defaultBundleSteps,
    this.amountLabel = 'المبلغ المطلوب:',
    this.videoLinkLabel = 'فيديو توضيحي لعملية الدفع والاشتراك',
    this.qrDownloadLabel = 'تنزيل صورة QR',
    this.courseQrCaption =
        'تنزيل صورة QR أو التقاط لقطة للشاشة يحفظ هذا الكورس تلقائيًا في «اهتماماتي».',
    this.bundleQrCaption =
        'بعد الدفع ارفع صورة الإيصال لتصل إلى المراجعة وتُفعَّل كورسات الباقة.',
    this.helpTitle = 'هل تحتاج مساعدة في الاشتراك؟',
  });

  static const List<String> defaultCourseSteps = [
    'قم بتنزيل صورة QR الشام كاش وادفع المبلغ المطلوب',
    'خذ لقطة شاشة لإشعار (إيصال) التحويل .',
    'ارفع اللقطة في نفس الصفحة أو في صفحة اشتراكاتي داخل تبويب اهتماماتي .',
  ];

  static const List<String> defaultBundleSteps = [
    'قم بتنزيل صورة QR الشام كاش وادفع المبلغ المطلوب',
    'خذ لقطة شاشة لإشعار (إيصال) التحويل .',
    'ارفع اللقطة من زر «رفع الإيصال الآن» في الأسفل، وتُفعَّل الباقة بعد مراجعتها.',
  ];

  final String title;
  final String stepsTitle;
  final List<String> courseSteps;
  final List<String> bundleSteps;
  final String amountLabel;
  final String videoLinkLabel;
  final String qrDownloadLabel;
  final String courseQrCaption;
  final String bundleQrCaption;
  final String helpTitle;

  List<String> steps({required bool bundle}) =>
      bundle ? bundleSteps : courseSteps;

  String qrCaption({required bool bundle}) =>
      bundle ? bundleQrCaption : courseQrCaption;

  /// Each key over its default; anything else than a map gives the defaults.
  factory PaymentPageTexts.fromJson(Object? json) {
    const defaults = PaymentPageTexts();
    if (json is! Map) return defaults;
    String text(String key, String fallback) {
      final value = json[key];
      if (value is! String) return fallback;
      final trimmed = value.trim();
      return trimmed.isEmpty ? fallback : trimmed;
    }

    List<String> list(String key, List<String> fallback) {
      final value = json[key];
      if (value is! List) return fallback;
      final items = [
        for (final item in value)
          if (item is String && item.trim().isNotEmpty) item.trim(),
      ];
      return items.isEmpty ? fallback : List.unmodifiable(items);
    }

    return PaymentPageTexts(
      title: text('title', defaults.title),
      stepsTitle: text('stepsTitle', defaults.stepsTitle),
      courseSteps: list('courseSteps', defaults.courseSteps),
      bundleSteps: list('bundleSteps', defaults.bundleSteps),
      amountLabel: text('amountLabel', defaults.amountLabel),
      videoLinkLabel: text('videoLinkLabel', defaults.videoLinkLabel),
      qrDownloadLabel: text('qrDownloadLabel', defaults.qrDownloadLabel),
      courseQrCaption: text('courseQrCaption', defaults.courseQrCaption),
      bundleQrCaption: text('bundleQrCaption', defaults.bundleQrCaption),
      helpTitle: text('helpTitle', defaults.helpTitle),
    );
  }
}

/// The account images to show: the server's list (`paymentQrUrls`), else the
/// single `paymentQrUrl` an older server sends. Empty entries are dropped.
List<String> paymentQrUrlsFrom(Object? list, String? single) {
  final urls = <String>[
    if (list is List)
      for (final item in list)
        if (item is String && item.trim().isNotEmpty) item.trim(),
  ];
  if (urls.isNotEmpty) return List.unmodifiable(urls);
  final one = single?.trim();
  return one == null || one.isEmpty ? const [] : [one];
}
