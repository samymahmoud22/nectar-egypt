import 'package:intl/intl.dart';

class AppFormatters {
  AppFormatters._();

  static const String currencyCode = 'EGP';
  static const String currencyArabic = 'ج.م';

  static String formatPrice(double amount, {bool short = false}) {
    final formatted = NumberFormat('#,##0.00', 'en_US').format(amount);
    return short ? '$formatted EGP' : 'EGP $formatted';
  }

  static String formatDateTime(DateTime dateTime) {
    return DateFormat('dd MMM yyyy, hh:mm a').format(dateTime);
  }

  static String formatTime(DateTime dateTime) {
    return DateFormat('hh:mm a').format(dateTime);
  }

  static String normalizeEgyptPhone(String rawPhone, {String countryCode = '+20'}) {
    var cleaned = rawPhone.replaceAll(RegExp(r'[\s\-\(\)]'), '');
    if (cleaned.startsWith('+')) {
      return cleaned;
    }
    if (countryCode == '+20' && cleaned.startsWith('0')) {
      cleaned = cleaned.substring(1);
    }
    return '$countryCode$cleaned';
  }

  static bool isValidEgyptMobile(String rawPhone) {
    final normalized = normalizeEgyptPhone(rawPhone);
    return RegExp(r'^\+201[0125][0-9]{8}$').hasMatch(normalized);
  }
}
