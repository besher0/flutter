import 'package:coursaty_student_and_teacher/features/bundles/data/models/bundle_models.dart';
import 'package:coursaty_student_and_teacher/features/subscriptions/data/models/course_interest_model.dart';
import 'package:coursaty_student_and_teacher/features/subscriptions/data/models/payment_page_texts.dart';
import 'package:coursaty_student_and_teacher/features/subscriptions/presentation/screens/payment_qr_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _qr1 = 'https://cdn.example/uploads/payment-qr/one.webp';
const _qr2 = 'https://cdn.example/uploads/payment-qr/two.webp';

void main() {
  group('PaymentPageTexts', () {
    test('an older server (no texts) shows the built-in texts', () {
      final texts = PaymentPageTexts.fromJson(null);
      expect(texts.title, 'الدفع والاشتراك');
      expect(texts.stepsTitle, 'خطوات الاشتراك');
      expect(texts.courseSteps, PaymentPageTexts.defaultCourseSteps);
      expect(texts.bundleSteps, PaymentPageTexts.defaultBundleSteps);
      expect(texts.helpTitle, 'هل تحتاج مساعدة في الاشتراك؟');
    });

    test('server texts replace the defaults key by key', () {
      final texts = PaymentPageTexts.fromJson({
        'title': '  ادفع الآن ',
        'stepsTitle': '',
        'courseSteps': ['حوّل المبلغ', '  ', 5, 'ارفع الإيصال'],
        'bundleSteps': 'not a list',
        'helpTitle': 7,
      });
      expect(texts.title, 'ادفع الآن');
      expect(texts.stepsTitle, 'خطوات الاشتراك');
      expect(texts.courseSteps, ['حوّل المبلغ', 'ارفع الإيصال']);
      expect(texts.bundleSteps, PaymentPageTexts.defaultBundleSteps);
      expect(texts.helpTitle, 'هل تحتاج مساعدة في الاشتراك؟');
      expect(texts.steps(bundle: false), ['حوّل المبلغ', 'ارفع الإيصال']);
      expect(texts.qrCaption(bundle: true), texts.bundleQrCaption);
    });

    test('an empty step list keeps the default steps', () {
      final texts = PaymentPageTexts.fromJson({'courseSteps': []});
      expect(texts.courseSteps, PaymentPageTexts.defaultCourseSteps);
    });
  });

  group('account images', () {
    test('the list wins, else the single image of an older server', () {
      expect(paymentQrUrlsFrom([_qr1, _qr2], _qr1), [_qr1, _qr2]);
      expect(paymentQrUrlsFrom([' ', null, _qr2], _qr1), [_qr2]);
      expect(paymentQrUrlsFrom(null, _qr1), [_qr1]);
      expect(paymentQrUrlsFrom(const [], '  '), isEmpty);
    });

    test('course details: two images, texts, and receipts allowed', () {
      final info = CoursePaymentInfo.fromJson({
        'course': {
          'id': 'c1',
          'name': 'كورس',
          'basePrice': 1000,
          'isFree': false,
          'paymentQrUrl': _qr1,
          'paymentQrUrls': [_qr1, _qr2],
          'paymentPageTexts': {'title': 'دفع'},
        },
        'details': {'isExpired': false},
      });
      expect(info.paymentQrUrls, [_qr1, _qr2]);
      expect(info.texts.title, 'دفع');
      expect(info.canStartReceiptFlow, isTrue);
    });

    test('only the second image set still allows receipts', () {
      final info = CoursePaymentInfo.fromJson({
        'course': {
          'id': 'c1',
          'name': 'كورس',
          'basePrice': 1000,
          'isFree': false,
          'paymentQrUrl': _qr2,
          'paymentQrUrls': [_qr2],
        },
      });
      expect(info.paymentQrUrls, [_qr2]);
      expect(info.hasPaymentQr, isTrue);
    });

    test('an older server: one image from paymentQrUrl, default texts', () {
      final info = CoursePaymentInfo.fromJson({
        'course': {
          'id': 'c1',
          'name': 'كورس',
          'basePrice': 1000,
          'paymentQrUrl': _qr1,
        },
      });
      expect(info.paymentQrUrls, [_qr1]);
      expect(info.texts.title, 'الدفع والاشتراك');
    });

    test('no image: no receipts', () {
      final info = CoursePaymentInfo.fromJson({
        'course': {'id': 'c1', 'name': 'كورس', 'basePrice': 1000},
      });
      expect(info.paymentQrUrls, isEmpty);
      expect(info.canStartReceiptFlow, isFalse);
    });

    test('a bundle carries its images and texts to the payment page', () {
      final details = BundleDetailsModel.fromJson({
        'id': 'b1',
        'name': 'باقة',
        'payment': {
          'paymentQrUrl': _qr1,
          'paymentQrUrls': [_qr1, _qr2],
          'paymentPageTexts': {
            'bundleSteps': ['ادفع', 'ارفع الإيصال'],
          },
        },
      });
      final target = BundlePaymentTarget.fromDetails(details);
      expect(target.paymentQrUrls, [_qr1, _qr2]);
      expect(target.texts.bundleSteps, ['ادفع', 'ارفع الإيصال']);
    });
  });

  group('PaymentAccountImages', () {
    Future<List<int>> pump(
      WidgetTester tester,
      List<String> urls, {
      double width = 400,
      Widget? belowDownload,
    }) async {
      final downloads = <int>[];
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: PaymentAccountImages(
                  urls: urls,
                  imageSize: 260,
                  isDownloading: false,
                  onDownload: downloads.add,
                  downloadLabel: 'تنزيل صورة QR',
                  semanticLabel: 'رمز QR',
                  belowDownload: belowDownload,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      return downloads;
    }

    Size imageSize(WidgetTester tester) => tester.getSize(
      find
          .descendant(
            of: find.byType(PaymentAccountImages),
            matching: find.byType(ClipRRect),
          )
          .first,
    );

    testWidgets('the receipt button sits right under the download button', (
      tester,
    ) async {
      await pump(
        tester,
        [_qr1],
        belowDownload: const Text('رفع الإيصال الآن'),
      );
      final download = tester.getRect(find.text('تنزيل صورة QR'));
      final receipt = tester.getRect(find.text('رفع الإيصال الآن'));
      expect(receipt.top, greaterThan(download.bottom));
      expect(receipt.top - download.bottom, lessThan(40));
    });

    testWidgets('one image: no dots, full size', (tester) async {
      await pump(tester, [_qr1]);
      expect(tester.takeException(), isNull);
      expect(find.byType(PaymentImageDots), findsNothing);
      expect(find.byType(PageView), findsNothing);
      expect(imageSize(tester), const Size(260, 260));
    });

    testWidgets('two images: dots, same size, scroll and download the shown one', (
      tester,
    ) async {
      final downloads = await pump(tester, [_qr1, _qr2]);
      expect(tester.takeException(), isNull);
      expect(find.byType(PaymentImageDots), findsOneWidget);
      expect(find.byType(PageView), findsOneWidget);
      expect(imageSize(tester), const Size(260, 260));

      await tester.tap(find.text('تنزيل صورة QR'));
      expect(downloads, [0]);

      // Swipe to the second image (RTL: the next page is to the left).
      await tester.fling(find.byType(PageView), const Offset(300, 0), 1000);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      await tester.tap(find.text('تنزيل صورة QR'));
      expect(downloads, [0, 1]);

      // A dot brings back the first.
      await tester.tap(find.bySemanticsLabel('الصورة 1 من 2'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      await tester.tap(find.text('تنزيل صورة QR'));
      expect(downloads, [0, 1, 0]);
    });

    testWidgets('a card narrower than the image fits it without overflow', (
      tester,
    ) async {
      await pump(tester, [_qr1, _qr2], width: 300);
      expect(tester.takeException(), isNull);
      expect(imageSize(tester).width, lessThan(260));
    });
  });
}
