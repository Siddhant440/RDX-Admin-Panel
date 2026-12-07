class UserModel {
  final String uid;
  final String phoneNumber;
  final String? name;
  final String? email;
  final String? photoUrl;

  const UserModel({
    required this.uid,
    required this.phoneNumber,
    this.name,
    this.email,
    this.photoUrl,
  });

  factory UserModel.fromMap(Map<String, dynamic> map, String uid) => UserModel(
        uid: uid,
        phoneNumber: map['phoneNumber'] ?? '',
        name: map['name'],
        email: map['email'],
        photoUrl: map['photoUrl'],
      );

  Map<String, dynamic> toMap() => {
        'phoneNumber': phoneNumber,
        'name': name,
        'email': email,
        'photoUrl': photoUrl,
      };
}
