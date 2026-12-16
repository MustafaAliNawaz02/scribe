import 'constants.dart';

/// Form validators (PLAN.md section 10). Each returns an error message, or
/// null when the value is valid.
class Validators {
  const Validators._();

  static final RegExp _email = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$');
  static final RegExp _nameChars = RegExp(r"^[\p{L} .'-]+$", unicode: true);
  static final RegExp _hasLetter = RegExp(r'\p{L}', unicode: true);
  static final RegExp _hasDigit = RegExp(r'\d');

  static String? email(String? v) {
    final value = v?.trim() ?? '';
    if (value.isEmpty) return 'Email is required';
    if (!_email.hasMatch(value)) return 'Enter a valid email address';
    return null;
  }

  /// Register-time password rule: 8-64 chars, at least one letter and digit.
  static String? password(String? v) {
    final value = v ?? '';
    if (value.isEmpty) return 'Password is required';
    if (value.length < AuthConstants.minPasswordLength ||
        value.length > AuthConstants.maxPasswordLength) {
      return 'Password must be ${AuthConstants.minPasswordLength}-${AuthConstants.maxPasswordLength} characters';
    }
    if (!_hasLetter.hasMatch(value) || !_hasDigit.hasMatch(value)) {
      return 'Password needs at least one letter and one digit';
    }
    return null;
  }

  /// Login only checks that something was typed.
  static String? passwordPresent(String? v) =>
      (v == null || v.isEmpty) ? 'Password is required' : null;

  static String? confirmPassword(String? v, String original) {
    if (v == null || v.isEmpty) return 'Please confirm your password';
    if (v != original) return 'Passwords do not match';
    return null;
  }

  static String? name(String? v) {
    final value = v?.trim() ?? '';
    if (value.isEmpty) return 'Name is required';
    if (value.length < AuthConstants.minNameLength ||
        value.length > AuthConstants.maxNameLength) {
      return 'Name must be ${AuthConstants.minNameLength}-${AuthConstants.maxNameLength} characters';
    }
    if (!_nameChars.hasMatch(value)) {
      return "Name can only contain letters, spaces and . ' -";
    }
    return null;
  }

  /// Strength for the register meter: 0 weak, 1 ok, 2 strong.
  static int passwordStrength(String v) {
    var score = 0;
    if (v.length >= 12) score++;
    if (RegExp(r'[A-Z]').hasMatch(v) && RegExp(r'[a-z]').hasMatch(v)) score++;
    if (RegExp(r'[^\p{L}\d]', unicode: true).hasMatch(v)) score++;
    if (v.length < AuthConstants.minPasswordLength) return 0;
    return score >= 2 ? 2 : (score == 1 ? 1 : 0);
  }

  static String? title(String? v) {
    final value = v?.trim() ?? '';
    if (value.isEmpty) return 'Title is required';
    if (value.length > 120) return 'Title must be at most 120 characters';
    return null;
  }

  static final RegExp _tag = RegExp(r'^[\p{L}\p{N} _-]{1,24}$', unicode: true);

  /// At most 10 tags, each 1-24 letters/digits/space/_/-, no duplicates.
  static String? tags(List<String> tags) {
    if (tags.length > 10) return 'At most 10 tags';
    for (final t in tags) {
      if (!_tag.hasMatch(t)) return 'Invalid tag "$t"';
    }
    if (tags.map((t) => t.toLowerCase()).toSet().length != tags.length) return 'Duplicate tags';
    return null;
  }

  static String? maxLength(String? v, int max, String field) =>
      (v?.length ?? 0) > max ? '$field must be at most $max characters' : null;

  static String? groqKey(String? v) {
    final value = v?.trim() ?? '';
    if (!value.startsWith('gsk_') || value.length < 20) {
      return 'Groq keys start with gsk_ and are at least 20 characters';
    }
    return null;
  }
}
