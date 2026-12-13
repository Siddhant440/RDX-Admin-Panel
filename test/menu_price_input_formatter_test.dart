import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_admin/screens/menu/menu_price_input_formatter.dart';

void main() {
  const formatter = MenuPriceInputFormatter();

  TextEditingValue format(String oldText, String newText) {
    return formatter.formatEditUpdate(
      TextEditingValue(text: oldText),
      TextEditingValue(text: newText),
    );
  }

  test('allows digits and a single decimal point', () {
    expect(format('', '123').text, '123');
    expect(format('12', '12.5').text, '12.5');
    expect(format('', '.5').text, '.5');
  });

  test('rejects letters and additional decimal points', () {
    expect(format('12', '12a').text, '12');
    expect(format('12.5', '12.5.6').text, '12.5');
  });
}
