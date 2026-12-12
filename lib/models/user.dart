/// User model for WareSphere WMS
library;

import 'package:cloud_firestore/cloud_firestore.dart';

class User {
  final String id;
  final String email;
  final String name;
  final UserRole role;
  final AccountStatus status;
  final bool isActive;
  final DateTime createdAt;

  // Extended profile fields
  final String? phone;
  final String? department;
  final String? profileImagePath; // local file path or asset
  final DateTime? updatedAt;
  final DateTime? approvedAt;
  final String? approvedBy;

  const User({
    required this.id,
    required this.email,
    required this.name,
    required this.role,
    AccountStatus? status,
    this.isActive = true,
    required this.createdAt,
    this.phone,
    this.department,
    this.profileImagePath,
    this.updatedAt,
    this.approvedAt,
    this.approvedBy,
  }) : status = status ?? (isActive ? AccountStatus.active : AccountStatus.inactive);

  bool get isPending => status == AccountStatus.pending;

  /// Human-readable contact string (supports phone-only profiles without email).
  String get displayContact =>
      email.isNotEmpty ? email : (phone?.isNotEmpty == true ? phone! : 'No contact');

  User copyWith({
    String? id,
    String? email,
    String? name,
    UserRole? role,
    AccountStatus? status,
    bool? isActive,
    DateTime? createdAt,
    String? phone,
    String? department,
    String? profileImagePath,
    DateTime? updatedAt,
    DateTime? approvedAt,
    String? approvedBy,
  }) {
    final nextActive = isActive ?? this.isActive;
    final nextStatus = status ?? (isActive != null ? (nextActive ? AccountStatus.active : AccountStatus.inactive) : this.status);
    return User(
      id: id ?? this.id,
      email: email ?? this.email,
      name: name ?? this.name,
      role: role ?? this.role,
      status: nextStatus,
      isActive: nextActive,
      createdAt: createdAt ?? this.createdAt,
      phone: phone ?? this.phone,
      department: department ?? this.department,
      profileImagePath: profileImagePath ?? this.profileImagePath,
      updatedAt: updatedAt ?? this.updatedAt,
      approvedAt: approvedAt ?? this.approvedAt,
      approvedBy: approvedBy ?? this.approvedBy,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'email': email,
        'name': name,
        'role': role.name,
        'status': status.name,
        'isActive': isActive,
        'createdAt': createdAt.toIso8601String(),
        'phone': phone,
        'department': department,
        'profileImagePath': profileImagePath,
      };

  static User fromJson(Map<String, dynamic> json) {
    final isActive = json['isActive'] as bool? ?? true;
    final rawStatus = json['status'] as String?;
    final status = rawStatus != null
        ? AccountStatus.values.where((s) => s.name == rawStatus).firstOrNull
        : null;
    return User(
      id: json['id'] as String,
      email: json['email'] as String,
      name: json['name'] as String,
      role: UserRole.values.firstWhere((r) => r.name == json['role']),
      status: status ?? (isActive ? AccountStatus.active : AccountStatus.inactive),
      isActive: isActive,
      createdAt: DateTime.parse(json['createdAt'] as String),
      phone: json['phone'] as String?,
      department: json['department'] as String?,
      profileImagePath: json['profileImagePath'] as String?,
    );
  }

  /// Parses a Firestore `users/{uid}` document.
  ///
  /// Preserves legacy active profiles that have `isActive: true` without an
  /// explicit `status` field. When [requireActive] is `true`, throws a
  /// [FormatException] if the account is pending or inactive.
  static User fromFirestore(
    String uid,
    Map<String, dynamic> data, {
    String? fallbackEmail,
    String? fallbackPhone,
    DateTime? fallbackCreatedAt,
    bool requireActive = true,
  }) {
    final rawRole = data['role'];
    if (rawRole is! String) {
      throw const FormatException('User profile is missing a valid role.');
    }
    final role = UserRole.values.where((r) => r.name == rawRole).firstOrNull;
    if (role == null) {
      throw FormatException('Unsupported user role "$rawRole".');
    }

    final rawActive = data['isActive'];
    final activeFlag = rawActive is bool && rawActive;

    final rawStatus = data['status'];
    AccountStatus resolvedStatus;
    if (rawStatus is String) {
      final parsed = AccountStatus.values.where((s) => s.name == rawStatus).firstOrNull;
      if (parsed == null) {
        throw FormatException('Unsupported account status "$rawStatus".');
      }
      resolvedStatus = parsed;
    } else {
      resolvedStatus = activeFlag ? AccountStatus.active : AccountStatus.inactive;
    }

    final effectiveActive = activeFlag && resolvedStatus == AccountStatus.active;
    if (requireActive && !effectiveActive) {
      throw FormatException(
        resolvedStatus == AccountStatus.pending
            ? 'This account is pending administrator approval.'
            : 'This account is inactive.',
      );
    }

    final email = (data['email'] is String && (data['email'] as String).trim().isNotEmpty)
        ? (data['email'] as String).trim()
        : (fallbackEmail ?? '');

    final resolvedPhone =
        (data['phone'] is String && (data['phone'] as String).trim().isNotEmpty)
            ? (data['phone'] as String).trim()
            : (fallbackPhone != null && fallbackPhone.trim().isNotEmpty
                ? fallbackPhone.trim()
                : null);

    final name = (data['name'] is String && (data['name'] as String).trim().isNotEmpty)
        ? (data['name'] as String).trim()
        : (email.isNotEmpty
            ? email.split('@').first
            : (resolvedPhone ?? 'Worker'));

    DateTime createdAt = fallbackCreatedAt ?? DateTime.now();
    final rawCreatedAt = data['createdAt'];
    if (rawCreatedAt is Timestamp) {
      createdAt = rawCreatedAt.toDate();
    } else if (rawCreatedAt is String) {
      createdAt = DateTime.tryParse(rawCreatedAt) ?? createdAt;
    }

    DateTime? parseOpt(dynamic v) {
      if (v is Timestamp) return v.toDate();
      if (v is DateTime) return v;
      if (v is String) return DateTime.tryParse(v);
      return null;
    }

    return User(
      id: uid,
      email: email,
      name: name,
      role: role,
      status: resolvedStatus,
      isActive: effectiveActive,
      createdAt: createdAt,
      phone: resolvedPhone,
      department: data['department'] is String ? data['department'] as String : null,
      profileImagePath: data['profileImagePath'] is String
          ? data['profileImagePath'] as String
          : null,
      updatedAt: parseOpt(data['updatedAt']),
      approvedAt: parseOpt(data['approvedAt']),
      approvedBy: data['approvedBy'] is String ? data['approvedBy'] as String : null,
    );
  }
}

enum UserRole { admin, worker }

enum AccountStatus { pending, active, inactive }
