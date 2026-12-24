/// Form field validators shared by the auth and project forms.
class Validators {
  const Validators._();

  static final RegExp _emailPattern = RegExp(
    r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$',
  );

  static String? email(String? value) {
    final String email = (value ?? '').trim();
    if (email.isEmpty) return 'Email is required';
    if (!_emailPattern.hasMatch(email)) return 'Enter a valid email address';
    return null;
  }

  static String? password(String? value) {
    final String password = value ?? '';
    if (password.isEmpty) return 'Password is required';
    if (password.length < 6) return 'Use at least 6 characters';
    return null;
  }

  static String? requiredText(String? value, {String label = 'This field'}) {
    if ((value ?? '').trim().isEmpty) return '$label is required';
    return null;
  }

  static String? positiveNumber(String? value, {String label = 'Value'}) {
    if ((value ?? '').trim().isEmpty) return '$label is required';
    final double? parsed = double.tryParse(value!.trim().replaceAll(',', '.'));
    if (parsed == null) return '$label must be a number';
    if (parsed <= 0) return '$label must be greater than zero';
    return null;
  }
}
