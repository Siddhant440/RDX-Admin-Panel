import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_admin/models/managed_user_model.dart';

void main() {
  test('managed user reads the phone number field returned by Functions', () {
    final user = ManagedUserModel.fromMap({
      'uid': 'staff-1',
      'phone_number': '+919876543210',
      'role': 'staff',
    });

    expect(user.phoneNumber, '+919876543210');
    expect(user.email, isEmpty);
    expect(user.copyWith(phoneNumber: '+919999999999').phoneNumber,
        '+919999999999');
  });
}
