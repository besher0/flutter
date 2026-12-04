import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

/// Runs before every test file: loads the app's font (Cairo, bundled in
/// `assets/google_fonts/`) once, up front.
///
/// ⚠️ Without it the font loads in the middle of the first widget test that
/// shows text. Loading a font makes the framework schedule a relayout, and a
/// test that ends before that frame fails with «An animation is still
/// running even after the widget tree was disposed» (since Flutter 3.50).
/// Nothing is fetched from the network either way.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;
  await GoogleFonts.pendingFonts([
    for (final weight in const [
      FontWeight.w400,
      FontWeight.w500,
      FontWeight.w600,
      FontWeight.w700,
      FontWeight.w800,
    ])
      GoogleFonts.cairo(fontWeight: weight),
  ]);
  await testMain();
}
