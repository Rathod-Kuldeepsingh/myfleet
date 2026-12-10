import 'package:intl/intl.dart';

class Formatters {
  Formatters._();

  static final NumberFormat _currency = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 2,
  );

  static final NumberFormat _compactCurrency = NumberFormat.compactCurrency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 1,
  );

  static final DateFormat _dateFormat = DateFormat('dd MMM yyyy');
  static final DateFormat _slashDateFormat = DateFormat('dd/MM/yyyy');
  static final DateFormat _time12Format = DateFormat('h:mm a');
  static final DateFormat _dateTimeFormat = DateFormat('dd MMM yyyy, hh:mm a');
  static final DateFormat _monthKeyFormat = DateFormat('yyyy-MM');
  static final DateFormat _monthLabelFormat = DateFormat('MMM yyyy');

  static String currency(num amount) => _currency.format(amount);
  static String compactCurrency(num amount) => _compactCurrency.format(amount);
  static String date(DateTime dt) => _dateFormat.format(dt);
  static String slashDate(DateTime dt) => _slashDateFormat.format(dt);
  static String time12(DateTime dt) => _time12Format.format(dt);
  static String dateTime(DateTime dt) => _dateTimeFormat.format(dt);
  static String monthKey(DateTime dt) => _monthKeyFormat.format(dt);
  static String monthLabel(DateTime dt) => _monthLabelFormat.format(dt);

  static String durationHrMin(DateTime start, DateTime end) {
    final mins = end.difference(start).inMinutes;
    if (mins <= 0) return '0 Hr 0 Min';
    final hrs = mins ~/ 60;
    final rem = mins % 60;
    return '$hrs Hr $rem Min';
  }

  static int totalTripDays(DateTime start, DateTime end) {
    final startDay = DateTime(start.year, start.month, start.day);
    final endDay = DateTime(end.year, end.month, end.day);
    final diff = endDay.difference(startDay).inDays;
    return diff >= 0 ? diff + 1 : 1;
  }

  static String bytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    final kb = bytes / 1024;
    if (kb < 1024) return '${kb.toStringAsFixed(1)} KB';
    final mb = kb / 1024;
    if (mb < 1024) return '${mb.toStringAsFixed(2)} MB';
    final gb = mb / 1024;
    return '${gb.toStringAsFixed(2)} GB';
  }

  static String amountInWords(num amount) {
    final rounded = amount.round();
    if (rounded <= 0) return 'Zero Rupees Only';
    return '${_convertIndianNumber(rounded)} Rupees Only';
  }

  static String _convertIndianNumber(int n) {
    const ones = [
      '',
      'One',
      'Two',
      'Three',
      'Four',
      'Five',
      'Six',
      'Seven',
      'Eight',
      'Nine',
      'Ten',
      'Eleven',
      'Twelve',
      'Thirteen',
      'Fourteen',
      'Fifteen',
      'Sixteen',
      'Seventeen',
      'Eighteen',
      'Nineteen',
    ];
    const tens = [
      '',
      '',
      'Twenty',
      'Thirty',
      'Forty',
      'Fifty',
      'Sixty',
      'Seventy',
      'Eighty',
      'Ninety',
    ];

    String twoDigits(int num) {
      if (num < 20) return ones[num];
      final t = tens[num ~/ 10];
      final o = ones[num % 10];
      return o.isEmpty ? t : '$t $o';
    }

    String threeDigits(int num) {
      if (num < 100) return twoDigits(num);
      final h = '${ones[num ~/ 100]} Hundred';
      final rem = num % 100;
      return rem == 0 ? h : '$h ${twoDigits(rem)}';
    }

    final parts = <String>[];
    var rem = n;

    if (rem >= 10000000) {
      parts.add('${_convertIndianNumber(rem ~/ 10000000)} Crore');
      rem %= 10000000;
    }
    if (rem >= 100000) {
      parts.add('${twoDigits(rem ~/ 100000)} Lakh');
      rem %= 100000;
    }
    if (rem >= 1000) {
      parts.add('${twoDigits(rem ~/ 1000)} Thousand');
      rem %= 1000;
    }
    if (rem > 0) {
      parts.add(threeDigits(rem));
    }
    return parts.join(' ').trim();
  }
}
