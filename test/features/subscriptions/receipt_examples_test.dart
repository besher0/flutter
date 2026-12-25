import 'dart:async';

import 'package:coursaty_student_and_teacher/features/subscriptions/data/models/payment_page_texts.dart';
import 'package:coursaty_student_and_teacher/features/subscriptions/presentation/screens/payment_qr_screen.dart';
import 'package:coursaty_student_and_teacher/features/subscriptions/presentation/widgets/receipt_examples.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const one = 'https://cdn.example.com/uploads/receipt-examples/one.webp';
  const two = 'https://cdn.example.com/uploads/receipt-examples/two.webp';

  Future<void> pumpSection(
    WidgetTester tester,
    ReceiptExamplesLoader loader, {
    double width = 400,
  }) async {
    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, _) => MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: SingleChildScrollView(
                child: Center(
                  child: SizedBox(
                    width: width,
                    child: ReceiptExamplesSection(loader: loader),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  test('reads the example list from the payment page answer', () {
    expect(paymentQrUrlsFrom([one, '  ', two], null), [one, two]);
    expect(paymentQrUrlsFrom(null, null), isEmpty);
  });

  testWidgets('nothing at all when the admin set no example', (tester) async {
    await pumpSection(tester, () async => const []);
    await tester.pump();
    expect(find.byType(ReceiptExamplesCard), findsNothing);
    expect(find.textContaining('الإيصال المطلوب'), findsNothing);
  });

  testWidgets('nothing when the examples could not be loaded', (tester) async {
    await pumpSection(tester, () async => throw Exception('offline'));
    await tester.pump();
    expect(find.byType(ReceiptExamplesCard), findsNothing);
  });

  testWidgets('a shimmer card while loading', (tester) async {
    final pending = Completer<List<String>>();
    await pumpSection(tester, () => pending.future);
    expect(find.byType(ReceiptExamplesCard), findsNothing);
    expect(find.byType(SizedBox), findsWidgets);
    pending.complete(const [one]);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(ReceiptExamplesCard), findsOneWidget);
  });

  testWidgets('one example: full width, no dots, no carousel', (tester) async {
    await pumpSection(tester, () async => const [one]);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('مثال على الإيصال المطلوب'), findsOneWidget);
    expect(find.byType(PageView), findsNothing);
    expect(find.byType(PaymentImageDots), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('two examples: carousel, labels and dots that switch', (
    tester,
  ) async {
    await pumpSection(tester, () async => const [one, two]);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('أمثلة على الإيصال المطلوب'), findsOneWidget);
    expect(find.byType(PageView), findsOneWidget);
    expect(find.byType(PaymentImageDots), findsOneWidget);
    expect(find.text('مثال 1'), findsOneWidget);

    final pages = tester.widget<PageView>(find.byType(PageView));
    expect(pages.controller!.page, 0);
    await tester.tap(find.bySemanticsLabel('الصورة 2 من 2'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(pages.controller!.page, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('fits a narrow phone', (tester) async {
    await pumpSection(tester, () async => const [one, two], width: 300);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.takeException(), isNull);
  });
}
