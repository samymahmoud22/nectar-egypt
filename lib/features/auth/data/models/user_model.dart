import '../../domain/entities/user_entity.dart';

class UserModel extends UserEntity {
  const UserModel({
    required super.uid,
    required super.name,
    required super.email,
    required super.phone,
    super.defaultZone,
    super.defaultArea,
    super.isAdmin,
    super.isGuest,
  });

  factory UserModel.fromMap(
    Map<String, dynamic> map,
    String uid, {
    bool isAdmin = false,
  }) {
    return UserModel(
      uid: uid,
      name: (map['name'] as String?) ?? '',
      email: (map['email'] as String?) ?? '',
      phone: (map['phone'] as String?) ?? '',
      defaultZone: (map['defaultZone'] as String?) ?? 'Cairo',
      defaultArea: (map['defaultArea'] as String?) ?? 'Nasr City',
      isAdmin: isAdmin,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'name': name,
      'email': email,
      'phone': phone,
      'defaultZone': defaultZone,
      'defaultArea': defaultArea,
    };
  }
}
