import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Downloaded lecture files (and the student's notes on them) are kept
/// encrypted; a readable copy only ever exists in memory while it is open.
///
/// Format: `CSF1` + 12-byte nonce, then the file encrypted with ChaCha20
/// (a stream cipher: each downloaded chunk is encrypted at its position as it
/// arrives, so no plain copy touches the disk even mid-download, and a
/// download resumes where it stopped). The 32-byte key is random per device,
/// kept in the platform's secure storage (Keychain / Keystore / DPAPI).
/// No MAC on purpose: these files are protected from being read, not
/// signed, and decrypting stays fast (well under a second for a big PDF).
class SecureFileStore {
  SecureFileStore._();

  static final SecureFileStore instance = SecureFileStore._();

  static const List<int> _magic = [0x43, 0x53, 0x46, 0x31]; // CSF1
  static const int _nonceLength = 12;
  static const int headerLength = 4 + _nonceLength;
  static const String _keyName = 'coursaty_file_key_v1';

  static final Chacha20 _cipher = Chacha20(macAlgorithm: MacAlgorithm.empty);

  List<int>? _key;

  @visibleForTesting
  set keyForTesting(List<int> key) => _key = key;

  Future<List<int>> _deviceKey() async {
    final cached = _key;
    if (cached != null) return cached;
    const storage = FlutterSecureStorage();
    final stored = await storage.read(key: _keyName);
    if (stored != null && stored.isNotEmpty) {
      return _key = base64Decode(stored);
    }
    final random = Random.secure();
    final key = List<int>.generate(32, (_) => random.nextInt(256));
    await storage.write(key: _keyName, value: base64Encode(key));
    return _key = key;
  }

  /// Whether [path] is in this format (old downloads were plain PDFs).
  static Future<bool> isEncrypted(String path) async {
    final file = File(path);
    if (!await file.exists()) return false;
    final raf = await file.open();
    try {
      final head = await raf.read(4);
      return listEquals(head, _magic);
    } finally {
      await raf.close();
    }
  }

  /// A writer for [path]: a new file (header written) or, when it already
  /// holds a partial download, a resumed one. [writtenBytes] tells how many
  /// plain bytes it already holds (the Range to ask for).
  Future<EncryptedFileWriter> openWriter(String path) async {
    final key = await _deviceKey();
    final file = File(path);
    await file.parent.create(recursive: true);
    if (await file.exists() && await file.length() >= headerLength) {
      final raf = await file.open(mode: FileMode.append);
      final header = await File(path)
          .openRead(0, headerLength)
          .fold<List<int>>([], (all, chunk) => all..addAll(chunk));
      if (listEquals(header.sublist(0, 4), _magic)) {
        final nonce = header.sublist(4, headerLength);
        final written = await file.length() - headerLength;
        return EncryptedFileWriter._(raf, key, nonce, written);
      }
      await raf.close();
    }
    final random = Random.secure();
    final nonce = List<int>.generate(_nonceLength, (_) => random.nextInt(256));
    final raf = await file.open(mode: FileMode.write);
    await raf.writeFrom([..._magic, ...nonce]);
    return EncryptedFileWriter._(raf, key, nonce, 0);
  }

  /// The plain content of [path], decrypted in a background isolate (the
  /// screen stays fluid). Never written anywhere.
  Future<Uint8List> read(String path) async {
    final key = await _deviceKey();
    return compute(_decryptFile, _DecryptJob(path, key));
  }

  /// Encrypts [plain] into [path] (notes, and old plain downloads).
  Future<void> writeAll(String path, List<int> plain) async {
    final writer = await openWriter('$path.tmp');
    await writer.add(plain);
    await writer.close();
    await File('$path.tmp').rename(path);
  }

  /// Encrypts an old plain download into [encryptedPath] and deletes it.
  Future<void> encryptExisting(String plainPath, String encryptedPath) async {
    final plain = await File(plainPath).readAsBytes();
    await writeAll(encryptedPath, plain);
    await File(plainPath).delete();
  }
}

/// Appends a download's chunks, encrypted at their position.
class EncryptedFileWriter {
  EncryptedFileWriter._(this._raf, this._key, this._nonce, this.writtenBytes);

  final RandomAccessFile _raf;
  final List<int> _key;
  final List<int> _nonce;

  /// Plain bytes written so far (the next chunk's position).
  int writtenBytes;

  Future<void> add(List<int> chunk) async {
    final box = await SecureFileStore._cipher.encrypt(
      chunk,
      secretKey: SecretKey(_key),
      nonce: _nonce,
      keyStreamIndex: writtenBytes,
    );
    await _raf.writeFrom(box.cipherText);
    writtenBytes += chunk.length;
  }

  Future<void> close() => _raf.close();
}

class _DecryptJob {
  const _DecryptJob(this.path, this.key);
  final String path;
  final List<int> key;
}

Future<Uint8List> _decryptFile(_DecryptJob job) async {
  final bytes = await File(job.path).readAsBytes();
  if (bytes.length < SecureFileStore.headerLength ||
      !listEquals(bytes.sublist(0, 4), SecureFileStore._magic)) {
    throw const FormatException('not an encrypted Coursaty file');
  }
  final nonce = bytes.sublist(4, SecureFileStore.headerLength);
  final plain = await Chacha20(macAlgorithm: MacAlgorithm.empty).decrypt(
    SecretBox(
      Uint8List.sublistView(bytes, SecureFileStore.headerLength),
      nonce: nonce,
      mac: Mac.empty,
    ),
    secretKey: SecretKey(job.key),
  );
  return Uint8List.fromList(plain);
}
