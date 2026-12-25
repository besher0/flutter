import 'package:coursaty_student_and_teacher/core/utils/telegram_username.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('accepts a name, @name and t.me links, keeps the bare name', () {
    expect(TelegramUsername.normalize('ahmad_teacher'), 'ahmad_teacher');
    expect(TelegramUsername.normalize(' @Ahmad_1 '), 'Ahmad_1');
    expect(TelegramUsername.normalize('t.me/ahmad_teacher'), 'ahmad_teacher');
    expect(
      TelegramUsername.normalize('https://telegram.me/ahmad_teacher/'),
      'ahmad_teacher',
    );
  });

  test('empty text clears it, and is valid (the field is optional)', () {
    expect(TelegramUsername.normalize('  '), '');
    expect(TelegramUsername.validate(''), isNull);
    expect(TelegramUsername.validate(null), isNull);
  });

  test('refuses what Telegram would not accept', () {
    for (final bad in ['abc', '1ahmad', 'ahmad teacher', 'أحمد_الأستاذ', '+963999']) {
      expect(TelegramUsername.normalize(bad), isNull, reason: bad);
      expect(TelegramUsername.validate(bad), isNotNull, reason: bad);
    }
  });

  test('chat link', () {
    expect(TelegramUsername.chatUrl('ahmad_teacher'), 'https://t.me/ahmad_teacher');
  });
}
