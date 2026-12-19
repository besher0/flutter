import 'package:coursaty_student_and_teacher/features/app/data/models/scan_code_result.dart';
import 'package:coursaty_student_and_teacher/features/bundles/data/models/bundle_models.dart';
import 'package:coursaty_student_and_teacher/features/bundles/presentation/widgets/bundle_format.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a bundles page reads numbers sent as ints, doubles or strings', () {
    final page = BundlesPage.fromJson({
      'items': [
        {
          'id': 'b1',
          'name': 'باقة السنة الأولى',
          'discountPercentage': '20',
          'coursesCount': 3.0,
          'originalPrice': 150000,
          'discountAmount': 30000.0,
          'finalPrice': '120000',
          'years': [
            {'id': 'y1', 'yearName': 'السنة الأولى', 'yearNumber': '1'},
          ],
          'teachers': [
            {'id': 't1', 'name': 'أ. سامر', 'image': null},
          ],
        },
      ],
      'pagination': {'page': '1', 'totalPages': 2, 'total': '25'},
      'filters': {
        'years': [
          {'id': 'y1', 'yearName': 'السنة الأولى'},
        ],
        'seasons': [
          {'id': 's1', 'name': 'الفصل الأول'},
        ],
      },
    });
    expect(page.items, hasLength(1));
    final bundle = page.items.single;
    expect(bundle.discountPercentage, 20);
    expect(bundle.coursesCount, 3);
    expect(bundle.finalPrice, 120000);
    expect(bundle.hasDiscount, isTrue);
    expect(bundle.years.single.name, 'السنة الأولى');
    expect(page.hasMore, isTrue);
    expect(page.total, 25);
    expect(page.filters.years, hasLength(1));
    expect(page.filters.seasons.single.name, 'الفصل الأول');
  });

  test('missing fields stay optional', () {
    final page = BundlesPage.fromJson({
      'items': [
        {'id': 'b2', 'name': 'باقة'},
      ],
    });
    final bundle = page.items.single;
    expect(bundle.description, isNull);
    expect(bundle.expiresAt, isNull);
    expect(bundle.hasDiscount, isFalse);
    expect(page.hasMore, isFalse);
    expect(page.filters.isEmpty, isTrue);
  });

  test('details: the personal price wins and the deduction shows', () {
    final details = BundleDetailsModel.fromJson({
      'id': 'b1',
      'name': 'باقة',
      'pricing': {
        'originalPrice': 150000,
        'discountPercentage': 20,
        'discountAmount': 30000,
        'finalPrice': 120000,
        'coursesCount': 3,
      },
      'personalPricing': {
        'deductionEnabled': true,
        'ownedCourses': [
          {'id': 'c1', 'name': 'تشريح', 'price': '50000'},
        ],
        'ownedCoursesDeduction': 50000,
        'originalPrice': 150000,
        'discountAmount': 20000,
        'finalPrice': 80000,
        'payableCoursesCount': 2,
        'savedAmount': 40000,
      },
      'myStatus': {
        'subscription': null,
        'pendingRequest': {
          'id': 'r1',
          'finalAmount': '80000',
          'createdAt': '2026-12-01T10:00:00.000Z',
        },
        'lastRejectedRequest': null,
      },
      'canPurchase': false,
      'purchaseBlock': 'BUNDLE_REQUEST_ALREADY_PENDING',
      'payment': {'paymentQrUrl': 'https://example.com/qr.png'},
    });
    expect(details.amountToPay, 80000);
    expect(details.personalPricing!.showsDeduction, isTrue);
    expect(details.personalPricing!.ownedCourses.single.price, 50000);
    expect(details.pendingRequest?.finalAmount, 80000);
    expect(details.hasActiveSubscription, isFalse);
    expect(details.blockReason, 'لديك طلب اشتراك قيد المراجعة');
    expect(
      BundlePaymentTarget.fromDetails(details).paymentQrUrl,
      'https://example.com/qr.png',
    );
  });

  test('my bundles split into active and expired', () {
    final mine = MyBundlesModel.fromJson({
      'active': [
        {
          'id': 'b1',
          'name': 'باقة',
          'subscription': {
            'id': 's1',
            'source': 'CODE',
            'isActive': true,
            'expiresAt': '2027-01-01T00:00:00.000Z',
          },
          'courses': [
            {'id': 'c1', 'name': 'تشريح'},
          ],
        },
      ],
      'expired': [],
    });
    expect(mine.active.single.subscription!.byCode, isTrue);
    expect(mine.active.single.courses.single.name, 'تشريح');
    expect(mine.expired, isEmpty);
  });

  test('an activation code answer tells a bundle from a course', () {
    final course = ScanCodeResult.fromJson({'courseId': 'c1'});
    expect(course.isBundle, isFalse);
    expect(course.courseId, 'c1');
    final bundle = ScanCodeResult.fromJson({
      'bundleId': 'b1',
      'bundleName': 'باقة السنة الأولى',
    });
    expect(bundle.isBundle, isTrue);
    expect(bundle.bundleName, 'باقة السنة الأولى');
  });

  test('Arabic course counts', () {
    expect(coursesCountLabel(1), 'كورس واحد');
    expect(coursesCountLabel(2), 'كورسان');
    expect(coursesCountLabel(5), '5 كورسات');
    expect(coursesCountLabel(12), '12 كورس');
  });
}
