import 'dart:convert';

import 'package:coursaty_student_and_teacher/features/courses/presentation/screens/pdf_viewer_for_decrypted_files_page.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a decrypted download is a PDF only if it starts as one', () {
    expect(looksLikePdf(ascii.encode('%PDF-1.7\n...')), isTrue);
    // Readers accept a few bytes before the header.
    expect(
      looksLikePdf([0xEF, 0xBB, 0xBF, ...ascii.encode('%PDF-1.4')]),
      isTrue,
    );
    // Decrypted with another key: noise.
    expect(
      looksLikePdf(List<int>.generate(4096, (i) => (i * 37) % 251)),
      isFalse,
    );
    expect(looksLikePdf(const []), isFalse);
    expect(looksLikePdf(ascii.encode('%PD')), isFalse);
  });
}
