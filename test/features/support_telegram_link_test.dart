import 'package:coursaty_student_and_teacher/features/app/data/models/customer_service_model.dart';
import 'package:flutter_test/flutter_test.dart';

/// The payment page's Telegram help button opens a chat with the
/// technical-support number set in the admin.
void main() {
  test('a Syrian number becomes a t.me chat link', () {
    expect(
      CustomerServiceModel(
        technicalSupportPhone: '0984412188',
      ).technicalSupportTelegramUrl,
      'https://t.me/+963984412188',
    );
  });

  test('international and spaced forms keep the right country code', () {
    expect(
      CustomerServiceModel.telegramPhone('+963 984 412 188'),
      '+963984412188',
    );
    expect(
      CustomerServiceModel.telegramPhone('00963984412188'),
      '+963984412188',
    );
    expect(CustomerServiceModel.telegramPhone('963984412188'), '+963984412188');
    expect(CustomerServiceModel.telegramPhone('٠٩٨٤٤١٢١٨٨'), '+963984412188');
  });

  test('no number, no link (the button falls back to the channel)', () {
    expect(CustomerServiceModel().technicalSupportTelegramUrl, isNull);
    expect(CustomerServiceModel.telegramPhone(''), isNull);
    expect(CustomerServiceModel.telegramPhone('null'), isNull);
  });
}
