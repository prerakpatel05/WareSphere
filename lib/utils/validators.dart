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
