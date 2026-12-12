/// Form field validators for HarborFlow WMS
library;

class Validators {
  Validators._();

  static String? required(String? value, [String fieldName = 'This field']) {
    if (value == null || value.trim().isEmpty) {
      return '$fieldName is required';
    }
    return null;
  }

  static String? email(String? value) {
    if (value == null || value.trim().isEmpty) return 'Email is required';
    final re = RegExp(r'^[\w.+-]+@[\w-]+\.[a-zA-Z]{2,}$');
    if (!re.hasMatch(value.trim())) return 'Enter a valid email address';
    return null;
  }

  static String? password(String? value) {
    if (value == null || value.isEmpty) return 'Password is required';
    if (value.length < 6) return 'Password must be at least 6 characters';
    return null;
  }

  static String? phone(String? value) {
    if (value == null || value.trim().isEmpty) return null; // optional
    final re = RegExp(r'^\+?[\d\s\-()]{7,15}$');
    if (!re.hasMatch(value.trim())) return 'Enter a valid phone number';
    return null;
  }

  /// Supported country dial codes with India (+91) first as default.
  static const List<({String code, String label})> countryCodes = [
    (code: '+91', label: '+91 (IN)'),
    (code: '+1', label: '+1 (US/CA)'),
    (code: '+44', label: '+44 (UK)'),
    (code: '+61', label: '+61 (AU)'),
    (code: '+971', label: '+971 (UAE)'),
    (code: '+65', label: '+65 (SG)'),
  ];

  /// Formats a user-entered national phone number and dial code into E.164.
  /// Returns `null` if invalid.
  static String? normalizeE164Phone(String countryCode, String rawNumber) {
    final trimmed = rawNumber.trim();
    if (trimmed.isEmpty) return null;

    if (trimmed.startsWith('+')) {
      final digits = trimmed.substring(1).replaceAll(RegExp(r'\D'), '');
      if (digits.length < 7 || digits.length > 15) return null;
      return '+$digits';
    }

    var digits = trimmed.replaceAll(RegExp(r'\D'), '');
    if (digits.startsWith('0') && digits.length > 10) {
      digits = digits.substring(1);
    }

    if (countryCode == '+91' && digits.length != 10) {
      return null;
    }

    final ccDigits = countryCode.replaceAll(RegExp(r'\D'), '');
    final totalDigits = ccDigits.length + digits.length;
    if (digits.length < 6 || totalDigits < 7 || totalDigits > 15) {
      return null;
    }
    return '+$ccDigits$digits';
  }

  /// Validates a phone number for phone authentication given [countryCode].
  static String? phoneForCountry(String? value, String countryCode) {
    if (value == null || value.trim().isEmpty) {
      return 'Phone number is required';
    }
    final normalized = normalizeE164Phone(countryCode, value);
    if (normalized == null) {
      return countryCode == '+91'
          ? 'Enter a valid 10-digit mobile number'
          : 'Enter a valid phone number';
    }
    return null;
  }

  /// Validates a 6-digit SMS OTP code.
  static String? otpCode(String? value) {
    final digits = (value ?? '').trim();
    if (digits.isEmpty) return 'Verification code is required';
    if (!RegExp(r'^\d{6}$').hasMatch(digits)) {
      return 'Enter the 6-digit verification code';
    }
    return null;
  }

  static String? positiveNumber(String? value, [String fieldName = 'Value']) {
    if (value == null || value.trim().isEmpty) return '$fieldName is required';
    final num = double.tryParse(value.trim());
    if (num == null) return 'Enter a valid number';
    if (num < 0) return '$fieldName must be non-negative';
    return null;
  }

  static String? sku(String? value) {
    if (value == null || value.trim().isEmpty) return 'SKU is required';
    if (value.trim().length < 3) return 'SKU must be at least 3 characters';
    return null;
  }
}
