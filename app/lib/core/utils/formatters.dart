/// Pure formatting and warranty-date helpers (India calendar dates YYYY-MM-DD,
/// money in integer paise, phones masked for display).
class Formatters {
  const Formatters._();

  static const int _istOffsetMinutes = 330;
  static const List<String> _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  /// Formats `YYYY-MM-DD` as `01 Nov 2026`. Returns input unchanged if invalid.
  static String formatIndiaDate(String isoDate) {
    final parts = isoDate.split('-');
    if (parts.length != 3) return isoDate;
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (y == null || m == null || d == null || m < 1 || m > 12 || d < 1 || d > 31) {
      return isoDate;
    }
    return '${d.toString().padLeft(2, '0')} ${_months[m - 1]} $y';
  }

  /// Formats UTC DateTime as short India display timestamp `01 Nov, 14:30`.
  static String formatTimeIst(DateTime utc) {
    final ist = utc.toUtc().add(const Duration(minutes: _istOffsetMinutes));
    final hour = ist.hour.toString().padLeft(2, '0');
    final min = ist.minute.toString().padLeft(2, '0');
    return '${ist.day.toString().padLeft(2, '0')} ${_months[ist.month - 1]}, $hour:$min';
  }

  /// Formats integer paise as Indian Rupees (e.g. `149900` -> `₹1,499`).
  static String formatPaise(int paise) {
    final rupees = paise ~/ 100;
    final digits = rupees.toString();
    if (digits.length <= 3) return '₹$digits';
    final lastThree = digits.substring(digits.length - 3);
    final prefix = digits.substring(0, digits.length - 3);
    final formattedPrefix = prefix.replaceAllMapped(
      RegExp(r'(\d)(?=(\d{2})+$)'),
      (match) => '${match[1]},',
    );
    return '₹$formattedPrefix,$lastThree';
  }

  /// Masks E.164 phone numbers for UI display (`+91 ******0001`).
  static String maskPhone(String phone) {
    final clean = phone.replaceAll(RegExp(r'[^\d]'), '');
    if (clean.length < 4) return '+91 ******';
    return '+91 ******${clean.substring(clean.length - 4)}';
  }

  /// Whole calendar days from `now` (India date) to `isoDate`. Zero on the day.
  static int daysUntil(String isoDate, DateTime now) {
    final target = DateTime.tryParse('${isoDate}T00:00:00Z');
    if (target == null) return 0;
    final istNow = now.toUtc().add(const Duration(minutes: _istOffsetMinutes));
    final todayUtc = DateTime.utc(istNow.year, istNow.month, istNow.day);
    final targetUtc = DateTime.utc(target.year, target.month, target.day);
    return targetUtc.difference(todayUtc).inDays;
  }

  /// Adds months and clamps to the last day of shorter target months.
  static String addMonthsClamped(String isoDate, int months) {
    final parts = isoDate.split('-');
    if (parts.length != 3) return isoDate;
    final y = int.parse(parts[0]);
    final m = int.parse(parts[1]);
    final d = int.parse(parts[2]);
    final total = y * 12 + (m - 1) + months;
    final ny = total ~/ 12;
    final nm = (total % 12) + 1;
    final lastDay = DateTime.utc(ny, nm + 1, 0).day;
    final nd = d > lastDay ? lastDay : d;
    return '${ny.toString().padLeft(4, '0')}-${nm.toString().padLeft(2, '0')}-${nd.toString().padLeft(2, '0')}';
  }

  /// Current India calendar date as `YYYY-MM-DD`.
  static String toIndiaDate(DateTime now) {
    final ist = now.toUtc().add(const Duration(minutes: _istOffsetMinutes));
    return '${ist.year.toString().padLeft(4, '0')}-${ist.month.toString().padLeft(2, '0')}-${ist.day.toString().padLeft(2, '0')}';
  }

  /// Normalises a serial number by removing whitespace and upper-casing.
  static String normaliseSerial(String raw) {
    return raw.replaceAll(RegExp(r'[\u200B-\u200D\uFEFF\s]'), '').toUpperCase();
  }
}
