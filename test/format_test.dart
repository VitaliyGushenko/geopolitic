import 'package:flutter_test/flutter_test.dart';
import 'package:geopolitica/features/common/format.dart';

void main() {
  test('малые суммы показываются в миллионах и тысячах', () {
    expect(formatMoney(0), '0');
    expect(formatMoney(0.02), '20 млн');
    expect(formatMoney(0.0004), '400 тыс.');
    expect(formatMoney(0.00000001), '0');
    expect(formatMoney(1.5), '1,5 млрд');
    expect(formatMoney(2), '2 млрд');
    expect(formatMoney(-0.02), '-20 млн');
  });
}
