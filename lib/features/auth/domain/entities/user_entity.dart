import 'package:equatable/equatable.dart';

class UserEntity extends Equatable {
  final String uid;
  final String name;
  final String email;
  final String phone;
  final String defaultZone;
  final String defaultArea;
  final bool isAdmin;
  final bool isGuest;

  const UserEntity({
    required this.uid,
    required this.name,
    required this.email,
    required this.phone,
    this.defaultZone = 'Cairo',
    this.defaultArea = 'Nasr City',
    this.isAdmin = false,
    this.isGuest = false,
  });

  String get initials {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return 'U';
    final parts = trimmed.split(RegExp(r'\s+'));
    if (parts.length == 1) {
      return parts.first.substring(0, 1).toUpperCase();
    }
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  UserEntity copyWith({
    String? uid,
    String? name,
    String? email,
    String? phone,
    String? defaultZone,
    String? defaultArea,
    bool? isAdmin,
    bool? isGuest,
  }) {
    return UserEntity(
      uid: uid ?? this.uid,
      name: name ?? this.name,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      defaultZone: defaultZone ?? this.defaultZone,
      defaultArea: defaultArea ?? this.defaultArea,
      isAdmin: isAdmin ?? this.isAdmin,
      isGuest: isGuest ?? this.isGuest,
    );
  }

  @override
  List<Object?> get props => [
    uid,
    name,
    email,
    phone,
    defaultZone,
    defaultArea,
    isAdmin,
    isGuest,
  ];
}
