import 'package:flutter/material.dart';

import '../../../../app/widgets/skeleton/skeleton.dart';

/// Payment page first load, in the real page's shapes and sizes (max width
/// 560): the summary card, the steps card, the account image card and the
/// action button.
class PaymentPageSkeleton extends StatelessWidget {
  const PaymentPageSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    Widget step({bool last = false}) => Padding(
      padding: EdgeInsets.only(bottom: last ? 0 : 14),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SkeletonAvatar(size: 30),
          SizedBox(width: 12),
          Expanded(
            child: SkeletonText(fontSize: 14, lineHeight: 1.6, lines: 2),
          ),
        ],
      ),
    );

    Widget sectionTitle() => Row(
      children: [
        SkeletonBox(
          width: 34,
          height: 34,
          borderRadius: BorderRadius.circular(10),
        ),
        const SizedBox(width: 10),
        const SkeletonText(
          fontSize: 17,
          lineHeight: kCairoNaturalLineHeight,
          width: 130,
        ),
      ],
    );

    return AppShimmer(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final qrSize = constraints.maxWidth >= 600 ? 330.0 : 260.0;
          return SingleChildScrollView(
            physics: const NeverScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SkeletonCard(
                      radius: 20,
                      shadow: false,
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          SkeletonBox(
                            width: 68,
                            height: 68,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const SkeletonText(
                                  fontSize: 16,
                                  lineHeight: 1.45,
                                  width: 150,
                                ),
                                const SizedBox(height: 8),
                                SkeletonBox(
                                  width: 150,
                                  height: 30,
                                  borderRadius: BorderRadius.circular(30),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    SkeletonCard(
                      radius: 18,
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          sectionTitle(),
                          const SizedBox(height: 14),
                          step(),
                          step(),
                          step(last: true),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    SkeletonCard(
                      radius: 18,
                      padding: const EdgeInsets.fromLTRB(14, 18, 14, 16),
                      child: LayoutBuilder(
                        builder: (context, inner) {
                          final size = inner.maxWidth < qrSize
                              ? inner.maxWidth
                              : qrSize;
                          return Column(
                            children: [
                              SkeletonBox(
                                width: size,
                                height: size,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              const SizedBox(height: 14),
                              SkeletonBox(
                                height: 48,
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 18),
                    SkeletonBox(
                      height: 50,
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
