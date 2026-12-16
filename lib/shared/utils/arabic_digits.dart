const _arabicNumerals = <String>[
  '٠',
  '١',
  '٢',
  '٣',
  '٤',
  '٥',
  '٦',
  '٧',
  '٨',
  '٩',
];

String arabicDigits(int value) => value.toString().split('').map((character) {
  final digit = int.tryParse(character);
  return digit == null ? character : _arabicNumerals[digit];
}).join();
