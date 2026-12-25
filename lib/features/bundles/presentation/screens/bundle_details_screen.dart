import 'dart:async';
import 'dart:ui' show ImageFilter;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../app/widgets/app_drawer.dart';
import '../../../../app/widgets/chip_widget.dart';
import '../../../../app/widgets/coursaty_button.dart';
import '../../../../app/widgets/interaction/app_pressable.dart';
import '../../../../app/widgets/skeleton/skeleton.dart';
import '../../../../app/widgets/title_app_bar.dart';
import '../../../../app/widgets/try_again_widget.dart';
import '../../../../app/widgets/you_are_guest_dialog.dart';
import '../../../../core/common/constant/configuration/paid_content_policy.dart';
import '../../../../core/common/constant/design/app_assets.dart';
import '../../../../core/common/helper/show_message.dart';
import '../../../../core/platform/app_layout.dart';
import '../../../../core/routes/router.dart';
import '../../../../core/storage/prefs_repository.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/extensions/build_context.dart';
import '../../../../core/utils/extensions/date_time.dart';
import '../../../subscriptions/presentation/screens/payment_qr_screen.dart';
import '../../data/models/bundle_models.dart';
import '../bloc/bundles_bloc.dart';
import '../widgets/bundle_card.dart';
import '../widgets/bundle_format.dart';
import '../widgets/bundle_skeletons.dart';

/// A bundle's page: its picture, name and description, the price (and the
/// student's own price when courses they own are taken off), where the
/// student stands (subscribed, receipt under review, last refusal), the buy
/// button, and the courses it contains.
///
/// Phone: one column, the buy button in a bar at the bottom. Wide screens:
/// the content beside a column with the price, the status and the button.
class BundleDetailsScreen extends StatefulWidget {
  const BundleDetailsScreen({super.key, required this.bundleId});

  final String bundleId;

  @override
  State<BundleDetailsScreen> createState() => _BundleDetailsScreenState();
}

class _BundleDetailsScreenState extends State<BundleDetailsScreen> {
  bool get _isGuest => GetIt.I<PrefsRepository>().isGuest;

  @override
  void initState() {
    super.initState();
    final bloc = context.read<BundlesBloc>();
    // A page seen before shows at once and refreshes quietly.
    bloc.add(
      LoadBundleDetails(
        widget.bundleId,
        silent: bloc.state.details.containsKey(widget.bundleId),
      ),
    );
  }

  Future<void> _refresh() async {
    final done = Completer<void>();
    context.read<BundlesBloc>().add(
      LoadBundleDetails(widget.bundleId, silent: true, done: done),
    );
    await done.future.timeout(const Duration(seconds: 30), onTimeout: () {});
  }

  void _retry() =>
      context.read<BundlesBloc>().add(LoadBundleDetails(widget.bundleId));

  Future<void> _buy(BundleDetailsModel details) async {
    if (PaidContentPolicy.hidePaid) return;
    if (_isGuest) {
      showGuestContentDialog(context);
      return;
    }
    if (!details.canPurchase) {
      showMessage(details.blockReason);
      return;
    }
    final sent = await context.pushPage<bool>(
      PaymentQrScreen.bundle(bundle: BundlePaymentTarget.fromDetails(details)),
    );
    // Back with the receipt sent: show «طلبك قيد المراجعة» from the server.
    if (sent == true && mounted) {
      context.read<BundlesBloc>().add(
        LoadBundleDetails(widget.bundleId, silent: true),
      );
    }
  }

  void _activateCode() {
    if (_isGuest) {
      showGuestContentDialog(context);
      return;
    }
    showActivateCode(context);
  }

  @override
  Widget build(BuildContext context) {
    final wide = AppLayout.isWide(context);
    return BlocBuilder<BundlesBloc, BundlesState>(
      buildWhen: (p, c) =>
          p.details[widget.bundleId] != c.details[widget.bundleId] ||
          p.detailsStatusOf(widget.bundleId) !=
              c.detailsStatusOf(widget.bundleId),
      builder: (context, state) {
        final details = state.details[widget.bundleId];
        final status = state.detailsStatusOf(widget.bundleId);
        final showBar =
            !wide &&
            details != null &&
            !PaidContentPolicy.hidePaid &&
            !details.hasActiveSubscription;
        return Scaffold(
          appBar: const TitleAppBar(title: 'تفاصيل الباقة'),
          bottomNavigationBar: showBar
              ? _BuyBar(details: details, onBuy: () => _buy(details))
              : null,
          body: SafeArea(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              child: details == null
                  ? (status.isFailed
                        ? Center(
                            key: const ValueKey('failed'),
                            child: TryAgainWidget(onPress: _retry),
                          )
                        : const BundleDetailsSkeleton(
                            key: ValueKey('skeleton'),
                          ))
                  : RefreshIndicator(
                      key: const ValueKey('content'),
                      onRefresh: _refresh,
                      child: _DetailsBody(
                        details: details,
                        wide: wide,
                        onBuy: () => _buy(details),
                        onActivateCode: _activateCode,
                      ),
                    ),
            ),
          ),
        );
      },
    );
  }
}

class _DetailsBody extends StatelessWidget {
  const _DetailsBody({
    required this.details,
    required this.wide,
    required this.onBuy,
    required this.onActivateCode,
  });

  final BundleDetailsModel details;
  final bool wide;
  final VoidCallback onBuy;
  final VoidCallback onActivateCode;

  @override
  Widget build(BuildContext context) {
    final card = details.card;
    final purchase = !PaidContentPolicy.hidePaid;
    final status = _StatusArea(details: details, onRetry: onBuy);
    final price = _PriceArea(details: details);
    final main = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: wide ? 320 : 200,
          child: BundleCover(
            imageUrl: card.imageUrl,
            discountPercentage: card.hasDiscount ? card.discountPercentage : 0,
            coursesCount: card.coursesCount,
            borderRadius: BorderRadius.circular(20),
            large: true,
          ),
        ),
        const SizedBox(height: 16),
        _Heading(details: details),
        if (card.description != null) ...[
          const SizedBox(height: 10),
          Text(
            card.description!,
            style: GoogleFonts.cairo(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              height: 1.7,
              color: Theme.of(
                context,
              ).colorScheme.onSurface.withValues(alpha: 0.75),
            ),
          ),
        ],
        const SizedBox(height: 16),
        _QuickFacts(details: details),
        if (!wide && purchase) ...[
          const SizedBox(height: 18),
          status,
          price,
          _CodeLink(details: details, onTap: onActivateCode),
        ],
        const SizedBox(height: 22),
        _SectionTitle(
          title: 'الكورسات المشمولة',
          trailing: coursesCountLabel(details.courses.length),
        ),
        const SizedBox(height: 12),
        for (final course in details.courses) ...[
          _IncludedCourseTile(course: course),
          const SizedBox(height: 12),
        ],
        if (details.courses.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Text(
              'لا توجد كورسات متاحة في هذه الباقة حالياً',
              textAlign: TextAlign.center,
              style: GoogleFonts.cairo(
                fontSize: 14,
                color: Theme.of(
                  context,
                ).colorScheme.onSurface.withValues(alpha: 0.6),
              ),
            ),
          ),
        const SizedBox(height: 16),
      ],
    );
    final padding = AppLayout.pick(phone: 16.0, tablet: 20.0, desktop: 24.0);
    if (!wide) {
      return SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.all(padding),
        child: main,
      );
    }
    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.all(padding),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: main),
          if (purchase) ...[
            const SizedBox(width: 24),
            SizedBox(
              width: 380,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  status,
                  price,
                  if (!details.hasActiveSubscription) ...[
                    const SizedBox(height: 14),
                    _BuyAction(details: details, onBuy: onBuy),
                  ],
                  _CodeLink(details: details, onTap: onActivateCode),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading({required this.details});

  final BundleDetailsModel details;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final card = details.card;
    final college = card.college?.name;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          card.name,
          style: GoogleFonts.cairo(
            fontSize: AppLayout.pick(phone: 22, tablet: 24, desktop: 26),
            fontWeight: FontWeight.w800,
            color: scheme.onSurface,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 4),
        Wrap(
          spacing: 14,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (college != null && college.isNotEmpty)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.account_balance_rounded,
                    size: 15,
                    color: scheme.primary,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    college,
                    style: GoogleFonts.cairo(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: scheme.onSurface.withValues(alpha: 0.65),
                    ),
                  ),
                ],
              ),
            BundleExpiryHint(expiresAt: card.expiresAt, large: true),
          ],
        ),
      ],
    );
  }
}

/// Courses, teachers and lessons at a glance.
class _QuickFacts extends StatelessWidget {
  const _QuickFacts({required this.details});

  final BundleDetailsModel details;

  @override
  Widget build(BuildContext context) {
    final courses = details.courses;
    final teachers = {
      for (final course in courses)
        if (course.teacher != null) course.teacher!.id,
    }.length;
    final lessons = courses.fold<int>(0, (sum, c) => sum + c.lecturesCount);
    return Row(
      children: [
        Expanded(
          child: _Fact(
            icon: Icons.layers_rounded,
            value: '${courses.length}',
            label: 'كورس',
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _Fact(
            icon: Icons.groups_rounded,
            value: '$teachers',
            label: teachers >= 3 && teachers <= 10 ? 'أساتذة' : 'أستاذ',
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _Fact(
            icon: Icons.play_lesson_rounded,
            value: '$lessons',
            label: lessons >= 3 && lessons <= 10 ? 'دروس' : 'درس',
          ),
        ),
      ],
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.icon, required this.value, required this.label});

  final IconData icon;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
      decoration: BoxDecoration(
        color: scheme.primary.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          Icon(icon, size: 20, color: scheme.primary),
          const SizedBox(height: 2),
          Text(
            value,
            style: GoogleFonts.cairo(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: scheme.onSurface,
              height: 1.3,
            ),
          ),
          Text(
            label,
            style: GoogleFonts.cairo(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: scheme.onSurface.withValues(alpha: 0.6),
              height: 1.3,
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, this.trailing});

  final String title;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Container(
          width: 4,
          height: 20,
          decoration: BoxDecoration(
            color: AppColors.secondary,
            borderRadius: BorderRadius.circular(4),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            title,
            style: GoogleFonts.cairo(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: scheme.primary,
              height: 1.4,
            ),
          ),
        ),
        if (trailing != null)
          Text(
            trailing!,
            style: GoogleFonts.cairo(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: scheme.onSurface.withValues(alpha: 0.55),
            ),
          ),
      ],
    );
  }
}

// ----------------------------------------------------------------- price

/// The standard price box, or the student's own breakdown when courses they
/// already own are taken off.
class _PriceArea extends StatelessWidget {
  const _PriceArea({required this.details});

  final BundleDetailsModel details;

  @override
  Widget build(BuildContext context) {
    if (details.hasActiveSubscription) return const SizedBox.shrink();
    final personal = details.personalPricing;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: personal != null && personal.showsDeduction
          ? _PersonalBreakdown(details: details, personal: personal)
          : _StandardPrice(details: details),
    );
  }
}

class _PriceCard extends StatelessWidget {
  const _PriceCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        color: dark ? AppColors.darkSurfaceVariant : scheme.surface,
        gradient: dark
            ? null
            : LinearGradient(
                begin: AlignmentDirectional.topStart,
                end: AlignmentDirectional.bottomEnd,
                colors: [
                  scheme.primary.withValues(alpha: 0.07),
                  AppColors.secondary.withValues(alpha: 0.07),
                ],
              ),
        border: Border.all(color: scheme.primary.withValues(alpha: 0.18)),
      ),
      child: child,
    );
  }
}

class _StandardPrice extends StatelessWidget {
  const _StandardPrice({required this.details});

  final BundleDetailsModel details;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final pricing = details.pricing;
    final hasDiscount =
        pricing.discountPercentage > 0 &&
        pricing.originalPrice > pricing.finalPrice;
    return _PriceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'سعر الباقة',
                  style: GoogleFonts.cairo(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: scheme.onSurface.withValues(alpha: 0.7),
                  ),
                ),
              ),
              if (hasDiscount)
                BundleDiscountBadge(percentage: pricing.discountPercentage),
            ],
          ),
          const SizedBox(height: 6),
          BundlePriceTag(
            finalPrice: details.amountToPay,
            originalPrice: hasDiscount ? pricing.originalPrice : null,
            large: true,
          ),
          if (hasDiscount && pricing.discountAmount > 0) ...[
            const SizedBox(height: 10),
            _SavedPill(
              text: 'وفّر ${bundleMoneyWithCurrency(pricing.discountAmount)}',
            ),
          ],
        ],
      ),
    );
  }
}

/// «سعر الباقة» → «خصم الكورسات المشترك بها» (listed) → «حسم الباقة» →
/// «المبلغ المطلوب منك», then «وفّرت X».
class _PersonalBreakdown extends StatelessWidget {
  const _PersonalBreakdown({required this.details, required this.personal});

  final BundleDetailsModel details;
  final BundlePersonalPricing personal;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final muted = scheme.onSurface.withValues(alpha: 0.6);
    final percent = details.pricing.discountPercentage;
    return _PriceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                Icons.auto_awesome_rounded,
                size: 18,
                color: AppColors.secondary,
              ),
              const SizedBox(width: 6),
              Text(
                'سعرك الخاص',
                style: GoogleFonts.cairo(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: scheme.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            percent > 0
                ? 'أنت مشترك ببعض كورسات الباقة، فلن تدفع ثمنها مرة أخرى، ونطبّق حسم الباقة (${bundlePercent(percent)}) على الكورسات الباقية.'
                : 'أنت مشترك ببعض كورسات الباقة، لذلك لن تدفع ثمنها مرة أخرى.',
            style: GoogleFonts.cairo(fontSize: 12, height: 1.5, color: muted),
          ),
          const SizedBox(height: 12),
          _BreakdownLine(
            label: 'مجموع أسعار كورسات الباقة',
            value: bundleMoneyWithCurrency(details.pricing.originalPrice),
          ),
          _BreakdownLine(
            label: 'خصم الكورسات المشترك بها',
            value:
                '− ${bundleMoneyWithCurrency(personal.ownedCoursesDeduction)}',
            valueColor: AppColors.success,
          ),
          for (final course in personal.ownedCourses)
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 12, bottom: 4),
              child: Row(
                children: [
                  Icon(
                    Icons.check_circle_rounded,
                    size: 13,
                    color: AppColors.success,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      course.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.cairo(fontSize: 12, color: muted),
                    ),
                  ),
                  Text(
                    bundleMoneyWithCurrency(course.price),
                    style: GoogleFonts.cairo(fontSize: 12, color: muted),
                  ),
                ],
              ),
            ),
          _BreakdownLine(
            label: 'الكورسات الباقية',
            value: bundleMoneyWithCurrency(personal.originalPrice),
          ),
          if (personal.discountAmount > 0)
            _BreakdownLine(
              label: percent > 0
                  ? 'حسم الباقة (${bundlePercent(percent)})'
                  : 'حسم الباقة',
              value: '− ${bundleMoneyWithCurrency(personal.discountAmount)}',
              valueColor: AppColors.success,
            ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Divider(height: 1, color: scheme.outline),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Text(
                  'المبلغ المطلوب منك',
                  style: GoogleFonts.cairo(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: scheme.onSurface,
                  ),
                ),
              ),
              BundlePriceTag(finalPrice: personal.finalPrice, large: true),
            ],
          ),
          if (personal.savedAmount > 0) ...[
            const SizedBox(height: 8),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: _SavedPill(
                text:
                    'وفّرت ${bundleMoneyWithCurrency(personal.savedAmount)} على سعر الباقة',
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _BreakdownLine extends StatelessWidget {
  const _BreakdownLine({
    required this.label,
    required this.value,
    this.valueColor,
  });

  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: GoogleFonts.cairo(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: scheme.onSurface.withValues(alpha: 0.8),
              ),
            ),
          ),
          Text(
            value,
            style: GoogleFonts.cairo(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: valueColor ?? scheme.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}

class _SavedPill extends StatelessWidget {
  const _SavedPill({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.success.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.savings_rounded, size: 15, color: AppColors.success),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              text,
              style: GoogleFonts.cairo(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.success,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- status

/// Where the student stands: subscribed, a receipt under review, or the last
/// refusal (with the admin's note and a retry).
class _StatusArea extends StatelessWidget {
  const _StatusArea({required this.details, required this.onRetry});

  final BundleDetailsModel details;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final subscription = details.subscription;
    final pending = details.pendingRequest;
    final rejected = details.lastRejectedRequest;
    final pendingParts = [
      if (pending?.createdAt != null)
        'أرسلت الإيصال في ${pending!.createdAt!.dmy}',
      if (pending?.finalAmount != null)
        'بمبلغ ${bundleMoneyWithCurrency(pending!.finalAmount!)}',
    ];
    final cards = <Widget>[
      if (subscription != null && subscription.isActive)
        _StatusCard(
          color: AppColors.success,
          icon: Icons.verified_rounded,
          title: subscription.expiresAt == null
              ? 'أنت مشترك بهذه الباقة'
              : 'أنت مشترك بهذه الباقة حتى ${subscription.expiresAt!.dmy}',
          message: subscription.byCode
              ? 'تم الاشتراك بكود تفعيل. كورسات الباقة تجدها في «اشتراكاتي».'
              : 'تم الاشتراك بإيصال دفع. كورسات الباقة تجدها في «اشتراكاتي».',
        )
      else if (subscription != null)
        _StatusCard(
          color: AppColors.greyDark,
          icon: Icons.history_rounded,
          title: 'انتهى اشتراكك بهذه الباقة',
          message: subscription.expiresAt == null
              ? null
              : 'انتهى في ${subscription.expiresAt!.dmy}',
        ),
      if (pending != null)
        _StatusCard(
          color: AppColors.secondary,
          icon: Icons.hourglass_top_rounded,
          title: 'طلبك قيد المراجعة',
          message: pendingParts.isEmpty
              ? 'سنُعلمك فور مراجعة الإيصال.'
              : '${pendingParts.join(' ')}. سنُعلمك فور مراجعته.',
        )
      else if (rejected != null && !(subscription?.isActive ?? false))
        _StatusCard(
          color: AppColors.red,
          icon: Icons.error_outline_rounded,
          title: 'تم رفض طلبك السابق',
          message: rejected.adminNote == null
              ? 'يمكنك مراجعة تفاصيل الدفع وإرسال إيصال جديد.'
              : 'سبب الرفض: ${rejected.adminNote}',
          action: details.canPurchase && !PaidContentPolicy.hidePaid
              ? TextButton.icon(
                  onPressed: onRetry,
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.red,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: Text(
                    'إعادة المحاولة',
                    style: GoogleFonts.cairo(fontWeight: FontWeight.w800),
                  ),
                )
              : null,
        ),
    ];
    if (cards.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final card in cards) ...[card, const SizedBox(height: 12)],
      ],
    );
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({
    required this.color,
    required this.icon,
    required this.title,
    this.message,
    this.action,
  });

  final Color color;
  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.16),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GoogleFonts.cairo(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: scheme.onSurface,
                    height: 1.45,
                  ),
                ),
                if (message != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    message!,
                    style: GoogleFonts.cairo(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      color: scheme.onSurface.withValues(alpha: 0.7),
                      height: 1.55,
                    ),
                  ),
                ],
                if (action != null)
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: action!,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------------- buy

/// The buy button (off, with the server's reason, when buying is blocked).
/// A receipt under review: no button, only [BundlePendingNotice].
class _BuyAction extends StatelessWidget {
  const _BuyAction({required this.details, required this.onBuy});

  final BundleDetailsModel details;
  final VoidCallback onBuy;

  @override
  Widget build(BuildContext context) {
    if (details.pendingRequest != null) return const BundlePendingNotice();
    final scheme = Theme.of(context).colorScheme;
    final can = details.canPurchase;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!can) ...[
          Row(
            children: [
              Icon(
                Icons.info_outline_rounded,
                size: 17,
                color: scheme.onSurface.withValues(alpha: 0.6),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  details.blockReason,
                  style: GoogleFonts.cairo(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: scheme.onSurface.withValues(alpha: 0.7),
                    height: 1.5,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
        ],
        CoursatyPrimaryButton(
          label: can
              ? 'اشترك بالباقة • ${bundleMoneyWithCurrency(details.amountToPay)}'
              : 'اشترك بالباقة',
          onPressed: can ? onBuy : null,
        ),
      ],
    );
  }
}

/// Where the buy button was, while the student's receipt is under review.
class BundlePendingNotice extends StatelessWidget {
  const BundlePendingNotice({super.key});

  static const text = 'طلبك قيد المعالجة، سيتم الموافقة عليه في أقل من 24 ساعة';

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.hourglass_top_rounded,
            size: 22,
            color: AppColors.secondary,
          ),
          const SizedBox(height: 4),
          Text(
            text,
            textAlign: TextAlign.center,
            style: GoogleFonts.cairo(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: scheme.onSurface.withValues(alpha: 0.8),
              height: 1.55,
            ),
          ),
        ],
      ),
    );
  }
}

/// Phone: the price and the buy button, always in reach.
class _BuyBar extends StatelessWidget {
  const _BuyBar({required this.details, required this.onBuy});

  final BundleDetailsModel details;
  final VoidCallback onBuy;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final can = details.canPurchase;
    return Container(
      decoration: BoxDecoration(
        color: dark ? AppColors.darkSurfaceVariant : scheme.surface,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: dark ? 0.3 : 0.08),
            blurRadius: 16,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: can
              ? Row(
                  children: [
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'المبلغ المطلوب',
                          style: GoogleFonts.cairo(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: scheme.onSurface.withValues(alpha: 0.6),
                          ),
                        ),
                        BundlePriceTag(finalPrice: details.amountToPay),
                      ],
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: CoursatyPrimaryButton(
                        label: 'اشترك الآن',
                        onPressed: onBuy,
                      ),
                    ),
                  ],
                )
              : _BuyAction(details: details, onBuy: onBuy),
        ),
      ),
    );
  }
}

/// «لديك كود تفعيل للباقة؟»: bundle codes go through the usual activation.
class _CodeLink extends StatelessWidget {
  const _CodeLink({required this.details, required this.onTap});

  final BundleDetailsModel details;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    if (details.hasActiveSubscription || PaidContentPolicy.hidePaid) {
      return const SizedBox.shrink();
    }
    return Align(
      alignment: AlignmentDirectional.center,
      child: TextButton.icon(
        onPressed: onTap,
        icon: const Icon(Icons.qr_code_scanner_rounded, size: 18),
        label: Text(
          'لديك كود تفعيل للباقة؟ فعّله الآن',
          style: GoogleFonts.cairo(fontSize: 13, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}

// --------------------------------------------------------------- courses

class _IncludedCourseTile extends StatelessWidget {
  const _IncludedCourseTile({required this.course});

  final BundleCourse course;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final unavailable = !course.isAvailable;
    final url = course.imageUrl?.trim();
    // Only the year and the semester (the product owner's choice).
    final chips = <Widget>[
      if (course.year?.name.isNotEmpty == true)
        ChipWidget(
          text: course.year!.name,
          iconPath: AppAssets.iconLayers,
          iconColor: AppColors.secondary,
        ),
      if (course.season?.name.isNotEmpty == true)
        ChipWidget(
          text: course.season!.name,
          iconPath: AppAssets.iconDocument,
          iconColor: scheme.primary,
        ),
    ];
    final tile = AppPressable(
      onTap: () => context.push(
        '${GRouter.config.applicationRoutes.courseDetails}/${course.id}',
      ),
      makeScaleEffectLight: true,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: dark ? AppColors.darkSurfaceVariant : scheme.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: course.isOwned
                ? AppColors.success.withValues(alpha: 0.45)
                : scheme.outline,
            width: course.isOwned ? 1.2 : 0.85,
          ),
          boxShadow: const [AppColors.cardShadow],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                width: 120,
                height: 80,
                child: url == null || url.isEmpty
                    ? const BundleImagePlaceholder()
                    : _WholeCourseImage(url: url),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          course.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.cairo(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: scheme.onSurface,
                            height: 1.4,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      _CourseStateBadge(course: course),
                    ],
                  ),
                  if (chips.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(spacing: 6, children: chips),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
    if (!unavailable) return tile;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Opacity(opacity: 0.5, child: tile),
        Padding(
          padding: const EdgeInsets.only(top: 6, right: 4, left: 4),
          child: Row(
            children: [
              Icon(
                Icons.info_outline_rounded,
                size: 14,
                color: scheme.onSurface.withValues(alpha: 0.6),
              ),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  'هذا الكورس غير متاح حالياً، لا يُحتسب في السعر ولا يُضاف عند الاشتراك.',
                  style: GoogleFonts.cairo(
                    fontSize: 11.5,
                    color: scheme.onSurface.withValues(alpha: 0.6),
                    height: 1.5,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// A course picture shown whole, whatever its shape: the picture fits the
/// box and a blurred copy of it fills the sides (a square crop cut off
/// the sides of the teachers' wide pictures).
class _WholeCourseImage extends StatelessWidget {
  const _WholeCourseImage({required this.url});

  final String url;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        ImageFiltered(
          imageFilter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: CachedNetworkImage(
            imageUrl: url,
            fit: BoxFit.cover,
            placeholder: (_, _) => const ImageSkeleton(),
            errorWidget: (_, _, _) => const BundleImagePlaceholder(),
          ),
        ),
        ColoredBox(color: Colors.black.withValues(alpha: 0.12)),
        CachedNetworkImage(
          imageUrl: url,
          fit: BoxFit.contain,
          placeholder: (_, _) => const SizedBox.shrink(),
          errorWidget: (_, _, _) => const SizedBox.shrink(),
        ),
      ],
    );
  }
}

/// «مشترك حتى …», «غير متاح» or the course's own price.
class _CourseStateBadge extends StatelessWidget {
  const _CourseStateBadge({required this.course});

  final BundleCourse course;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (course.isOwned) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: AppColors.success,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.check_rounded, size: 13, color: Colors.white),
                const SizedBox(width: 3),
                Text(
                  'مشترك',
                  style: GoogleFonts.cairo(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
          if (course.ownedUntil != null)
            Text(
              'حتى ${course.ownedUntil!.dmy}',
              style: GoogleFonts.cairo(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: AppColors.success,
                height: 1.5,
              ),
            ),
        ],
      );
    }
    if (!course.isAvailable) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(
          color: scheme.onSurface.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          'غير متاح',
          style: GoogleFonts.cairo(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: scheme.onSurface.withValues(alpha: 0.7),
            height: 1.4,
          ),
        ),
      );
    }
    if (course.price <= 0 || PaidContentPolicy.hidePaid) {
      return const SizedBox.shrink();
    }
    return Text(
      bundleMoneyWithCurrency(course.price),
      style: GoogleFonts.cairo(
        fontSize: 12.5,
        fontWeight: FontWeight.w800,
        color: scheme.primary,
        height: 1.4,
      ),
    );
  }
}
