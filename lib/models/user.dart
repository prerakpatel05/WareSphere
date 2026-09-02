/// User model for HarborFlow WMS
library;

class User {
  final String id;
  final String email;
  final String name;
  final UserRole role;
  final bool isActive;
  final DateTime createdAt;

  // Extended profile fields
  final String? phone;
  final String? department;
  final String? profileImagePath; // local file path or asset

  const User({
    required this.id,
    required this.email,
    required this.name,
    required this.role,
    this.isActive = true,
    required this.createdAt,
    this.phone,
    this.department,
    this.profileImagePath,
  });

  User copyWith({
    String? id,
    String? email,
    String? name,
    UserRole? role,
    bool? isActive,
    DateTime? createdAt,
    String? phone,
    String? department,
    String? profileImagePath,
  }) =>
      User(
        id: id ?? this.id,
        email: email ?? this.email,
        name: name ?? this.name,
        role: role ?? this.role,
        isActive: isActive ?? this.isActive,
        createdAt: createdAt ?? this.createdAt,
        phone: phone ?? this.phone,
        department: department ?? this.department,
        profileImagePath: profileImagePath ?? this.profileImagePath,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'email': email,
        'name': name,
        'role': role.name,
        'isActive': isActive,
        'createdAt': createdAt.toIso8601String(),
        'phone': phone,
        'department': department,
        'profileImagePath': profileImagePath,
      };

  static User fromJson(Map<String, dynamic> json) => User(
        id: json['id'],
        email: json['email'],
        name: json['name'],
        role: UserRole.values.firstWhere((r) => r.name == json['role']),
        isActive: json['isActive'] ?? true,
        createdAt: DateTime.parse(json['createdAt']),
        phone: json['phone'],
        department: json['department'],
        profileImagePath: json['profileImagePath'],
      );
}

enum UserRole { admin, worker }