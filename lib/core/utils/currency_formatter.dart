/// Formats monetary values using the Indian numbering system (e.g. ₹1,42,500).
abstract final class CurrencyFormatter {
  static String inr(double amount, {int decimals = 0}) {
    final isNegative = amount < 0;
    final absVal = amount.abs();
    final fixed = absVal.toStringAsFixed(decimals);
    final parts = fixed.split('.');
    final intPart = _groupIndianDigits(parts[0]);
    final sign = isNegative ? '-' : '';
    if (decimals > 0 && parts.length > 1) {
      return '$sign₹$intPart.${parts[1]}';
    }
    return '$sign₹$intPart';
  }

  static String count(int value) {
    final isNegative = value < 0;
    final grouped = _groupIndianDigits(value.abs().toString());
    return isNegative ? '-$grouped' : grouped;
  }

  static String compactInr(double value) {
    if (value >= 100000) {
      final lakhs = value / 100000;
      return '₹${_trimTrailingZero(lakhs)}L';
    }
    if (value >= 1000) {
      final thousands = value / 1000;
      return '₹${_trimTrailingZero(thousands)}k';
    }
    return '₹${value.round()}';
  }

  static String _trimTrailingZero(double val) {
    final str = val.toStringAsFixed(1);
    return str.endsWith('.0') ? str.substring(0, str.length - 2) : str;
  }

  static String _groupIndianDigits(String digits) {
    if (digits.length <= 3) return digits;
    final lastThree = digits.substring(digits.length - 3);
    final remaining = digits.substring(0, digits.length - 3);
    final buffer = StringBuffer();
    for (var i = 0; i < remaining.length; i++) {
      final reverseIndex = remaining.length - i;
      buffer.write(remaining[i]);
      if (reverseIndex > 1 && reverseIndex % 2 == 1) {
        buffer.write(',');
      }
    }
    buffer.write(',');
    buffer.write(lastThree);
    return buffer.toString();
  }
}
