import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:pinput/pinput.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/ascii_digits_formatter.dart';

/// The reset code in copied [text] (the bot's «نسخ الرمز» button copies it
/// alone), or null when the text is anything else. Arabic digits count.
String? resetCodeIn(String? text, {int length = 6}) {
  final compact = (text ?? '').replaceAll(RegExp(r'\s'), '');
  if (compact.length != length) return null;
  final digits = AsciiDigitsFormatter.normalize(compact);
  return digits.length == length ? digits : null;
}

/// Where the code's check is: the boxes are coloured by it.
enum ResetCodeStatus {
  /// Typing.
  idle,

  /// Sent to the server.
  checking,

  /// Right code: green.
  success,

  /// Wrong or expired code: red, and the boxes shake.
  error,
}

/// The 6-digit code from the Telegram bot: one box per digit (`pinput`),
/// read left to right even in the RTL page, pasting the whole code works and
/// phones offer it from the keyboard (one-time-code autofill).
/// A form field: [validator] runs with the page's `Form`. [status] colours
/// the boxes (green / red); every new [errorCount] shakes them.
class ResetCodeField extends StatefulWidget {
  const ResetCodeField({
    super.key,
    required this.controller,
    this.onCompleted,
    this.onChanged,
    this.validator,
    this.status = ResetCodeStatus.idle,
    this.errorCount = 0,
    this.label = 'رمز التحقق',
    this.length = 6,
  });

  final TextEditingController controller;
  final ValueChanged<String>? onCompleted;
  final ValueChanged<String>? onChanged;
  final FormFieldValidator<String>? validator;
  final ResetCodeStatus status;

  /// Raised by the page on each wrong code, so a second wrong code shakes too.
  final int errorCount;
  final String label;
  final int length;

  static const double gap = 8;
  static const double maxBoxWidth = 54;
  static const success = Color(0xFF2E9E44);

  @override
  State<ResetCodeField> createState() => _ResetCodeFieldState();
}

class _ResetCodeFieldState extends State<ResetCodeField>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shake = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 480),
  );

  @override
  void didUpdateWidget(covariant ResetCodeField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.status == ResetCodeStatus.error &&
        widget.errorCount != oldWidget.errorCount) {
      _shake.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _shake.dispose();
    super.dispose();
  }

  /// A damped side-to-side movement, in pixels.
  double get _offset {
    final t = _shake.value;
    if (t == 0 || t == 1) return 0;
    return math.sin(t * math.pi * 6) * 10 * (1 - t);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final status = widget.status;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(widget.label, style: theme.textTheme.titleMedium),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (context, constraints) {
            final length = widget.length;
            // Six boxes always fit the line: narrow phones get smaller ones.
            final width = math.min(
              ResetCodeField.maxBoxWidth,
              (constraints.maxWidth - ResetCodeField.gap * (length - 1)) /
                  length,
            );
            final height = width * 1.15;
            final radius = BorderRadius.circular(width * 0.26);

            PinTheme themed(Color? accent, {double borderWidth = 1.5}) {
              return PinTheme(
                width: width,
                height: height,
                textStyle: GoogleFonts.cairo(
                  fontSize: width * 0.44,
                  fontWeight: FontWeight.w800,
                  color: accent ?? scheme.onSurface,
                  height: 1.1,
                ),
                decoration: BoxDecoration(
                  color: accent?.withValues(alpha: 0.08) ?? scheme.surface,
                  borderRadius: radius,
                  border: Border.all(
                    color: accent ?? scheme.outline,
                    width: accent == null ? 1 : borderWidth,
                  ),
                  boxShadow: [
                    if (accent == null)
                      AppColors.inputShadow
                    else
                      BoxShadow(
                        color: accent.withValues(alpha: 0.16),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                  ],
                ),
              );
            }

            final base = themed(null);
            final success = themed(ResetCodeField.success);
            final error = themed(scheme.error);
            final submitted = switch (status) {
              ResetCodeStatus.success => success,
              ResetCodeStatus.error => error,
              _ => base.copyDecorationWith(
                color: scheme.primary.withValues(alpha: 0.08),
                border: Border.all(
                  color: scheme.primary.withValues(alpha: 0.55),
                ),
              ),
            };

            final pinput = Pinput(
              length: length,
              controller: widget.controller,
              validator: widget.validator,
              pinputAutovalidateMode: PinputAutovalidateMode.onSubmit,
              onCompleted: widget.onCompleted,
              onChanged: widget.onChanged,
              readOnly:
                  status == ResetCodeStatus.checking ||
                  status == ResetCodeStatus.success,
              forceErrorState: status == ResetCodeStatus.error,
              keyboardType: TextInputType.number,
              inputFormatters: [
                AsciiDigitsFormatter(),
                FilteringTextInputFormatter.digitsOnly,
              ],
              hapticFeedbackType: HapticFeedbackType.lightImpact,
              separatorBuilder: (_) =>
                  const SizedBox(width: ResetCodeField.gap),
              mainAxisAlignment: MainAxisAlignment.center,
              pinAnimationType: PinAnimationType.scale,
              animationDuration: const Duration(milliseconds: 160),
              defaultPinTheme: status == ResetCodeStatus.error ? error : base,
              followingPinTheme: status == ResetCodeStatus.error ? error : base,
              focusedPinTheme: switch (status) {
                ResetCodeStatus.error => error,
                ResetCodeStatus.success => success,
                _ => themed(scheme.primary, borderWidth: 2),
              },
              submittedPinTheme: submitted,
              errorPinTheme: error,
              cursor: Container(
                width: 2,
                height: height * 0.42,
                decoration: BoxDecoration(
                  color: scheme.primary,
                  borderRadius: BorderRadius.circular(1),
                ),
              ),
              preFilledWidget: Container(
                width: width * 0.22,
                height: 2,
                decoration: BoxDecoration(
                  color: scheme.onSurface.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(1),
                ),
              ),
              // A server error is shown as a message by the page; only the
              // form's own checks (empty / short code) write under the boxes.
              errorBuilder: (errorText, _) =>
                  errorText == null || errorText.isEmpty
                  ? const SizedBox.shrink()
                  : Directionality(
                      textDirection: TextDirection.rtl,
                      child: Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          errorText,
                          textAlign: TextAlign.center,
                          style: GoogleFonts.cairo(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: scheme.error,
                          ),
                        ),
                      ),
                    ),
            );

            return Directionality(
              // Digits are typed and read left to right.
              textDirection: TextDirection.ltr,
              child: AnimatedBuilder(
                animation: _shake,
                builder: (context, child) => Transform.translate(
                  offset: Offset(_offset, 0),
                  child: child,
                ),
                child: pinput,
              ),
            );
          },
        ),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          child: status == ResetCodeStatus.success
              ? Padding(
                  key: const ValueKey('ok'),
                  padding: const EdgeInsets.only(top: 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.check_circle_rounded,
                        size: 18,
                        color: ResetCodeField.success,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'الرمز صحيح',
                        style: GoogleFonts.cairo(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: ResetCodeField.success,
                        ),
                      ),
                    ],
                  ),
                )
              : const SizedBox.shrink(key: ValueKey('none')),
        ),
      ],
    );
  }
}
