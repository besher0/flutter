import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../core/theme/app_colors.dart';

/// "Version 2.2.5" — the installed app's own version (the student drawer, the
/// teacher's «ملفي» page and the desktop sidebar). Read from the platform
/// (pubspec `version`), so it never goes stale after a release.
class AppVersionText extends StatelessWidget {
  const AppVersionText({super.key, this.textAlign});

  final TextAlign? textAlign;

  static Future<String>? _version;

  /// Read once per run.
  static Future<String> load() => _version ??= PackageInfo.fromPlatform()
      .then((info) => info.version)
      .catchError((Object _) => '');

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String>(
      future: load(),
      builder: (context, snapshot) {
        final version = snapshot.data ?? '';
        return Text(
          // Keeps its height while loading (no jump).
          version.isEmpty ? ' ' : 'Version $version',
          textAlign: textAlign,
          textDirection: TextDirection.ltr,
          style: GoogleFonts.cairo(
            fontSize: 14,
            fontWeight: FontWeight.w400,
            color: AppColors.greyDark,
            height: 1.4,
          ),
        );
      },
    );
  }
}
