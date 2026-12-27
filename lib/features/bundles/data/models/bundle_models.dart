// Bundles (باقات): several courses of one college sold together at a
// discount. Shapes follow `GET bundles`, `GET bundles/:id` and
// `GET bundles/me/subscriptions` of the backend's bundles module. Every
// field is optional and numbers may arrive as int, double or string.

import 'package:coursaty_student_and_teacher/features/subscriptions/data/models/payment_page_texts.dart';

num _num(dynamic value) {
  if (value is num) return value;
  if (value == null) return 0;
  return num.tryParse(value.toString()) ?? 0;
}

num? _numOrNull(dynamic value) {
  if (value == null) return null;
  if (value is num) return value;
  return num.tryParse(value.toString());
}

int _int(dynamic value) => _num(value).toInt();

String? _str(dynamic value) {
  if (value == null) return null;
  final text = value.toString().trim();
  return text.isEmpty ? null : text;
}

bool _bool(dynamic value, {bool fallback = false}) {
  if (value is bool) return value;
  if (value is num) return value != 0;
  if (value is String) {
    final lower = value.toLowerCase();
    if (lower == 'true') return true;
    if (lower == 'false') return false;
  }
  return fallback;
}

DateTime? _date(dynamic value) =>
    value == null ? null : DateTime.tryParse(value.toString())?.toLocal();

Map<String, dynamic>? _map(dynamic value) =>
    value is Map ? Map<String, dynamic>.from(value) : null;

List<T> _list<T>(dynamic value, T Function(Map<String, dynamic>) parse) =>
    value is List
    ? value
          .whereType<Map>()
          .map((e) => parse(Map<String, dynamic>.from(e)))
          .toList()
    : <T>[];

/// An academic year as the bundles endpoints send it.
class BundleYear {
  const BundleYear({required this.id, required this.name, this.number = 0});

  final String id;
  final String name;
  final int number;

  factory BundleYear.fromJson(Map<String, dynamic> json) => BundleYear(
    id: json['id']?.toString() ?? '',
    name: _str(json['yearName'] ?? json['name']) ?? '',
    number: _int(json['yearNumber']),
  );
}

/// A semester as the bundles endpoints send it.
class BundleSeason {
  const BundleSeason({required this.id, required this.name, this.number = 0});

  final String id;
  final String name;
  final int number;

  factory BundleSeason.fromJson(Map<String, dynamic> json) => BundleSeason(
    id: json['id']?.toString() ?? '',
    name: _str(json['seasonName'] ?? json['name']) ?? '',
    number: _int(json['seasonNumber']),
  );
}

class BundlePerson {
  const BundlePerson({required this.id, required this.name, this.image});

  final String id;
  final String name;
  final String? image;

  factory BundlePerson.fromJson(Map<String, dynamic> json) => BundlePerson(
    id: json['id']?.toString() ?? '',
    name: _str(json['name']) ?? '',
    image: _str(json['image'] ?? json['imageUrl']),
  );
}

class BundleNamed {
  const BundleNamed({required this.id, required this.name});

  final String id;
  final String name;

  static BundleNamed? fromJsonOrNull(dynamic value) {
    final json = _map(value);
    if (json == null) return null;
    return BundleNamed(
      id: json['id']?.toString() ?? '',
      name: _str(json['name']) ?? '',
    );
  }
}

/// One course inside a bundle. The list endpoint sends only id, name and
/// image; the details and «my bundles» endpoints send the rest.
class BundleCourse {
  const BundleCourse({
    required this.id,
    required this.name,
    this.description,
    this.imageUrl,
    this.price = 0,
    this.isFree = false,
    this.isAvailable = true,
    this.expiresAt,
    this.lecturesCount = 0,
    this.teacher,
    this.subject,
    this.year,
    this.season,
    this.isOwned = false,
    this.ownedUntil,
    this.includedInPurchase = true,
    this.isSubscribed = false,
    this.subscriptionExpiresAt,
  });

  final String id;
  final String name;
  final String? description;
  final String? imageUrl;
  final num price;
  final bool isFree;

  /// False: expired, free or not approved: not charged and not granted.
  final bool isAvailable;
  final DateTime? expiresAt;
  final int lecturesCount;
  final BundlePerson? teacher;
  final BundleNamed? subject;
  final BundleYear? year;
  final BundleSeason? season;

  /// Details page: the student already has an active subscription to it.
  final bool isOwned;
  final DateTime? ownedUntil;

  /// «My bundles»: the course was part of what the student bought.
  final bool includedInPurchase;

  /// «My bundles»: the student's subscription to it is active now.
  final bool isSubscribed;
  final DateTime? subscriptionExpiresAt;

  factory BundleCourse.fromJson(Map<String, dynamic> json) {
    final year = _map(json['year']);
    final season = _map(json['season']);
    final teacher = _map(json['teacher']);
    return BundleCourse(
      id: json['id']?.toString() ?? '',
      name: _str(json['name']) ?? '',
      description: _str(json['description']),
      imageUrl: _str(json['imageUrl']),
      price: _num(json['price'] ?? json['basePrice']),
      isFree: _bool(json['isFree']),
      isAvailable: _bool(json['isAvailable'], fallback: true),
      expiresAt: _date(json['expiresAt']),
      lecturesCount: _int(json['lecturesCount']),
      teacher: teacher == null ? null : BundlePerson.fromJson(teacher),
      subject: BundleNamed.fromJsonOrNull(json['subject']),
      year: year == null ? null : BundleYear.fromJson(year),
      season: season == null ? null : BundleSeason.fromJson(season),
      isOwned: _bool(json['isOwned']),
      ownedUntil: _date(json['ownedUntil']),
      includedInPurchase: _bool(json['includedInPurchase'], fallback: true),
      isSubscribed: _bool(json['isSubscribed']),
      subscriptionExpiresAt: _date(json['subscriptionExpiresAt']),
    );
  }
}

/// What a bundle card shows: the standard price, for anyone.
class BundleCardModel {
  const BundleCardModel({
    required this.id,
    required this.name,
    this.description,
    this.imageUrl,
    this.expiresAt,
    this.isExpired = false,
    this.university,
    this.college,
    this.discountPercentage = 0,
    this.coursesCount = 0,
    this.availableCoursesCount = 0,
    this.originalPrice = 0,
    this.discountAmount = 0,
    this.finalPrice = 0,
    this.currency = 'SYP',
    this.years = const [],
    this.seasons = const [],
    this.teachers = const [],
    this.courses = const [],
  });

  final String id;
  final String name;
  final String? description;
  final String? imageUrl;
  final DateTime? expiresAt;
  final bool isExpired;
  final BundleNamed? university;
  final BundleNamed? college;
  final num discountPercentage;
  final int coursesCount;
  final int availableCoursesCount;
  final num originalPrice;
  final num discountAmount;
  final num finalPrice;
  final String currency;
  final List<BundleYear> years;
  final List<BundleSeason> seasons;
  final List<BundlePerson> teachers;
  final List<BundleCourse> courses;

  bool get hasDiscount => discountPercentage > 0 && originalPrice > finalPrice;

  factory BundleCardModel.fromJson(Map<String, dynamic> json) =>
      BundleCardModel(
        id: json['id']?.toString() ?? '',
        name: _str(json['name']) ?? '',
        description: _str(json['description']),
        imageUrl: _str(json['imageUrl']),
        expiresAt: _date(json['expiresAt']),
        isExpired: _bool(json['isExpired']),
        university: BundleNamed.fromJsonOrNull(json['university']),
        college: BundleNamed.fromJsonOrNull(json['college']),
        discountPercentage: _num(json['discountPercentage']),
        coursesCount: _int(json['coursesCount']),
        availableCoursesCount: _int(
          json['availableCoursesCount'] ?? json['coursesCount'],
        ),
        originalPrice: _num(json['originalPrice']),
        discountAmount: _num(json['discountAmount']),
        finalPrice: _num(json['finalPrice']),
        currency: _str(json['currency']) ?? 'SYP',
        years: _list(json['years'], BundleYear.fromJson),
        seasons: _list(json['seasons'], BundleSeason.fromJson),
        teachers: _list(json['teachers'], BundlePerson.fromJson),
        courses: _list(json['courses'], BundleCourse.fromJson),
      );
}

/// The years and semesters present in the college's visible bundles (the
/// list page's pills).
class BundleFilters {
  const BundleFilters({this.years = const [], this.seasons = const []});

  final List<BundleYear> years;
  final List<BundleSeason> seasons;

  bool get isEmpty => years.isEmpty && seasons.isEmpty;

  factory BundleFilters.fromJson(Map<String, dynamic>? json) => BundleFilters(
    years: _list(json?['years'], BundleYear.fromJson),
    seasons: _list(json?['seasons'], BundleSeason.fromJson),
  );
}

/// One page of `GET bundles`.
class BundlesPage {
  const BundlesPage({
    required this.items,
    required this.page,
    required this.hasMore,
    required this.filters,
    this.total = 0,
  });

  final List<BundleCardModel> items;
  final int page;
  final bool hasMore;
  final int total;
  final BundleFilters filters;

  factory BundlesPage.fromJson(dynamic data) {
    final json = _map(data) ?? const <String, dynamic>{};
    final items = _list(
      data is List ? data : json['items'],
      BundleCardModel.fromJson,
    );
    final pagination = _map(json['pagination']);
    final page = _int(pagination?['page'] ?? 1);
    final totalPages = _int(pagination?['totalPages']);
    return BundlesPage(
      items: items,
      page: page == 0 ? 1 : page,
      hasMore: pagination?['hasMore'] is bool
          ? pagination!['hasMore'] as bool
          : page < totalPages,
      total: _int(pagination?['total'] ?? items.length),
      filters: BundleFilters.fromJson(_map(json['filters'])),
    );
  }
}

/// The standard price of a bundle (anyone).
class BundlePricing {
  const BundlePricing({
    this.originalPrice = 0,
    this.discountPercentage = 0,
    this.discountAmount = 0,
    this.finalPrice = 0,
    this.coursesCount = 0,
  });

  final num originalPrice;
  final num discountPercentage;
  final num discountAmount;
  final num finalPrice;
  final int coursesCount;

  factory BundlePricing.fromJson(Map<String, dynamic> json) => BundlePricing(
    originalPrice: _num(json['originalPrice']),
    discountPercentage: _num(json['discountPercentage']),
    discountAmount: _num(json['discountAmount']),
    finalPrice: _num(json['finalPrice']),
    coursesCount: _int(json['coursesCount']),
  );
}

class BundleOwnedCourse {
  const BundleOwnedCourse({
    required this.id,
    required this.name,
    this.price = 0,
  });

  final String id;
  final String name;
  final num price;

  factory BundleOwnedCourse.fromJson(Map<String, dynamic> json) =>
      BundleOwnedCourse(
        id: json['id']?.toString() ?? '',
        name: _str(json['name']) ?? '',
        price: _num(json['price']),
      );
}

/// What the signed-in student pays (null for guests). With the admin's
/// deduction switch on, courses the student already owns are left out.
class BundlePersonalPricing {
  const BundlePersonalPricing({
    this.deductionEnabled = false,
    this.ownedCourses = const [],
    this.ownedCoursesDeduction = 0,
    this.originalPrice = 0,
    this.discountAmount = 0,
    this.finalPrice = 0,
    this.payableCoursesCount = 0,
    this.savedAmount = 0,
  });

  final bool deductionEnabled;
  final List<BundleOwnedCourse> ownedCourses;
  final num ownedCoursesDeduction;
  final num originalPrice;
  final num discountAmount;
  final num finalPrice;
  final int payableCoursesCount;

  /// Standard final price minus this student's final price.
  final num savedAmount;

  /// The breakdown «سعر الباقة → خصم الكورسات المشترك بها → …» applies.
  bool get showsDeduction =>
      deductionEnabled && ownedCourses.isNotEmpty && ownedCoursesDeduction > 0;

  factory BundlePersonalPricing.fromJson(Map<String, dynamic> json) =>
      BundlePersonalPricing(
        deductionEnabled: _bool(json['deductionEnabled']),
        ownedCourses: _list(json['ownedCourses'], BundleOwnedCourse.fromJson),
        ownedCoursesDeduction: _num(json['ownedCoursesDeduction']),
        originalPrice: _num(json['originalPrice']),
        discountAmount: _num(json['discountAmount']),
        finalPrice: _num(json['finalPrice']),
        payableCoursesCount: _int(json['payableCoursesCount']),
        savedAmount: _num(json['savedAmount']),
      );
}

class BundleSubscriptionInfo {
  const BundleSubscriptionInfo({
    required this.id,
    this.source,
    this.originalPrice,
    this.ownedCoursesDeduction,
    this.discountAmount,
    this.finalPrice,
    this.subscribedAt,
    this.expiresAt,
    this.isActive = false,
  });

  final String id;

  /// `CODE` or `RECEIPT`.
  final String? source;
  final num? originalPrice;
  final num? ownedCoursesDeduction;
  final num? discountAmount;
  final num? finalPrice;
  final DateTime? subscribedAt;
  final DateTime? expiresAt;
  final bool isActive;

  bool get byCode => source?.toUpperCase() == 'CODE';

  factory BundleSubscriptionInfo.fromJson(Map<String, dynamic> json) =>
      BundleSubscriptionInfo(
        id: json['id']?.toString() ?? '',
        source: _str(json['source']),
        originalPrice: _numOrNull(json['originalPrice']),
        ownedCoursesDeduction: _numOrNull(json['ownedCoursesDeduction']),
        discountAmount: _numOrNull(json['discountAmount']),
        finalPrice: _numOrNull(json['finalPrice']),
        subscribedAt: _date(json['subscribedAt'] ?? json['createdAt']),
        expiresAt: _date(json['expiresAt']),
        isActive: _bool(json['isActive']),
      );
}

class BundlePendingRequest {
  const BundlePendingRequest({
    required this.id,
    this.createdAt,
    this.finalAmount,
    this.receiptUrl,
  });

  final String id;
  final DateTime? createdAt;
  final num? finalAmount;
  final String? receiptUrl;

  factory BundlePendingRequest.fromJson(Map<String, dynamic> json) =>
      BundlePendingRequest(
        id: json['id']?.toString() ?? '',
        createdAt: _date(json['createdAt']),
        finalAmount: _numOrNull(json['finalAmount']),
        receiptUrl: _str(json['receiptUrl']),
      );
}

class BundleRejectedRequest {
  const BundleRejectedRequest({
    required this.id,
    this.adminNote,
    this.reviewedAt,
    this.createdAt,
  });

  final String id;
  final String? adminNote;
  final DateTime? reviewedAt;
  final DateTime? createdAt;

  factory BundleRejectedRequest.fromJson(Map<String, dynamic> json) =>
      BundleRejectedRequest(
        id: json['id']?.toString() ?? '',
        adminNote: _str(json['adminNote']),
        reviewedAt: _date(json['reviewedAt']),
        createdAt: _date(json['createdAt']),
      );
}

/// The signed-in student's relation to a bundle (null for guests).
class BundleMyStatus {
  const BundleMyStatus({
    this.subscription,
    this.pendingRequest,
    this.lastRejectedRequest,
  });

  final BundleSubscriptionInfo? subscription;
  final BundlePendingRequest? pendingRequest;
  final BundleRejectedRequest? lastRejectedRequest;

  factory BundleMyStatus.fromJson(Map<String, dynamic> json) {
    final subscription = _map(json['subscription']);
    final pending = _map(json['pendingRequest']);
    final rejected = _map(json['lastRejectedRequest']);
    return BundleMyStatus(
      subscription: subscription == null
          ? null
          : BundleSubscriptionInfo.fromJson(subscription),
      pendingRequest: pending == null
          ? null
          : BundlePendingRequest.fromJson(pending),
      lastRejectedRequest: rejected == null
          ? null
          : BundleRejectedRequest.fromJson(rejected),
    );
  }
}

/// `GET bundles/:id`.
class BundleDetailsModel {
  const BundleDetailsModel({
    required this.card,
    this.courses = const [],
    this.isAvailable = true,
    this.pricing = const BundlePricing(),
    this.personalPricing,
    this.myStatus,
    this.canPurchase = false,
    this.purchaseBlock,
    this.purchaseBlockMessage,
    this.paymentQrUrl,
    this.paymentQrUrls = const [],
    this.paymentVideoUrl,
    this.paymentTexts = const PaymentPageTexts(),
  });

  final BundleCardModel card;
  final List<BundleCourse> courses;
  final bool isAvailable;
  final BundlePricing pricing;
  final BundlePersonalPricing? personalPricing;
  final BundleMyStatus? myStatus;
  final bool canPurchase;

  /// `BUNDLE_NOT_AVAILABLE`, `ACTIVE_BUNDLE_SUBSCRIPTION_EXISTS`,
  /// `ALL_BUNDLE_COURSES_OWNED`, `BUNDLE_REQUEST_ALREADY_PENDING`,
  /// `PAYMENT_QR_MISSING` or null.
  final String? purchaseBlock;
  final String? purchaseBlockMessage;
  final String? paymentQrUrl;

  /// Every account image set (one or two); see [paymentQrUrlsFrom].
  final List<String> paymentQrUrls;
  final String? paymentVideoUrl;
  final PaymentPageTexts paymentTexts;

  String get id => card.id;
  String get name => card.name;

  /// What this student pays: the personal price when there is one.
  num get amountToPay => personalPricing?.finalPrice ?? pricing.finalPrice;

  BundleSubscriptionInfo? get subscription => myStatus?.subscription;
  bool get hasActiveSubscription => subscription?.isActive == true;
  BundlePendingRequest? get pendingRequest => myStatus?.pendingRequest;
  BundleRejectedRequest? get lastRejectedRequest =>
      myStatus?.lastRejectedRequest;

  /// The reason the buy button is off, in Arabic.
  /// The student has every course of the bundle already: nothing to buy.
  bool get ownsAllCourses => purchaseBlock == 'ALL_BUNDLE_COURSES_OWNED';

  String get blockReason {
    final message = purchaseBlockMessage?.trim();
    if (message != null && message.isNotEmpty) return message;
    return switch (purchaseBlock) {
      'BUNDLE_NOT_AVAILABLE' => 'هذه الباقة غير متاحة للاشتراك حالياً',
      'ACTIVE_BUNDLE_SUBSCRIPTION_EXISTS' => 'أنت مشترك بهذه الباقة',
      'ALL_BUNDLE_COURSES_OWNED' => 'أنت مشترك بكل كورسات هذه الباقة',
      'BUNDLE_REQUEST_ALREADY_PENDING' => 'لديك طلب اشتراك قيد المراجعة',
      'PAYMENT_QR_MISSING' => 'رمز الدفع غير متاح حالياً',
      _ => 'لا يمكن الاشتراك بهذه الباقة حالياً',
    };
  }

  factory BundleDetailsModel.fromJson(Map<String, dynamic> json) {
    final pricing = _map(json['pricing']);
    final personal = _map(json['personalPricing']);
    final myStatus = _map(json['myStatus']);
    final payment = _map(json['payment']);
    final card = BundleCardModel.fromJson(json);
    return BundleDetailsModel(
      card: card,
      courses: card.courses,
      isAvailable: _bool(json['isAvailable'], fallback: !card.isExpired),
      pricing: pricing == null
          ? BundlePricing(
              originalPrice: card.originalPrice,
              discountPercentage: card.discountPercentage,
              discountAmount: card.discountAmount,
              finalPrice: card.finalPrice,
              coursesCount: card.availableCoursesCount,
            )
          : BundlePricing.fromJson(pricing),
      personalPricing: personal == null
          ? null
          : BundlePersonalPricing.fromJson(personal),
      myStatus: myStatus == null ? null : BundleMyStatus.fromJson(myStatus),
      canPurchase: _bool(json['canPurchase']),
      purchaseBlock: _str(json['purchaseBlock']),
      purchaseBlockMessage: _str(json['purchaseBlockMessage']),
      paymentQrUrl: _str(payment?['paymentQrUrl']),
      paymentQrUrls: paymentQrUrlsFrom(
        payment?['paymentQrUrls'],
        _str(payment?['paymentQrUrl']),
      ),
      paymentVideoUrl: _str(payment?['paymentVideoUrl']),
      paymentTexts: PaymentPageTexts.fromJson(payment?['paymentPageTexts']),
    );
  }
}

/// One of the student's bundles (`GET bundles/me/subscriptions`).
class MyBundle {
  const MyBundle({
    required this.card,
    this.subscription,
    this.courses = const [],
  });

  final BundleCardModel card;
  final BundleSubscriptionInfo? subscription;
  final List<BundleCourse> courses;

  factory MyBundle.fromJson(Map<String, dynamic> json) {
    final subscription = _map(json['subscription']);
    final card = BundleCardModel.fromJson(json);
    return MyBundle(
      card: card,
      subscription: subscription == null
          ? null
          : BundleSubscriptionInfo.fromJson(subscription),
      courses: card.courses,
    );
  }
}

class MyBundlesModel {
  const MyBundlesModel({this.active = const [], this.expired = const []});

  final List<MyBundle> active;
  final List<MyBundle> expired;

  factory MyBundlesModel.fromJson(dynamic data) {
    final json = _map(data) ?? const <String, dynamic>{};
    return MyBundlesModel(
      active: _list(json['active'], MyBundle.fromJson),
      expired: _list(json['expired'], MyBundle.fromJson),
    );
  }
}

/// A bundle receipt sent for review (`POST financials/bundle-requests/with-receipt`).
class BundleRequestSummary {
  const BundleRequestSummary({
    required this.id,
    required this.status,
    this.bundleId,
    this.finalAmount,
    this.createdAt,
  });

  final String id;
  final String status;
  final String? bundleId;
  final num? finalAmount;
  final DateTime? createdAt;

  factory BundleRequestSummary.fromJson(dynamic data) {
    final outer = _map(data) ?? const <String, dynamic>{};
    final json = _map(outer['request']) ?? outer;
    return BundleRequestSummary(
      id: json['id']?.toString() ?? '',
      status: _str(json['status']) ?? 'PENDING',
      bundleId: _str(json['bundleId']),
      finalAmount: _numOrNull(json['finalAmount']),
      createdAt: _date(json['createdAt']),
    );
  }
}

/// What the payment pages need to sell a bundle by Sham Cash receipt.
class BundlePaymentTarget {
  const BundlePaymentTarget({
    required this.bundleId,
    required this.name,
    required this.amount,
    this.imageUrl,
    this.paymentQrUrl,
    this.paymentQrUrls = const [],
    this.paymentVideoUrl,
    this.coursesCount = 0,
    this.texts = const PaymentPageTexts(),
  });

  final String bundleId;
  final String name;

  /// The student's own final price.
  final num amount;
  final String? imageUrl;
  final String? paymentQrUrl;
  final List<String> paymentQrUrls;
  final String? paymentVideoUrl;
  final int coursesCount;
  final PaymentPageTexts texts;

  factory BundlePaymentTarget.fromDetails(BundleDetailsModel details) =>
      BundlePaymentTarget(
        bundleId: details.id,
        name: details.name,
        amount: details.amountToPay,
        imageUrl: details.card.imageUrl,
        paymentQrUrl: details.paymentQrUrl,
        paymentQrUrls: details.paymentQrUrls,
        paymentVideoUrl: details.paymentVideoUrl,
        texts: details.paymentTexts,
        coursesCount:
            details.personalPricing?.payableCoursesCount ??
            details.pricing.coursesCount,
      );
}
