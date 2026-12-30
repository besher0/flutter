import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../app/widgets/coursaty_button.dart';
import '../../../../app/widgets/coursaty_text_field.dart';
import '../../../../app/widgets/skeleton/app_shimmer.dart';
import '../../../../app/widgets/title_app_bar.dart';
import '../../../../core/common/helper/helper_functions.dart';
import '../../../../core/common/helper/show_message.dart';
import '../../../../core/platform/app_layout.dart';
import '../../../../core/platform/app_platform.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/ascii_digits_formatter.dart';
import '../../../../services/haptics/app_haptics.dart';
import '../../../courses/presentation/widgets/course_telegram_buttons.dart';
import '../../data/sources/password_reset_remote.dart';
import '../widgets/reset_code_field.dart';

/// Forgotten password, through Coursaty's Telegram bot (free):
/// open the bot → «مشاركة رقمي» → type the 6-digit code here → new password.
/// Pops with the phone number once the password was changed.
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key, this.initialPhone, this.remote});

  final String? initialPhone;

  /// Tests pass a fake.
  final PasswordResetRemote? remote;

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen>
    with WidgetsBindingObserver {
  late final PasswordResetRemote _remote =
      widget.remote ?? PasswordResetRemote();
  final _codeForm = GlobalKey<FormState>();
  final _passwordForm = GlobalKey<FormState>();
  late final _phone = TextEditingController(text: widget.initialPhone ?? '');
  final _code = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();

  TelegramResetInfo? _info;
  bool _infoLoading = true;
  String? _resetToken;
  bool _busy = false;
  ResetCodeStatus _codeStatus = ResetCodeStatus.idle;

  /// Raised on each wrong code: the boxes shake every time.
  int _codeErrors = 0;

  /// The bot was opened from here: coming back may bring a copied code.
  bool _wentToBot = false;

  /// The last code taken from the clipboard by itself, so a wrong one is not
  /// sent again each time the app comes back.
  String? _autoFilledCode;

  /// Android and Windows read the clipboard without asking. The iPhone shows
  /// a permission prompt on every read, so there only the button reads it.
  static bool get _readsClipboardOnReturn =>
      AppPlatform.isAndroid || AppPlatform.isWindows;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadInfo();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        _wentToBot &&
        _readsClipboardOnReturn) {
      _fillFromClipboard(auto: true);
    }
  }

  /// Puts a copied code in the boxes; a full code is then checked at once
  /// (the boxes' `onCompleted`). [auto]: on coming back to the app, silent
  /// when there is nothing to take.
  Future<void> _fillFromClipboard({bool auto = false}) async {
    if (_busy || _resetToken != null) return;
    String? code;
    try {
      code = resetCodeIn((await Clipboard.getData(Clipboard.kTextPlain))?.text);
      // Android may answer before the window has focus again.
      if (code == null && auto) {
        await Future<void>.delayed(const Duration(milliseconds: 400));
        code = resetCodeIn(
          (await Clipboard.getData(Clipboard.kTextPlain))?.text,
        );
      }
    } catch (_) {
      code = null;
    }
    if (!mounted || _busy || _resetToken != null) return;
    if (code == null) {
      if (!auto)
        showMessage('لا يوجد رمز منسوخ. انسخه من البوت بزر «نسخ الرمز».');
      return;
    }
    if (auto && (code == _autoFilledCode || code == _code.text)) return;
    if (auto) _autoFilledCode = code;
    _code.text = code;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _phone.dispose();
    _code.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _loadInfo() async {
    setState(() => _infoLoading = true);
    final result = await _remote.telegramInfo();
    if (!mounted) return;
    setState(() {
      _infoLoading = false;
      _info = result.fold((_) => null, (info) => info);
    });
  }

  Future<void> _openBot() async {
    final url = _info?.botUrl;
    if (url == null) return;
    try {
      final opened = await HelperFunctions.urlLauncher(url);
      if (opened) _wentToBot = true;
      if (!opened) showMessage('تعذر فتح تلغرام. حاول مجدداً.');
    } catch (_) {
      showMessage('تعذر فتح تلغرام. حاول مجدداً.');
    }
  }

  Future<void> _verify() async {
    if (_busy || !(_codeForm.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _codeStatus = ResetCodeStatus.checking;
    });
    final result = await _remote.verifyCode(
      phone: _phone.text.trim(),
      code: _code.text.trim(),
    );
    if (!mounted) return;
    final token = result.fold((_) => null, (token) => token);
    if (token == null) {
      AppHaptics.error();
      setState(() {
        _busy = false;
        _codeStatus = ResetCodeStatus.error;
        _codeErrors++;
      });
      result.fold(
        (failure) => showMessage(_messageOf(failure.message)),
        (_) {},
      );
      return;
    }
    AppHaptics.success();
    setState(() => _codeStatus = ResetCodeStatus.success);
    // Lets the green boxes be seen before the password step.
    await Future<void>.delayed(const Duration(milliseconds: 700));
    if (!mounted) return;
    setState(() {
      _busy = false;
      _resetToken = token;
    });
  }

  /// Typing again after a wrong code clears the red.
  void _onCodeChanged(String _) {
    if (_codeStatus == ResetCodeStatus.error) {
      setState(() => _codeStatus = ResetCodeStatus.idle);
    }
  }

  Future<void> _save() async {
    final token = _resetToken;
    if (_busy || token == null) return;
    if (!(_passwordForm.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    final result = await _remote.complete(
      resetToken: token,
      newPassword: _password.text,
    );
    if (!mounted) return;
    setState(() => _busy = false);
    result.fold(
      (failure) {
        AppHaptics.error();
        showMessage(_messageOf(failure.message));
        // The token ran out: start again with a new code.
        if (failure.message.contains('انتهت مهلة')) {
          setState(() {
            _resetToken = null;
            _codeStatus = ResetCodeStatus.idle;
            _code.clear();
          });
        }
      },
      (message) {
        AppHaptics.success();
        showMessage(message);
        Navigator.of(context).pop(_phone.text.trim());
      },
    );
  }

  /// Validation errors arrive as a list («[…]»).
  static String _messageOf(String message) {
    final trimmed = message.trim();
    if (trimmed.startsWith('[') && trimmed.endsWith(']')) {
      return trimmed.substring(1, trimmed.length - 1).split(',').first.trim();
    }
    return trimmed.isEmpty ? 'حدث خطأ، حاول مجدداً.' : trimmed;
  }

  String? _validatePhone(String? value) {
    final phone = (value ?? '').trim();
    if (phone.isEmpty) return 'رقم الهاتف مطلوب';
    if (!RegExp(r'^09\d{8}$').hasMatch(phone)) {
      return 'اكتب رقم هاتفك المسجّل (10 أرقام تبدأ بـ 09)';
    }
    return null;
  }

  String? _validateCode(String? value) {
    final code = (value ?? '').trim();
    if (code.isEmpty) return 'اكتب الرمز الذي وصلك من البوت';
    if (!RegExp(r'^\d{6}$').hasMatch(code)) return 'الرمز يتكون من 6 أرقام';
    return null;
  }

  String? _validatePassword(String? value) {
    final password = value ?? '';
    if (password.trim().isEmpty) return 'كلمة المرور مطلوبة';
    if (password.length < 8) return 'كلمة المرور يجب أن تكون 8 أحرف على الأقل';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final verified = _resetToken != null;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: Theme.of(context).colorScheme.surface,
        appBar: TitleAppBar(
          title: 'نسيت كلمة المرور',
          onBackTap: () => Navigator.of(context).maybePop(),
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: AppLayout.isLargeScreen ? 520 : double.infinity,
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _Header(verified: verified),
                    const SizedBox(height: 22),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 250),
                      child: verified ? _passwordStep() : _codeStep(),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _codeStep() {
    return Form(
      key: _codeForm,
      child: Column(
        key: const ValueKey('code-step'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const ResetStepsCard(),
          const SizedBox(height: 16),
          _botButton(),
          const SizedBox(height: 10),
          const _Note(
            text:
                'يجب أن يكون حساب تلغرام على نفس رقم الهاتف المسجّل في كورساتي.',
          ),
          const SizedBox(height: 22),
          CoursatyTextField(
            label: 'رقم الهاتف',
            hint: '09xxxxxxxx',
            controller: _phone,
            keyboardType: TextInputType.phone,
            textInputAction: TextInputAction.next,
            inputFormatters: [
              AsciiDigitsFormatter(),
              LengthLimitingTextInputFormatter(10),
            ],
            validator: _validatePhone,
          ),
          const SizedBox(height: 16),
          ResetCodeField(
            controller: _code,
            // The sixth digit (or a pasted code) sends it at once.
            onCompleted: (_) => _verify(),
            onChanged: _onCodeChanged,
            status: _codeStatus,
            errorCount: _codeErrors,
            validator: _validateCode,
          ),
          const SizedBox(height: 6),
          Center(
            child: TextButton.icon(
              onPressed: _busy ? null : () => _fillFromClipboard(),
              icon: const Icon(Icons.content_paste_rounded, size: 18),
              label: Text(
                'لصق الرمز',
                style: GoogleFonts.cairo(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          CoursatyPrimaryButton(
            label: 'تحقق من الرمز',
            isLoading: _busy,
            onPressed: _verify,
          ),
        ],
      ),
    );
  }

  Widget _botButton() {
    if (_infoLoading) {
      return AppShimmer(
        child: SkeletonBox(
          height: TelegramActionButton.height,
          borderRadius: BorderRadius.circular(16),
        ),
      );
    }
    final info = _info;
    if (info == null || !info.usable) {
      return _Unavailable(failed: info == null, onRetry: _loadInfo);
    }
    return TelegramActionButton(
      title: 'فتح بوت كورساتي',
      subtitle: '@${info.botUsername}',
      subtitleIsLtr: true,
      semanticLabel: 'فتح بوت كورساتي على تلغرام',
      onTap: _openBot,
    );
  }

  Widget _passwordStep() {
    return Form(
      key: _passwordForm,
      child: Column(
        key: const ValueKey('password-step'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CoursatyTextField(
            label: 'كلمة المرور الجديدة',
            hint: '*********',
            controller: _password,
            withObscureText: true,
            textInputAction: TextInputAction.next,
            validator: _validatePassword,
          ),
          const SizedBox(height: 16),
          CoursatyTextField(
            label: 'تأكيد كلمة المرور الجديدة',
            hint: '*********',
            controller: _confirm,
            withObscureText: true,
            textInputAction: TextInputAction.done,
            onFieldSubmitted: (_) => _save(),
            validator: (value) {
              final error = _validatePassword(value);
              if (error != null) return error;
              if (value != _password.text) return 'كلمتا المرور غير متطابقتين';
              return null;
            },
          ),
          const SizedBox(height: 10),
          const _Note(
            text:
                'بعد الحفظ يُسجَّل الخروج من الأجهزة الأخرى، وتدخل بكلمة المرور الجديدة.',
          ),
          const SizedBox(height: 24),
          CoursatyPrimaryButton(
            label: 'حفظ كلمة المرور',
            isLoading: _busy,
            onPressed: _save,
          ),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.verified});

  final bool verified;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        Container(
          width: 76,
          height: 76,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              begin: AlignmentDirectional.topStart,
              end: AlignmentDirectional.bottomEnd,
              colors: verified
                  ? const [Color(0xFF4CC13A), AppColors.success]
                  : [
                      Color.lerp(scheme.primary, Colors.white, 0.14)!,
                      scheme.primary,
                    ],
            ),
            boxShadow: [
              BoxShadow(
                color: (verified ? AppColors.success : scheme.primary)
                    .withValues(alpha: 0.3),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          alignment: Alignment.center,
          child: verified
              ? const Icon(
                  Icons.lock_reset_rounded,
                  color: Colors.white,
                  size: 38,
                )
              : TelegramMark(
                  size: 44,
                  circle: scheme.onPrimary,
                  plane: scheme.primary,
                ),
        ),
        const SizedBox(height: 14),
        Text(
          verified ? 'اكتب كلمة مرور جديدة' : 'إعادة تعيين كلمة المرور',
          textAlign: TextAlign.center,
          style: GoogleFonts.cairo(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: scheme.onSurface,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          verified
              ? 'تم التحقق من رقمك بنجاح'
              : 'مجاناً عبر تلغرام، خلال دقيقة واحدة',
          textAlign: TextAlign.center,
          style: GoogleFonts.cairo(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
            color: verified
                ? AppColors.success
                : scheme.onSurface.withValues(alpha: 0.65),
          ),
        ),
      ],
    );
  }
}

/// The three steps, numbered.
class ResetStepsCard extends StatelessWidget {
  const ResetStepsCard({super.key});

  static const steps = [
    'افتح بوت كورساتي على تلغرام',
    'اضغط زر «مشاركة رقمي» في البوت',
    'انسخ الرمز بزر «نسخ الرمز» وارجع إلى هنا',
  ];

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: scheme.primary.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: scheme.primary.withValues(alpha: 0.14)),
      ),
      child: Column(
        children: [
          for (var i = 0; i < steps.length; i++)
            Padding(
              padding: EdgeInsets.only(top: i == 0 ? 0 : 10),
              child: Row(
                children: [
                  Container(
                    width: 26,
                    height: 26,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: scheme.primary,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      '${i + 1}',
                      style: GoogleFonts.cairo(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: scheme.onPrimary,
                        height: 1.2,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      steps[i],
                      style: GoogleFonts.cairo(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: scheme.onSurface,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _Note extends StatelessWidget {
  const _Note({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(
      context,
    ).colorScheme.onSurface.withValues(alpha: 0.6);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 3),
          child: Icon(Icons.info_outline_rounded, size: 16, color: color),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            style: GoogleFonts.cairo(fontSize: 12.5, color: color, height: 1.5),
          ),
        ),
      ],
    );
  }
}

class _Unavailable extends StatelessWidget {
  const _Unavailable({required this.failed, required this.onRetry});

  /// true: the server could not be reached; false: the bot is off.
  final bool failed;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
      decoration: BoxDecoration(
        color: scheme.error.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: scheme.error.withValues(alpha: 0.2)),
      ),
      child: Column(
        children: [
          Text(
            failed
                ? 'تعذر الاتصال بالخادم. تحقق من الإنترنت وحاول مجدداً.'
                : 'إعادة التعيين عبر تلغرام غير متاحة حالياً. تواصل مع الدعم.',
            textAlign: TextAlign.center,
            style: GoogleFonts.cairo(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: scheme.onSurface,
            ),
          ),
          TextButton(
            onPressed: onRetry,
            child: Text(
              'إعادة المحاولة',
              style: GoogleFonts.cairo(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}
