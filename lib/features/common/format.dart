/// Форматирование денег в миллиардах с автоматическим переходом в миллионы
/// и тысячи, чтобы малые суммы не превращались в «0,0 млрд».
String formatMoney(double billions) {
  final abs = billions.abs();
  if (abs < 0.0000001) return '0';
  if (abs < 0.001) return '${_formatNumber(billions * 1000000, 0)} тыс.';
  if (abs < 1) {
    final millions = billions * 1000;
    return '${_formatNumber(millions, millions.abs() < 10 ? 1 : 0)} млн';
  }
  return '${_formatNumber(billions, 1)} млрд';
}

String formatNumber(double value, {int digits = 1}) =>
    _formatNumber(value, digits);

String _formatNumber(double value, int digits) {
  final text = value.toStringAsFixed(digits);
  final negative = text.startsWith('-');
  final parts = (negative ? text.substring(1) : text).split('.');
  final integer = parts[0].replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => ' ',
  );
  final fraction = parts.length > 1
      ? parts[1].replaceFirst(RegExp(r'0+$'), '')
      : '';
  final result = fraction.isEmpty ? integer : '$integer,$fraction';
  return negative ? '-$result' : result;
}
