import 'package:coursaty_student_and_teacher/core/utils/telegram_username.dart';
import 'package:coursaty_student_and_teacher/core/platform/app_platform.dart';
import 'package:coursaty_student_and_teacher/core/platform/app_layout.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:coursaty_student_and_teacher/app/widgets/title_app_bar.dart';
import 'package:coursaty_student_and_teacher/core/storage/prefs_repository.dart';
import 'package:coursaty_student_and_teacher/core/utils/extensions/build_context.dart';
import 'package:coursaty_student_and_teacher/features/auth/domain/use_case/edit_profile_usecase.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_svg/svg.dart';
import 'package:get_it/get_it.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../app/widgets/coursaty_button.dart';
import '../../../../app/widgets/coursaty_dropdown.dart';
import '../../../../app/widgets/coursaty_text_field.dart';
import '../../../../app/widgets/custom_choose_file_button.dart';
import '../../../../core/common/constant/design/app_assets.dart';
import '../../../../core/common/helper/show_message.dart';
import '../bloc/auth_bloc.dart';
import 'package:coursaty_student_and_teacher/core/utils/ascii_digits_formatter.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key, required this.isForTeacher});

  final bool isForTeacher;

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final TextEditingController nameController = TextEditingController();
  final TextEditingController lastNameController = TextEditingController();
  final TextEditingController universityNumber = TextEditingController();
  final TextEditingController phoneController = TextEditingController();
  final TextEditingController instagram = TextEditingController();
  final TextEditingController telegram = TextEditingController();
  final TextEditingController university = TextEditingController();
  final TextEditingController college = TextEditingController();
  final TextEditingController department = TextEditingController();
  final TextEditingController year = TextEditingController();
  final TextEditingController description = TextEditingController();

  final ValueNotifier<XFile?> chooseFile = ValueNotifier(null);

  /// Whether the save in progress changes the profile picture (its message).
  bool _savingImage = false;

  String? gender = 'MALE';
  final PrefsRepository prefsRepository = GetIt.I<PrefsRepository>();

  String? _validateRequired(String? value) {
    if ((value ?? '').trim().isEmpty) return 'هذا الحقل مطلوب';
    return null;
  }

  String? _validatePhone(String? value) {
    final phone = (value ?? '').trim();
    if (phone.isEmpty) return 'رقم الهاتف مطلوب';
    if (!RegExp(r'^\d+$').hasMatch(phone)) {
      return 'رقم الهاتف يجب أن يحتوي أرقام فقط';
    }
    if (phone.length != 10) return 'رقم الهاتف يجب أن يكون 10 أرقام';
    return null;
  }

  @override
  void initState() {
    super.initState();
    // Any run of spaces separates the words (a double space left the last
    // name empty); the last name is everything after the first word.
    final names = splitFullName(prefsRepository.name);
    if (names.first.isNotEmpty) {
      nameController.text = names.first;
      lastNameController.text = names.last;
      phoneController.text = prefsRepository.phone ?? '';
      universityNumber.text = prefsRepository.universityNumber ?? '';
      gender = prefsRepository.gender;
    }
    initializeTeacher();
  }

  final _formKey = GlobalKey<FormState>();

  /// First-year students may have only the subscription (اكتتاب) number.
  bool get _firstYear =>
      BlocProvider.of<AuthBloc>(
        context,
      ).state.profileModel?.student?.collegeYear?.academicYear?.yearNumber ==
      1;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: TitleAppBar(
        // Desktop: the name is already on the sidebar's account card.
        title: AppPlatform.isDesktop
            ? 'تعديل الملف الشخصي'
            : GetIt.I<PrefsRepository>().name ?? '',
        onBackTap: () {
          context.pop();
        },
      ),
      body: DesktopFormWidth(
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: BlocBuilder<AuthBloc, AuthState>(
                      builder: (context, state) {
                        return state.profileModel?.teacher?.image != null
                            ? ClipRRect(
                                borderRadius: BorderRadiusGeometry.circular(
                                  180,
                                ),
                                child: CachedNetworkImage(
                                  imageUrl: state.profileModel!.teacher!.image!,
                                  width: 150.r,
                                  height: 150.r,
                                  fit: BoxFit.cover,
                                  errorWidget: (_, __, ___) {
                                    return Icon(Icons.error);
                                  },
                                ),
                              )
                            : CircleAvatar(
                                radius: 26,
                                backgroundColor: Theme.of(
                                  context,
                                ).colorScheme.primary,
                                child: SvgPicture.asset(
                                  AppAssets.iconBoy,
                                  height: 26,
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.onPrimary,
                                ),
                              );
                      },
                    ),
                  ),
                  CoursatyTextField(
                    label: 'الاسم',
                    hint: 'الاسم',
                    controller: nameController,
                    textInputAction: TextInputAction.next,
                    validator: _validateRequired,
                  ),
                  const SizedBox(height: 16),
                  CoursatyTextField(
                    label: 'الكنية',
                    hint: 'الكنية',
                    controller: lastNameController,
                    textInputAction: TextInputAction.next,
                    validator: _validateRequired,
                  ),
                  const SizedBox(height: 16),
                  CoursatyTextField(
                    label: 'رقم الهاتف',
                    hint: 'رقم الهاتف',
                    readOnly: true,
                    controller: phoneController,
                    keyboardType: TextInputType.phone,
                    textInputAction: TextInputAction.next,
                    inputFormatters: [
                      AsciiDigitsFormatter(),
                      LengthLimitingTextInputFormatter(10),
                    ],
                    validator: _validatePhone,
                  ),
                  const SizedBox(height: 16),
                  CoursatyDropdown<String>(
                    label: 'الجنس',
                    hint: 'الجنس',
                    value: gender,
                    onChanged: (v) => setState(() => gender = v!),
                    validator: (v) =>
                        v == null || v.isEmpty ? 'هذا الحقل مطلوب' : null,
                    items: const [
                      DropdownMenuItem(value: 'MALE', child: Text('ذكر')),
                      DropdownMenuItem(value: 'FEMALE', child: Text('أنثى')),
                    ],
                  ),
                  const SizedBox(height: 16),
                  if (!widget.isForTeacher) ...{
                    // Editable: the server keeps it unique among the
                    // active students of the same university and college
                    // (a number in use comes back as an error message).
                    CoursatyTextField(
                      label: _firstYear
                          ? 'الرقم الجامعي أو رقم الاكتتاب'
                          : 'الرقم الجامعي',
                      hint: _firstYear
                          ? 'الرقم الجامعي أو رقم الاكتتاب'
                          : 'الرقم الجامعي',
                      controller: universityNumber,
                      keyboardType: TextInputType.number,
                      inputFormatters: [AsciiDigitsFormatter()],
                      textInputAction: TextInputAction.next,
                      validator: (text) {
                        final value = (text ?? '').trim();
                        if (value.isEmpty) {
                          return "الرقم الجامعي مطلوب";
                        }
                        if (int.tryParse(value) == null) {
                          return "الرقم الجامعي المدخل غير صالح";
                        }
                        return null;
                      },
                    ),
                    15.verticalSpace,
                  },
                  if (widget.isForTeacher) ...{
                    CustomChooseFileButton(
                      title: "تغيير صورة الملف الشخصي",
                      usedForImage: true,
                      usedForFile: false,
                      choosedFile: chooseFile,
                    ),
                    BlocConsumer<AuthBloc, AuthState>(
                      listener: (context, state) {},
                      buildWhen: (p, c) => p.profileStatus != c.profileStatus,
                      listenWhen: (p, c) => p.profileStatus != c.profileStatus,
                      builder: (context, state) {
                        // The fields stay while saving; the save button shows
                        // the progress.
                        return Column(
                          spacing: 10,
                          children: [
                            CoursatyTextField(
                              label: 'رابط صفحة الانستغرام (اختياري)',
                              hint: 'رابط صفحة الانستغرام (اختياري)',
                              controller: instagram,
                            ),
                            // Students see it on your courses' pages and
                            // can write to you on Telegram.
                            CoursatyTextField(
                              label: 'معرف التلغرام الشخصي (اختياري)',
                              hint: '@username',
                              controller: telegram,
                              keyboardType: TextInputType.url,
                              validator: TelegramUsername.validate,
                              // Reads «@username», not «username@».
                              textDirection: TextDirection.ltr,
                            ),
                            CoursatyTextField(
                              validator: _validateRequired,
                              label: 'وصف المدرس',
                              hint: 'وصفي الشخصي',
                              controller: description,
                            ),
                          ],
                        );
                      },
                    ),
                  },
                  BlocConsumer<AuthBloc, AuthState>(
                    listener: (context, state) {
                      if (state.updateProfileStatus.isSuccess) {
                        showMessage(
                          _savingImage
                              ? 'تم تحديث الصورة الشخصية بنجاح'
                              : 'تم حفظ التعديلات بنجاح',
                          hasError: false,
                        );
                        // The new picture now comes from the profile.
                        if (mounted) chooseFile.value = null;
                      }
                      // A failure is shown by the drawer's listener.
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (mounted) setState(() {});
                      });
                    },
                    listenWhen: (p, c) =>
                        p.updateProfileStatus != c.updateProfileStatus,
                    buildWhen: (p, c) =>
                        p.updateProfileStatus != c.updateProfileStatus,
                    builder: (context, state) {
                      return CoursatyPrimaryButton(
                        isLoading: state.updateProfileStatus.isLoading,
                        label: 'حفظ',
                        onPressed: () {
                          if (_formKey.currentState!.validate()) {
                            _savingImage = chooseFile.value != null;
                            BlocProvider.of<AuthBloc>(context).add(
                              UpdateProfileEvent(
                                image: chooseFile.value,
                                params: UpdateProfileParams(
                                  universityNumber:
                                      widget.isForTeacher ||
                                          universityNumber.text.trim().isEmpty
                                      ? null
                                      : universityNumber.text.trim(),
                                  name:
                                      "${nameController.text.trim()} ${lastNameController.text.trim()}"
                                          .trim(),
                                  phone: phoneController.text,
                                  gender: gender,
                                  instagramUrl: instagram.text.trim().isEmpty
                                      ? null
                                      : instagram.text,
                                  // '' clears it on the server.
                                  telegramUsername: widget.isForTeacher
                                      ? TelegramUsername.normalize(
                                          telegram.text,
                                        )
                                      : null,
                                  description: description.text.trim().isEmpty
                                      ? null
                                      : description.text,
                                ),
                              ),
                            );
                          }
                        },
                      );
                    },
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void initializeTeacher() {
    setState(() {
      final profile = GetIt.I<AuthBloc>().state.profileModel;
      instagram.text = profile?.teacher?.instagramUrl ?? '';
      final username = profile?.teacher?.telegramUsername;
      telegram.text = username == null || username.isEmpty ? '' : '@$username';
      description.text = profile?.teacher?.description ?? '';
    });
  }
}

/// "يمان  قرطل" → ("يمان", "قرطل"); a single word has an empty last name.
({String first, String last}) splitFullName(String? fullName) {
  final words = (fullName ?? '')
      .trim()
      .split(RegExp(r'\s+'))
      .where((word) => word.isNotEmpty)
      .toList();
  if (words.isEmpty) return (first: '', last: '');
  return (first: words.first, last: words.skip(1).join(' '));
}
