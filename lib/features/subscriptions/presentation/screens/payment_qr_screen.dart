import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:coursaty_student_and_teacher/app/widgets/activate_code_dialog.dart';
import 'package:coursaty_student_and_teacher/app/widgets/coursaty_button.dart';
import 'package:coursaty_student_and_teacher/core/common/constant/configuration/feature_flags.dart';
import 'package:coursaty_student_and_teacher/core/common/constant/design/app_assets.dart';
import 'package:coursaty_student_and_teacher/core/common/helper/helper_functions.dart';
import 'package:coursaty_student_and_teacher/core/security/screen_capture_policy.dart';
import 'package:coursaty_student_and_teacher/core/utils/extensions/build_context.dart';
import 'package:coursaty_student_and_teacher/features/app/presentation/bloc/app_bloc.dart';
import 'package:coursaty_student_and_teacher/features/bundles/data/models/bundle_models.dart';
import 'package:coursaty_student_and_teacher/features/subscriptions/data/models/course_interest_model.dart';
import 'package:coursaty_student_and_teacher/features/subscriptions/data/models/payment_page_texts.dart';
import 'package:coursaty_student_and_teacher/features/subscriptions/data/services/qr_image_saver.dart';
import 'package:coursaty_student_and_teacher/features/subscriptions/presentation/bloc/subscription_bloc.dart';
import 'package:coursaty_student_and_teacher/features/subscriptions/presentation/screens/receipt_upload_screen.dart';
import 'package:coursaty_student_and_teacher/features/subscriptions/presentation/widgets/payment_video_link.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:no_screenshot/no_screenshot.dart';
import 'package:no_screenshot/screenshot_snapshot.dart';

import '../../../../core/platform/app_layout.dart';
import '../../../../core/routes/router.dart';
import '../../../../core/theme/app_colors.dart';
import '../widgets/payment_skeleton.dart';
import '../../../../app/widgets/skeleton/skeleton.dart';
import 'package:coursaty_student_and_teacher/services/haptics/app_haptics.dart';

enum _InterestSaveOrigin { screenshot, manual, qrDownload }

class PaymentQrScreen extends StatefulWidget {
  const PaymentQrScreen({super.key, required this.courseId, this.qrImageSaver})
    : bundle = null;

  /// A bundle bought by Sham Cash receipt: the same page, the amount and QR
  /// from the bundle page, no «اهتماماتي» (courses only). Pops with true
  /// once the receipt was sent.
  const PaymentQrScreen.bundle({
    super.key,
    required BundlePaymentTarget this.bundle,
    this.qrImageSaver,
  }) : courseId = '';

  final String courseId;
  final BundlePaymentTarget? bundle;
  final QrImageSaver? qrImageSaver;

  @override
  State<PaymentQrScreen> createState() => _PaymentQrScreenState();
}

class _PaymentQrScreenState extends State<PaymentQrScreen> {
  final NoScreenshot _noScreenshot = NoScreenshot.instance;
  late final ScreenCaptureLease _captureLease;
  StreamSubscription<ScreenshotSnapshot>? _screenshotSubscription;
  bool _savingInterest = false;
  bool _interestSaved = false;
  bool _downloadingQr = false;
  _InterestSaveOrigin? _interestSaveOrigin;

  BundlePaymentTarget? get _bundle => widget.bundle;

  /// The bundle's payment, in the course page's shape (name, image, amount,
  /// QR and video).
  late final CoursePaymentInfo? _bundleInfo = _bundle == null
      ? null
      : CoursePaymentInfo(
          id: _bundle!.bundleId,
          name: _bundle!.name,
          imageUrl: _bundle!.imageUrl,
          basePrice: _bundle!.amount,
          paymentQrUrl: _bundle!.paymentQrUrl,
          paymentQrUrls: _bundle!.paymentQrUrls,
          paymentVideoUrl: _bundle!.paymentVideoUrl,
          isFree: false,
          isExpired: false,
          texts: _bundle!.texts,
        );

  @override
  void initState() {
    super.initState();
    _captureLease = ScreenCapturePolicy.instance.temporarilyAllowCapture();
    context.read<AppBloc>().add(GetCustomerServiceEvent());
    // A bundle has no «اهتماماتي» (a screenshot saves nothing).
    if (_bundle != null) return;
    context.read<SubscriptionBloc>().add(
      LoadCoursePaymentInfo(widget.courseId),
    );
    _listenForScreenshots();
  }

  Future<void> _listenForScreenshots() async {
    _screenshotSubscription = _noScreenshot.screenshotStream.listen((snapshot) {
      if (snapshot.wasScreenshotTaken) {
        _saveInterest(
          InterestSource.qrScreenshot,
          origin: _InterestSaveOrigin.screenshot,
        );
      }
    });
    try {
      await _noScreenshot.startScreenshotListening();
    } catch (_) {
      // The manual save action remains available on unsupported devices.
    }
  }

  void _saveInterest(
    InterestSource source, {
    _InterestSaveOrigin origin = _InterestSaveOrigin.manual,
  }) {
    if (_savingInterest || _interestSaved) return;
    final info = context.read<SubscriptionBloc>().state.paymentInfo;
    if (info == null || !info.canStartReceiptFlow) return;
    _savingInterest = true;
    _interestSaveOrigin = origin;
    context.read<SubscriptionBloc>().add(
      SaveCourseInterest(courseId: widget.courseId, source: source),
    );
  }

  /// Downloads the account image shown ([index] in
  /// [CoursePaymentInfo.paymentQrUrls]).
  Future<void> _downloadQr(CoursePaymentInfo info, int index) async {
    if (_downloadingQr) return;
    final urls = info.paymentQrUrls;
    if (index < 0 || index >= urls.length) return;
    final qrUrl = urls[index];

    setState(() => _downloadingQr = true);
    try {
      final safeCourseId = (_bundle?.bundleId ?? widget.courseId).replaceAll(
        RegExp(r'[^A-Za-z0-9_-]'),
        '_',
      );
      await (widget.qrImageSaver ?? QrImageSaver()).saveFromUrl(
        url: qrUrl,
        fileName: index == 0
            ? 'coursaty_qr_$safeCourseId'
            : 'coursaty_qr_${safeCourseId}_${index + 1}',
      );

      if (!mounted) return;
      setState(() => _downloadingQr = false);
      if (_interestSaved || _bundle != null) {
        _showSnack('تم تنزيل صورة QR في معرض الصور.');
      } else {
        _saveInterest(
          InterestSource.manual,
          origin: _InterestSaveOrigin.qrDownload,
        );
      }
    } on QrImageSaveException catch (error) {
      if (!mounted) return;
      setState(() => _downloadingQr = false);
      _showSnack(_downloadErrorMessage(error.failure));
    } catch (_) {
      if (!mounted) return;
      setState(() => _downloadingQr = false);
      _showSnack('تعذر تنزيل صورة QR. حاول مجددًا.');
    }
  }

  void _showSnack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  String _downloadErrorMessage(QrImageSaveFailure failure) => switch (failure) {
    QrImageSaveFailure.accessDenied =>
      'تعذر حفظ الصورة. اسمح للتطبيق بالوصول إلى معرض الصور ثم أعد المحاولة.',
    QrImageSaveFailure.network =>
      'تعذر تنزيل صورة QR. تحقق من اتصالك ثم أعد المحاولة.',
    QrImageSaveFailure.notEnoughSpace =>
      'لا توجد مساحة كافية في الجهاز لحفظ صورة QR.',
    QrImageSaveFailure.unsupportedFormat =>
      'صيغة صورة QR غير مدعومة على هذا الجهاز.',
    QrImageSaveFailure.unexpected => 'تعذر حفظ صورة QR. حاول مجددًا.',
  };

  Future<void> _openReceipt() async {
    final bundle = _bundle;
    if (bundle != null) {
      final sent = await context.pushPage<bool>(
        ReceiptUploadScreen.bundle(
          bundleId: bundle.bundleId,
          bundleName: bundle.name,
        ),
      );
      // Back to the bundle page, which then shows the request under review.
      if (sent == true && mounted) Navigator.of(context).pop(true);
      return;
    }
    final info = context.read<SubscriptionBloc>().state.paymentInfo;
    if (info == null || !info.canStartReceiptFlow) return;
    context.pushPage(
      ReceiptUploadScreen(courseId: widget.courseId, courseName: info.name),
    );
  }

  @override
  void dispose() {
    _screenshotSubscription?.cancel();
    _noScreenshot.stopScreenshotListening();
    _captureLease.release();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<SubscriptionBloc, SubscriptionState>(
      listenWhen: (previous, current) =>
          previous.saveInterestStatus != current.saveInterestStatus,
      listener: (context, state) {
        // Bookmark result: confirmed by the server.
        if (state.saveInterestStatus.isSuccess) {
          AppHaptics.success();
          final origin = _interestSaveOrigin;
          setState(() {
            _interestSaved = true;
            _savingInterest = false;
            _interestSaveOrigin = null;
          });
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                origin == _InterestSaveOrigin.qrDownload
                    ? 'تم تنزيل صورة QR وحفظ الكورس في اهتماماتي.'
                    : 'تم حفظ الكورس في اهتماماتي. يمكنك رفع الإيصال الآن أو لاحقًا.',
              ),
            ),
          );
        } else if (state.saveInterestStatus.isFailed) {
          AppHaptics.error();
          final origin = _interestSaveOrigin;
          setState(() => _savingInterest = false);
          _interestSaveOrigin = null;
          _showSnack(
            origin == _InterestSaveOrigin.qrDownload
                ? 'تم تنزيل صورة QR، لكن تعذر حفظ الكورس في اهتماماتي: ${state.errorMessage}'
                : state.errorMessage,
          );
        }
      },
      builder: (context, state) {
        final isBundle = _bundle != null;
        // A bundle's payment comes from its page: nothing to load here.
        final info = isBundle ? _bundleInfo : state.paymentInfo;
        final loading = !isBundle && state.paymentInfoStatus.isLoading;
        final failed = !isBundle && state.paymentInfoStatus.isFailed;
        final texts = info?.texts ?? const PaymentPageTexts();
        return Scaffold(
          appBar: AppBar(title: Text(texts.title)),
          body: SafeArea(
            child: loading
                ? const PaymentPageSkeleton()
                : failed
                ? _PaymentMessage(
                    icon: Icons.cloud_off_outlined,
                    text:
                        'تعذر تحميل بيانات الدفع. تحقق من اتصالك ثم أعد المحاولة.',
                    onRetry: () => context.read<SubscriptionBloc>().add(
                      LoadCoursePaymentInfo(widget.courseId),
                    ),
                  )
                : info == null
                ? _PaymentMessage(
                    icon: Icons.qr_code_2_outlined,
                    text:
                        'رمز الدفع غير متاح لهذا الكورس حاليًا. يرجى المحاولة لاحقًا.',
                    onRetry: () => context.read<SubscriptionBloc>().add(
                      LoadCoursePaymentInfo(widget.courseId),
                    ),
                  )
                : !info.canStartReceiptFlow
                ? _PaymentMessage(
                    icon: info.isExpiredNow
                        ? Icons.event_busy_outlined
                        : Icons.block_outlined,
                    text: isBundle
                        ? (info.hasPaymentQr
                              ? 'لا يمكن الاشتراك بهذه الباقة حالياً.'
                              : 'رمز الدفع غير متاح لهذه الباقة حالياً.')
                        : info.ineligibilityReason,
                    retryLabel: isBundle ? 'رجوع' : null,
                    onRetry: isBundle
                        ? () => Navigator.of(context).pop()
                        : () => context.read<SubscriptionBloc>().add(
                            LoadCoursePaymentInfo(widget.courseId),
                          ),
                  )
                : LayoutBuilder(
                    builder: (context, constraints) => SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(
                            maxWidth: kPaymentPageMaxWidth,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _CourseSummary(
                                info: info,
                                amountLabel: texts.amountLabel,
                                bundleCoursesCount: _bundle?.coursesCount,
                              ),
                              const SizedBox(height: 16),
                              _PaymentSection(
                                icon: Icons.checklist_rounded,
                                title: texts.stepsTitle,
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    _StepsTimeline(
                                      steps: texts.steps(bundle: isBundle),
                                    ),
                                    PaymentVideoLink(
                                      url: info.paymentVideoLink,
                                      label: texts.videoLinkLabel,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 16),
                              PaymentAccountImages(
                                urls: info.paymentQrUrls,
                                imageSize: constraints.maxWidth >= 600
                                    ? 330
                                    : 260,
                                isDownloading: _downloadingQr,
                                onDownload: (index) => _downloadQr(info, index),
                                downloadLabel: texts.qrDownloadLabel,
                                semanticLabel: isBundle
                                    ? 'رمز QR للدفع الخاص بالباقة'
                                    : 'رمز QR للدفع الخاص بالكورس',
                                caption: texts.qrCaption(bundle: isBundle),
                              ),
                              const SizedBox(height: 16),
                              _QrSupportActions(title: texts.helpTitle),
                              const SizedBox(height: 20),
                              // A bundle: no «اهتماماتي», the receipt
                              // straight away.
                              if (!_interestSaved && !isBundle)
                                CoursatySecondaryButton(
                                  label: 'حفظ في اهتماماتي',
                                  isLoading: _savingInterest,
                                  onPressed: _downloadingQr
                                      ? null
                                      : () => _saveInterest(
                                          InterestSource.manual,
                                        ),
                                )
                              else ...[
                                CoursatyPrimaryButton(
                                  label: 'رفع الإيصال الآن',
                                  onPressed: _openReceipt,
                                ),
                                const SizedBox(height: 12),
                                CoursatySecondaryButton(
                                  label: 'لاحقًا',
                                  onPressed: () => Navigator.of(context).pop(),
                                ),
                              ],
                              if (SubscriptionFeatureFlags
                                  .showLegacySubscriptionMethods) ...[
                                const SizedBox(height: 24),
                                const _LegacyMethods(),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
          ),
        );
      },
    );
  }
}

/// The page's content width on a wide screen (the skeleton uses it too).
const double kPaymentPageMaxWidth = 560;

/// What is being bought and how much, on Coursaty's teal (the bundles
/// page's banner colours).
class _CourseSummary extends StatelessWidget {
  const _CourseSummary({
    required this.info,
    required this.amountLabel,
    this.bundleCoursesCount,
  });
  final CoursePaymentInfo info;
  final String amountLabel;

  /// A bundle: its paid courses (shown above the name); null for a course.
  final int? bundleCoursesCount;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final isBundle = bundleCoursesCount != null;
    final placeholder = Container(
      width: 64,
      height: 64,
      color: Colors.white.withValues(alpha: 0.16),
      child: Icon(
        isBundle ? Icons.inventory_2_rounded : Icons.school_rounded,
        color: Colors.white,
        size: 28,
      ),
    );
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: dark
              ? const [Color(0xFF1F6366), Color(0xFF15474A)]
              : const [Color(0xFF2A8C90), Color(0xFF1F6366)],
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: dark ? 0.2 : 0.25),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.22),
              borderRadius: BorderRadius.circular(16),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: info.imageUrl == null || info.imageUrl!.isEmpty
                  ? placeholder
                  : CachedNetworkImage(
                      imageUrl: info.imageUrl!,
                      width: 64,
                      height: 64,
                      fit: BoxFit.cover,
                      placeholder: (_, _) =>
                          const ImageSkeleton(width: 64, height: 64),
                      errorWidget: (_, _, _) => placeholder,
                    ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (isBundle)
                  Text(
                    bundleCoursesCount! > 0
                        ? 'باقة • $bundleCoursesCount كورس'
                        : 'باقة',
                    style: GoogleFonts.cairo(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.secondary,
                    ),
                  ),
                Text(
                  info.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.cairo(
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                    height: 1.45,
                    color: Colors.white,
                  ),
                ),
                if (info.isPriceVisible) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(30),
                    ),
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: '$amountLabel ',
                            style: GoogleFonts.cairo(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: Colors.white.withValues(alpha: 0.85),
                            ),
                          ),
                          TextSpan(
                            text: '${info.finalPrice} ل.س',
                            style: GoogleFonts.cairo(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: AppColors.secondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A titled card of the page (steps, help).
class _PaymentSection extends StatelessWidget {
  const _PaymentSection({
    required this.icon,
    required this.title,
    required this.child,
  });

  final IconData icon;
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: _cardDecoration(colors),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: colors.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 20, color: colors.primary),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: GoogleFonts.cairo(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: colors.onSurface,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

BoxDecoration _cardDecoration(ColorScheme colors) => BoxDecoration(
  color: colors.surface,
  borderRadius: BorderRadius.circular(18),
  border: Border.all(color: colors.primary.withValues(alpha: .16)),
  boxShadow: const [
    BoxShadow(color: Color(0x12000000), blurRadius: 12, offset: Offset(0, 3)),
  ],
);

/// Numbered steps joined by a line.
class _StepsTimeline extends StatelessWidget {
  const _StepsTimeline({required this.steps});
  final List<String> steps;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      children: [
        for (var i = 0; i < steps.length; i++)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: 30,
                  child: Column(
                    children: [
                      Container(
                        width: 30,
                        height: 30,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: colors.primary,
                          shape: BoxShape.circle,
                        ),
                        child: Text(
                          '${i + 1}',
                          style: GoogleFonts.cairo(
                            color: colors.onPrimary,
                            fontWeight: FontWeight.w800,
                            fontSize: 14,
                            height: 1.2,
                          ),
                        ),
                      ),
                      if (i < steps.length - 1)
                        Expanded(
                          child: Container(
                            width: 2,
                            margin: const EdgeInsets.symmetric(vertical: 3),
                            decoration: BoxDecoration(
                              color: colors.primary.withValues(alpha: 0.22),
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(
                      top: 2,
                      bottom: i < steps.length - 1 ? 14 : 0,
                    ),
                    child: Text(
                      steps[i],
                      style: GoogleFonts.cairo(
                        fontSize: 14,
                        height: 1.6,
                        color: colors.onSurface,
                      ),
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

/// The account image(s) students pay to. Two images scroll side by side
/// (swipe, or drag with the mouse on desktop) with dots under them; one image
/// shows alone, without dots. Each keeps the page's full image size.
class PaymentAccountImages extends StatefulWidget {
  const PaymentAccountImages({
    super.key,
    required this.urls,
    required this.imageSize,
    required this.isDownloading,
    required this.onDownload,
    required this.downloadLabel,
    required this.semanticLabel,
    required this.caption,
  });

  final List<String> urls;

  /// The image's side; smaller only when the card itself is narrower.
  final double imageSize;
  final bool isDownloading;

  /// Downloads the image shown (its index in [urls]).
  final ValueChanged<int> onDownload;
  final String downloadLabel;
  final String semanticLabel;
  final String caption;

  @override
  State<PaymentAccountImages> createState() => _PaymentAccountImagesState();
}

class _PaymentAccountImagesState extends State<PaymentAccountImages> {
  final PageController _controller = PageController();
  int _page = 0;

  @override
  void didUpdateWidget(covariant PaymentAccountImages oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_page >= widget.urls.length) _page = 0;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _goTo(int page) {
    if (!_controller.hasClients) return;
    _controller.animateToPage(
      page,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final urls = widget.urls;
    final many = urls.length > 1;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 18, 14, 16),
      decoration: _cardDecoration(colors),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = constraints.maxWidth < widget.imageSize
              ? constraints.maxWidth
              : widget.imageSize;
          Widget image(int index) => Semantics(
            label: many
                ? '${widget.semanticLabel} ${index + 1} من ${urls.length}'
                : widget.semanticLabel,
            image: true,
            child: Center(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: CachedNetworkImage(
                  imageUrl: urls[index],
                  width: size,
                  height: size,
                  fit: BoxFit.contain,
                  placeholder: (_, _) =>
                      ImageSkeleton(width: size, height: size),
                  errorWidget: (_, _, _) => SizedBox(
                    width: size,
                    height: size,
                    child: const Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.qr_code_2_outlined, size: 44),
                          SizedBox(height: 8),
                          Text('تعذر تحميل رمز الدفع'),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!many)
                image(0)
              else ...[
                SizedBox(
                  height: size,
                  child: HorizontalMouseDrag(
                    child: PageView.builder(
                      controller: _controller,
                      itemCount: urls.length,
                      onPageChanged: (page) => setState(() => _page = page),
                      itemBuilder: (_, index) => image(index),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                PaymentImageDots(
                  count: urls.length,
                  current: _page,
                  onSelect: _goTo,
                ),
              ],
              const SizedBox(height: 14),
              OutlinedButton.icon(
                onPressed: widget.isDownloading
                    ? null
                    : () => widget.onDownload(_page),
                icon: widget.isDownloading
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : SvgPicture.asset(
                        AppAssets.iconDownload,
                        width: 20,
                        height: 20,
                        colorFilter: ColorFilter.mode(
                          colors.primary,
                          BlendMode.srcIn,
                        ),
                      ),
                label: Text(
                  widget.isDownloading
                      ? 'جارٍ تنزيل الصورة...'
                      : widget.downloadLabel,
                  style: GoogleFonts.cairo(fontWeight: FontWeight.w700),
                ),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                  foregroundColor: colors.primary,
                  side: BorderSide(color: colors.primary.withValues(alpha: .7)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: AppColors.secondary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(top: 2),
                      child: Icon(
                        Icons.info_outline_rounded,
                        size: 18,
                        color: AppColors.secondary,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        widget.caption,
                        style: GoogleFonts.cairo(
                          fontSize: 13,
                          height: 1.6,
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// One dot per account image; the shown one is a wider pill. A tap shows
/// that image.
class PaymentImageDots extends StatelessWidget {
  const PaymentImageDots({
    super.key,
    required this.count,
    required this.current,
    required this.onSelect,
  });

  final int count;
  final int current;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < count; i++)
          Semantics(
            button: true,
            selected: i == current,
            label: 'الصورة ${i + 1} من $count',
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => onSelect(i),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  curve: Curves.easeOut,
                  width: i == current ? 22 : 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: i == current
                        ? colors.primary
                        : colors.primary.withValues(alpha: 0.25),
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _PaymentMessage extends StatelessWidget {
  const _PaymentMessage({
    required this.icon,
    required this.text,
    required this.onRetry,
    this.retryLabel,
  });
  final IconData icon;
  final String text;
  final VoidCallback onRetry;
  final String? retryLabel;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 48),
          const SizedBox(height: 12),
          Text(text, textAlign: TextAlign.center),
          const SizedBox(height: 16),
          CoursatyPrimaryButton(
            label: retryLabel ?? 'إعادة المحاولة',
            onPressed: onRetry,
          ),
        ],
      ),
    ),
  );
}

class _QrSupportActions extends StatelessWidget {
  const _QrSupportActions({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AppBloc, AppState>(
      builder: (context, state) {
        final support = state.customerServiceModel;
        return _PaymentSection(
          icon: Icons.support_agent_rounded,
          title: title,
          child: Row(
            children: [
              Expanded(
                child: _SupportChannelButton(
                  label: 'واتساب',
                  icon: SvgPicture.asset(
                    AppAssets.whatsapp,
                    width: 20,
                    height: 20,
                  ),
                  color: const Color(0xFF25D366),
                  url: support?.whatsappUrl,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _SupportChannelButton(
                  label: 'تلغرام',
                  icon: Image.asset(
                    AppAssets.telegramIcon,
                    width: 20,
                    height: 20,
                    fit: BoxFit.contain,
                  ),
                  color: const Color(0xFF179CFF),
                  // A chat with the technical-support number; Coursaty's
                  // Telegram channel only when no number is set.
                  url:
                      support?.technicalSupportTelegramUrl ??
                      support?.telegramUrl,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _SupportChannelButton extends StatelessWidget {
  const _SupportChannelButton({
    required this.label,
    required this.icon,
    required this.color,
    required this.url,
  });

  final String label;
  final Widget icon;
  final Color color;
  final String? url;

  Future<void> _open(BuildContext context) async {
    if (url == null || url!.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('رابط دعم $label غير متاح حاليًا.')),
      );
      return;
    }
    try {
      await HelperFunctions.urlLauncher(url!);
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذر فتح $label. حاول مجددًا.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'التواصل مع الدعم عبر $label',
      child: OutlinedButton.icon(
        onPressed: () => _open(context),
        icon: icon,
        label: Text(
          label,
          style: GoogleFonts.cairo(fontWeight: FontWeight.w700),
        ),
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(48),
          foregroundColor: color,
          side: BorderSide(color: color.withValues(alpha: .7)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    );
  }
}

class _LegacyMethods extends StatelessWidget {
  const _LegacyMethods();

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        children: [
          const Expanded(child: Divider()),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Text(
              'طرق اشتراك أخرى',
              style: GoogleFonts.cairo(fontSize: 13),
            ),
          ),
          const Expanded(child: Divider()),
        ],
      ),
      const SizedBox(height: 12),
      CoursatySecondaryButton(
        label: 'لديّ كود اشتراك',
        onPressed: () => showDialog(
          context: context,
          builder: (_) => const ActivateCodeDialog(),
        ),
      ),
      const SizedBox(height: 10),
      CoursatySecondaryButton(
        label: 'نقاط البيع',
        onPressed: () =>
            context.push(GRouter.config.applicationRoutes.pointsOfSale),
      ),
      BlocBuilder<AppBloc, AppState>(
        builder: (context, state) {
          final phone = state.customerServiceModel?.technicalSupportPhone;
          return phone == null
              ? const SizedBox.shrink()
              : Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: CoursatySecondaryButton(
                    label: 'الدعم الفني',
                    onPressed: () => HelperFunctions.openCallApp(phone),
                  ),
                );
        },
      ),
    ],
  );
}
