import 'package:flutter/material.dart';

abstract final class InputCheck {
  static final _letter = RegExp(r'\p{L}', unicode: true);
  static final _meaningful = RegExp(r'[\p{L}\p{N}]', unicode: true);
  static bool email(String? input) {
    final email = input?.trim() ?? '';
    return email.length <= 254 &&
        !email.contains('..') &&
        RegExp(
          r'^[^\s@.][^\s@]*?(?<!\.)@(?:[a-zA-Z0-9](?:[a-zA-Z0-9-]*[a-zA-Z0-9])?\.)+[A-Za-z]{2,}$',
        ).hasMatch(email);
  }

  static String? name(String? input, {bool optional = false}) {
    final s = input?.trim() ?? '';
    if (optional && s.isEmpty) return null;
    if (!_letter.hasMatch(s) || RegExp(r'[\d<>]').hasMatch(s))
      return 'Enter a name without digits or brackets.';
    return s.length > 100 ? 'Use up to 100 characters.' : null;
  }

  static String? text(String? input, {int max = 150, bool optional = false}) {
    final s = input?.trim() ?? '';
    if (s.isEmpty) return optional ? null : 'This field is required.';
    if (!_meaningful.hasMatch(s)) return 'Enter letters or numbers.';
    return s.length > max ? 'Use up to $max characters.' : null;
  }

  static String? address(String field, String? value) {
    final s = value?.trim() ?? '';
    if (field == 'zip')
      return RegExp(r'^\d{4}$').hasMatch(s) && s != '0000'
          ? null
          : 'Enter a valid 4-digit ZIP code.';
    if ((field == 'city' || field == 'province') && !_letter.hasMatch(s))
      return 'Enter a place name.';
    return text(s, optional: field == 'unit' || field == 'landmark');
  }

  static bool money(String? input, {bool allowZero = false}) {
    final s = input?.trim() ?? '';
    return RegExp(r'^(?:\d{1,9}(?:\.\d{1,2})?|\.\d{1,2})$').hasMatch(s) &&
        (allowZero || double.parse(s) > 0);
  }

  static String? price(String? s) => money(s) ? null : 'Use e.g. 25.50';
  static bool contact(String input) =>
      RegExp(r'^\+?\d{7,15}$')
          .hasMatch(input.replaceAll(RegExp(r'[\s()-]'), ''));
  static bool validate(FormState form) {
    final invalid = form.validateGranularly();
    if (invalid.isEmpty) return true;
    final field = invalid.first;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (field.mounted)
        Scrollable.ensureVisible(
          field.context,
          alignment: 0.25,
          duration: const Duration(milliseconds: 200),
        );
    });
    return false;
  }
}
