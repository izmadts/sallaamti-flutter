// Smart inputs (owner, 24 Dec 2026: "logo ko fields ke format ka idea nahi
// hota, hum khud hi har field ko apne system ke record data ke flow mein
// easier bana lein"). People type numbers, CNICs and names in every possible
// shape. These helpers accept what they type, shape it as they go, and hand
// the API one clean format, so a form never fails on format and no wrong
// shape reaches the database.
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Turns any way of writing a phone number into one stored format, the same
/// one the website uses (LoginLookup::normalizePhone on the server).
/// Pakistan: 03001234567, 3001234567, 923001234567, +92 300 1234567,
/// 0092-300-1234567 → 03001234567. Abroad (UK, US, Gulf): +44..., 0044...
/// → +44... . Returns null when it cannot be a real number.
String? normalizePhone(String? raw) {
  if (raw == null) return null;
  var s = raw.trim();
  if (s.isEmpty) return null;
  final hasPlus = s.startsWith('+');
  // Urdu/Arabic digits typed on an Urdu keyboard count too.
  s = toAsciiDigits(s).replaceAll(RegExp(r'[^0-9]'), '');
  if (s.isEmpty) return null;
  if (!hasPlus && s.startsWith('00')) {
    s = s.substring(2);
  } else if (!hasPlus) {
    if (s.length == 11 && s.startsWith('03')) s = '92${s.substring(1)}';
    if (s.length == 10 && s.startsWith('3')) s = '92$s';
    // Owner, 2 Jan 2027: without + or 00 only a Pakistani mobile is taken;
    // "716210680" (03 left out) was saved as the foreign +716210680.
    if (!s.startsWith('92')) return null;
  }
  if (s.startsWith('92')) {
    // Pakistani mobile: 92 + 3XX + 7 digits.
    return RegExp(r'^923\d{9}$').hasMatch(s) ? '0${s.substring(2)}' : null;
  }
  // Other countries: a country code (never 0) and 10 to 15 digits in all.
  return (s.length >= 10 && s.length <= 15 && !s.startsWith('0')) ? '+$s' : null;
}

/// ۰۱۲۳ / ٠١٢٣ → 0123.
String toAsciiDigits(String s) {
  const urdu = '۰۱۲۳۴۵۶۷۸۹';
  const arabic = '٠١٢٣٤٥٦٧٨٩';
  final b = StringBuffer();
  for (final ch in s.split('')) {
    final u = urdu.indexOf(ch);
    final a = arabic.indexOf(ch);
    b.write(u >= 0 ? '$u' : (a >= 0 ? '$a' : ch));
  }
  return b.toString();
}

/// Keeps only what a phone number can contain while typing (digits, one
/// leading +, spaces) and converts Urdu digits.
class PhoneInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    var t = toAsciiDigits(newValue.text);
    final plus = t.trimLeft().startsWith('+');
    t = t.replaceAll(RegExp(r'[^0-9]'), '');
    if (t.length > 15) t = t.substring(0, 15);
    final out = (plus ? '+' : '') + t;
    return TextEditingValue(text: out, selection: TextSelection.collapsed(offset: out.length));
  }
}

/// 13 CNIC digits shaped as 12345-1234567-1 while typing.
class CnicInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    var d = toAsciiDigits(newValue.text).replaceAll(RegExp(r'[^0-9]'), '');
    if (d.length > 13) d = d.substring(0, 13);
    final b = StringBuffer();
    for (var i = 0; i < d.length; i++) {
      if (i == 5 || i == 12) b.write('-');
      b.write(d[i]);
    }
    final out = b.toString();
    return TextEditingValue(text: out, selection: TextSelection.collapsed(offset: out.length));
  }
}

/// 12345-1234567-1, or null if the field is empty / not 13 digits.
String? normalizeCnic(String? raw) {
  final d = toAsciiDigits(raw ?? '').replaceAll(RegExp(r'[^0-9]'), '');
  if (d.length != 13) return null;
  return '${d.substring(0, 5)}-${d.substring(5, 12)}-${d.substring(12)}';
}

/// Names: letters (Urdu or English), spaces, dots and hyphens only; no digits
/// or emoji. Double spaces collapse.
final nameInputFormatters = <TextInputFormatter>[
  FilteringTextInputFormatter.deny(RegExp(r'[0-9۰-۹٠-٩@#$%^&*_=+<>{}\[\]|\\/~`"!?;:]')),
  FilteringTextInputFormatter.deny(RegExp(r'[\u{1F000}-\u{1FAFF}\u{2600}-\u{27BF}]', unicode: true)),
  FilteringTextInputFormatter.deny(RegExp(r'\s{2,}'), replacementString: ' '),
];

/// "  muhammad   ali " → "Muhammad Ali" (English words get a capital first
/// letter; Urdu is left as typed).
String cleanName(String raw) {
  final parts = raw.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
  return parts.map((p) {
    if (!RegExp(r'^[a-zA-Z]').hasMatch(p)) return p;
    return p[0].toUpperCase() + p.substring(1).toLowerCase();
  }).join(' ');
}

/// Whole numbers only, e.g. age or number of children, with a maximum.
List<TextInputFormatter> wholeNumberFormatters({int maxDigits = 2}) => [
      _AsciiDigitsFormatter(),
      FilteringTextInputFormatter.digitsOnly,
      LengthLimitingTextInputFormatter(maxDigits),
    ];

class _AsciiDigitsFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final t = toAsciiDigits(newValue.text);
    return t == newValue.text ? newValue : newValue.copyWith(text: t, selection: TextSelection.collapsed(offset: t.length));
  }
}

/// Date of birth with three scroll wheels (day, month, year) instead of a
/// calendar, so the age always comes out right. Only dates between
/// [maxAge] and [minAge] years ago can be picked.
Future<DateTime?> pickDateOfBirthWheel(
  BuildContext context, {
  DateTime? initial,
  int minAge = 18,
  int maxAge = 80,
  required String title,
  required String doneLabel,
}) async {
  final now = DateTime.now();
  final last = DateTime(now.year - minAge, now.month, now.day);
  final first = DateTime(now.year - maxAge, 1, 1);
  var value = initial ?? DateTime(now.year - 25, now.month, now.day);
  if (value.isAfter(last)) value = last;
  if (value.isBefore(first)) value = first;
  return showModalBottomSheet<DateTime>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          ),
          SizedBox(
            height: 220,
            child: CupertinoDatePicker(
              mode: CupertinoDatePickerMode.date,
              dateOrder: DatePickerDateOrder.dmy,
              initialDateTime: value,
              minimumDate: first,
              maximumDate: last,
              onDateTimeChanged: (d) => value = d,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton(onPressed: () => Navigator.of(ctx).pop(value), child: Text(doneLabel)),
            ),
          ),
        ],
      ),
    ),
  );
}

int ageFrom(DateTime dob) {
  final now = DateTime.now();
  var age = now.year - dob.year;
  if (now.month < dob.month || (now.month == dob.month && now.day < dob.day)) age--;
  return age;
}
