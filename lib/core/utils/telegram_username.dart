/// A Telegram username as a teacher types it: «name», «@name», «t.me/name»
/// or «https://t.me/name». Same rules as the backend
/// (`src/modules/users/telegram-username.ts`).
abstract final class TelegramUsername {
  static final _link = RegExp(
    r'^(https?://)?(www\.)?(t\.me|telegram\.me|telegram\.dog)/',
    caseSensitive: false,
  );
  static final _valid = RegExp(r'^[A-Za-z][A-Za-z0-9_]{4,31}$');

  /// The bare username («name»), '' for empty text, or null when Telegram
  /// would not accept it.
  static String? normalize(String raw) {
    var value = raw.trim();
    if (value.isEmpty) return '';
    value = value
        .replaceFirst(_link, '')
        .replaceFirst(RegExp('^@'), '')
        .replaceFirst(RegExp(r'[/?#].*$'), '');
    return _valid.hasMatch(value) ? value : null;
  }

  /// For a form field: null when empty (optional) or valid.
  static String? validate(String? raw) => normalize(raw ?? '') == null
      ? 'معرف غير صالح: من 5 إلى 32 حرفاً إنكليزياً أو رقماً أو _ ويبدأ بحرف'
      : null;

  /// The chat link for [username] (without «@»).
  static String chatUrl(String username) => 'https://t.me/$username';
}
