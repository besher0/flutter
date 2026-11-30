import 'dart:io';
import 'dart:math';

import 'package:coursaty_student_and_teacher/features/my_downloads/data/services/secure_file_store.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory dir;
  final store = SecureFileStore.instance;
  final pdf = List<int>.generate(300 * 1024 + 17, (i) => Random(i).nextInt(256))
    ..setRange(0, 5, '%PDF-'.codeUnits);

  setUp(() {
    dir = Directory.systemTemp.createTempSync('secure_store_');
    store.keyForTesting = List<int>.generate(32, (i) => i * 7 % 256);
  });
  tearDown(() => dir.deleteSync(recursive: true));

  String path(String name) => '${dir.path}${Platform.pathSeparator}$name';

  test('a file comes back exactly, and nothing readable is on disk', () async {
    final target = path('a.cfile');
    await store.writeAll(target, pdf);

    final onDisk = File(target).readAsBytesSync();
    expect(String.fromCharCodes(onDisk.sublist(0, 4)), 'CSF1');
    expect(String.fromCharCodes(onDisk.sublist(16, 21)), isNot('%PDF-'));
    expect(await SecureFileStore.isEncrypted(target), isTrue);
    expect(await store.read(target), pdf);
  });

  test('a download written in chunks and resumed reads back the same', () async {
    final target = path('b.part');
    var writer = await store.openWriter(target);
    await writer.add(pdf.sublist(0, 1000));
    await writer.add(pdf.sublist(1000, 70000));
    await writer.close();

    // The app closes; the download resumes where it stopped.
    writer = await store.openWriter(target);
    expect(writer.writtenBytes, 70000);
    await writer.add(pdf.sublist(70000, 200000));
    await writer.add(pdf.sublist(200000));
    await writer.close();

    expect(await store.read(target), pdf);
  });

  test('old plain downloads are recognised and encrypted in place', () async {
    final plain = path('old.pdf');
    File(plain).writeAsBytesSync(pdf);
    expect(await SecureFileStore.isEncrypted(plain), isFalse);

    final target = path('old.cfile');
    await store.encryptExisting(plain, target);

    expect(File(plain).existsSync(), isFalse);
    expect(await store.read(target), pdf);
  });

  test('another device key cannot read it', () async {
    final target = path('c.cfile');
    await store.writeAll(target, pdf);
    store.keyForTesting = List<int>.filled(32, 9);
    expect(await store.read(target), isNot(pdf));
  });
}
