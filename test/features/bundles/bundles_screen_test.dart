import 'package:coursaty_student_and_teacher/app/widgets/empty_content_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';

/// The bundles page draws its empty state in the remaining space of a
/// CustomScrollView. With `SliverFillRemaining(hasScrollBody: false)` the
/// sliver asked it for intrinsic sizes, its LayoutBuilder threw and the page
/// stayed blank when a college had no bundles.
Widget _page(Widget sliver) => ScreenUtilInit(
  designSize: const Size(375, 812),
  builder: (_, _) => MaterialApp(
    home: Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        body: CustomScrollView(
          slivers: [
            const SliverToBoxAdapter(child: SizedBox(height: 120)),
            sliver,
          ],
        ),
      ),
    ),
  ),
);

const _empty = EmptyContentState(
  kind: EmptyContentKind.bundles,
  title: 'لا توجد باقات حالياً',
  message: 'ستظهر هنا باقات كليتك فور توفرها',
);

void main() {
  testWidgets('empty state fills the remaining space of the bundles page', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2070);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    // As in BundlesScreen.
    await tester.pumpWidget(_page(const SliverFillRemaining(child: _empty)));
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.text('لا توجد باقات حالياً'), findsOneWidget);
  });

  testWidgets('the old layout (hasScrollBody: false) throws', (tester) async {
    await tester.pumpWidget(
      _page(const SliverFillRemaining(hasScrollBody: false, child: _empty)),
    );
    await tester.pump();
    expect(tester.takeException(), isNotNull);
  });
}
