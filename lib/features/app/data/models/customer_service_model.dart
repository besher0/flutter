// To parse this JSON data, do
//
//     final customerServiceModel = customerServiceModelFromJson(jsonString);

import 'dart:convert';

List<CustomerServiceModel> customerServiceListFromJson(List<dynamic> data) =>
    List<CustomerServiceModel>.from(
      data.map((json) => CustomerServiceModel.fromJson(json)).toList(),
    );
CustomerServiceModel customerServiceModelFromJson(String str) =>
    CustomerServiceModel.fromJson(json.decode(str));

String customerServiceModelToJson(CustomerServiceModel data) =>
    json.encode(data.toJson());

class CustomerServiceModel {
  final String? technicalSupportPhone;
  final String? contactSupportPhone;
  final String? whatsappUrl;
  final String? telegramUrl;
  final String? facebookUrl;
  final String? instagramUrl;

  CustomerServiceModel({
    this.technicalSupportPhone,
    this.contactSupportPhone,
    this.whatsappUrl,
    this.telegramUrl,
    this.facebookUrl,
    this.instagramUrl,
  });

  /// A Telegram chat with the technical-support number (the one the admin
  /// sets): `t.me/+963…`. Null without a usable number.
  String? get technicalSupportTelegramUrl {
    final phone = telegramPhone(technicalSupportPhone);
    return phone == null ? null : 'https://t.me/$phone';
  }

  /// "0984412188" → "+963984412188" (Syrian numbers); a number already in
  /// international form keeps its country code. Null when it isn't a phone.
  static String? telegramPhone(String? raw) {
    if (raw == null) return null;
    // Arabic-Indic digits too («٠٩٨…»).
    final ascii = raw.replaceAllMapped(
      RegExp('[٠-٩]'),
      (m) => '${m.group(0)!.codeUnitAt(0) - 0x0660}',
    );
    final digits = ascii.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length < 9) return null;
    if (ascii.trim().startsWith('+')) return '+$digits';
    if (digits.startsWith('00')) return '+${digits.substring(2)}';
    if (digits.startsWith('963')) return '+$digits';
    if (digits.startsWith('0')) return '+963${digits.substring(1)}';
    return '+963$digits';
  }

  CustomerServiceModel copyWith({
    String? technicalSupportPhone,
    String? contactSupportPhone,
    String? whatsappUrl,
    String? telegramUrl,
    String? facebookUrl,
    String? instagramUrl,
  }) => CustomerServiceModel(
    technicalSupportPhone: technicalSupportPhone ?? this.technicalSupportPhone,
    contactSupportPhone: contactSupportPhone ?? this.contactSupportPhone,
    whatsappUrl: whatsappUrl ?? this.whatsappUrl,
    telegramUrl: telegramUrl ?? this.telegramUrl,
    facebookUrl: facebookUrl ?? this.facebookUrl,
    instagramUrl: instagramUrl ?? this.instagramUrl,
  );

  factory CustomerServiceModel.fromJson(Map<String, dynamic> json) =>
      CustomerServiceModel(
        technicalSupportPhone: json["technicalSupportPhone"],
        contactSupportPhone: json["contactSupportPhone"],
        whatsappUrl: json["whatsappUrl"],
        telegramUrl: json["telegramUrl"],
        facebookUrl: json["facebookUrl"],
        instagramUrl: json["instagramUrl"],
      );

  Map<String, dynamic> toJson() => {
    "technicalSupportPhone": technicalSupportPhone,
    "contactSupportPhone": contactSupportPhone,
    "whatsappUrl": whatsappUrl,
    "telegramUrl": telegramUrl,
    "facebookUrl": facebookUrl,
    "instagramUrl": instagramUrl,
  };
}
