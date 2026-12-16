class UserProfileModel {
  final String uid;
  final String fullName;
  final String email;
  final String phone;
  final String themeMode;

  const UserProfileModel({
    this.uid = '',
    required this.fullName,
    required this.email,
    required this.phone,
    this.themeMode = '',
  });

  UserProfileModel copyWith({
    String? uid,
    String? fullName,
    String? email,
    String? phone,
    String? themeMode,
  }) {
    return UserProfileModel(
      uid: uid ?? this.uid,
      fullName: fullName ?? this.fullName,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      themeMode: themeMode ?? this.themeMode,
    );
  }

  factory UserProfileModel.fromMap(Map<String, dynamic> map, String uid) {
    return UserProfileModel(
      uid: uid,
      fullName:
          (map['full_name'] ?? map['fullName'] ?? map['name'] ?? '').toString(),
      email: (map['email'] ?? '').toString(),
      phone: (map['phone'] ?? map['phoneNumber'] ?? map['phone_number'] ?? '')
          .toString(),
      themeMode: (map['theme_mode'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toMap() => {
        'full_name': fullName,
        'email': email,
        'phone': phone,
        'theme_mode': themeMode,
        'updated_at': DateTime.now().toIso8601String(),
      };
}
