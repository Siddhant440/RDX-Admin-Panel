import 'package:flutter/services.dart';

class MenuPriceInputFormatter extends TextInputFormatter {
  const MenuPriceInputFormatter();

  static final _validPrice = RegExp(r'^\d*\.?\d*$');

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    return _validPrice.hasMatch(newValue.text) ? newValue : oldValue;
  }
}
